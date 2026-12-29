class_name NpcPages
extends SheetLists
## The adversary creator: the pages of the sheet of an NPC. Everything to choose from comes from the Rulebook and NpcRules does the sums.
## The first page is the finished profile, for use at the table. The others are for building it.

enum NpcPage { PROFILE, BASICS, SKILLS, ATTACKS, SPELLS, GEAR }

const PAGES: Array[String] = ["Profile", "Basics", "Skills", "Attacks", "Spells", "Gear"]
const BY_HAND: String = "There is no rulebook here yet, so there are no species, skills or spells to choose from.\nEverything can still be typed by hand. To get the lists, put rulebook.json in the project's rules folder."
const HOW_WORDS: Dictionary[String, String] = {"vulnerable": "Vulnerable to", "resistant": "Resists", "immune": "Immune to", "absorbs": "Absorbs"}

var _npc_page: NpcPage = NpcPage.PROFILE


func show_npc(page: int, sheet: CharacterSheet) -> void:
	_npc_page = page as NpcPage
	show_page(page as Page, sheet) # Only a number to the lists. This class fills the page itself.


func _fill_page() -> void:
	if Rulebook.npcs().is_empty():
		_add_faint(BY_HAND)
	match _npc_page:
		NpcPage.PROFILE:
			_fill_profile()
		NpcPage.BASICS:
			_fill_basics()
		NpcPage.SKILLS:
			_fill_skills()
		NpcPage.ATTACKS:
			_fill_attacks()
		NpcPage.SPELLS:
			_fill_spells()
		NpcPage.GEAR:
			_fill_npc_gear()


# --- Profile ---

func _fill_profile() -> void:
	var kind := "%s   level %d   %s" % [NpcRules.rank_name(_sheet), _sheet.level, _sheet.species if _sheet.species != "" else "no Species yet"]
	_add_head(kind.strip_edges() + ("   " + _sheet.villain if NpcRules.most_up(_sheet) > 0 else ""))
	if _sheet.traits != "":
		_add_faint("Traits: " + _sheet.traits)
	var health := _add_flow()
	_add_label(health, "HP")
	_add_spin(health, "hp", _sheet.hp(), 0, _sheet.most_hp(), func(value: int) -> void: changed.emit(&"hp", value))
	_add_label(health, "of %d%s   MP" % [_sheet.most_hp(), ", in Crisis" if _sheet.in_crisis() else ", Crisis at %d" % floori(_sheet.most_hp() / 2.0)])
	_add_spin(health, "mp", _sheet.mp(), 0, _sheet.most_mp(), func(value: int) -> void: changed.emit(&"mp", value))
	_add_label(health, "of %d" % _sheet.most_mp())
	var dice: Array[String] = []
	for attribute in CharacterSheet.ATTRIBUTES:
		dice.append("%s d%d" % [CharacterSheet.SHORT[attribute], int(_sheet.get(attribute))])
	var turns := maxi(NpcRules.from_rank(_sheet, "turns"), 1)
	_add_gold("%s\nDefense %d   |   Magic defense %d   |   Initiative %d\nMoves %d squares   |   %s each round" % ["   ".join(dice),
			_sheet.defense(), _sheet.magic_defense(), _sheet.initiative(), _sheet.movement(), "1 turn" if turns == 1 else "%d turns" % turns])
	_add_affinities()
	if NpcRules.most_up(_sheet) > 0:
		var row := _add_row(_rows)
		_add_words(row, "Ultima Points: %d of %d" % [NpcRules.up(_sheet), NpcRules.most_up(_sheet)])
		_add_button(row, "Spend 1", func() -> void: changed.emit(&"up", NpcRules.up(_sheet) - 1)).disabled = NpcRules.up(_sheet) == 0
		_add_button(row, "All back", func() -> void: changed.emit(&"up", NpcRules.most_up(_sheet))).disabled = _sheet.up_lost == 0
		for use: Dictionary in Rulebook.npc_list("villain_uses"):
			_add_faint("%s: %s" % [use["name"], use["text"]])
	_add_title("Attacks")
	for one in NpcRules.all_attacks(_sheet):
		_add_attack_words(one, true)
	var spells := NpcRules.all_spells(_sheet)
	if not spells.is_empty():
		_add_title("Spells")
	for one in spells:
		_add_spell_words(one)
	if not _sheet.learns().is_empty():
		_add_title("From classes")
		_add_learned()
	_add_special("action", "Other actions")
	_add_special("rule", "Special rules")
	for item in _sheet.worn():
		if item["type"] != "weapon":
			_add_faint("Wears %s. %s %s" % [item["name"], NpcRules.quality_of(item).get("text", ""), item.get("quality_text", "")])
	if _sheet.notes != "":
		_add_title("Notes")
		_add_words(_rows, _sheet.notes)
	var problems := _sheet.problems()
	if not problems.is_empty():
		_add_title("Not by the rules yet")
		for problem in problems:
			_add_words(_rows, problem).add_theme_color_override("font_color", WARNING)
	var left := NpcRules.skills_allowed(_sheet) - NpcRules.skills_used(_sheet)
	if left > 0:
		_add_faint("%d more %s to choose." % [left, "skill" if left == 1 else "skills"])


func _add_affinities() -> void:
	var types := NpcRules.affinities(_sheet)
	for how in NpcRules.HOW:
		var names: Array[String] = []
		for type in types:
			if types[type] == how:
				names.append(type)
		if not names.is_empty():
			_add_words(_rows, "%s %s" % [HOW_WORDS[how], ", ".join(names)])
	var statuses := NpcRules.immunities(_sheet)
	if not statuses.is_empty():
		_add_words(_rows, "Cannot be " + ", ".join(statuses))


func _add_attack_words(one: Dictionary, with_name: bool) -> void:
	var reach: Vector2i = one["reach"]
	if with_name:
		_add_words(_rows, one["name"]).add_theme_color_override("font_color", DicePanel.GOLD)
	var words := "%s, reaches %d %s%s.  %s + %s %+d to hit.  %s." % ["Ranged" if one["ranged"] else "Melee", reach.x, "square" if reach.x == 1 else "squares",
			", but not within %d" % reach.y if reach.y > 0 else "", CharacterSheet.SHORT[one["first"]], CharacterSheet.SHORT[one["second"]], one["hit"],
			"Higher die + %d %s damage" % [one["deal"], one["type"]] if one["deals"] else "No damage"]
	_add_faint(words + (" " + one["effects"] if one["effects"] != "" else ""))


func _add_spell_words(one: Dictionary, with_name: bool = true) -> void:
	if with_name:
		var row := _add_row(_rows)
		_add_words(row, one["name"] + ("  (offensive)" if one["offensive"] else "")).add_theme_color_override("font_color", DicePanel.GOLD)
		for targets: int in ([1, 2, 3] if one["each"] else [1]):
			var pay: int = one["mp"] * targets
			if pay > 0:
				var button := _add_button(row, "%d MP" % pay, func() -> void: changed.emit(&"pay_mp", pay))
				button.disabled = _sheet.mp() < pay
				button.tooltip_text = "Pay for it" + (" with %d targets" % targets if one["each"] else "")
	var words: Array[String] = ["%s, %s." % [one["target"], str(one["lasts"]).to_lower()]]
	if not with_name:
		words[0] = "%d MP%s, %s" % [one["mp"], " per target" if one["each"] else "", words[0]]
	if one["offensive"]:
		words.append("%s + WLP %+d against Magic Defense." % [CharacterSheet.SHORT[one["first"]], one["hit"]])
	if one["deals"]:
		words.append("%s%d %s damage." % ["" if one["flat"] else "Higher die + ", one["deal"], one["type"]])
	if not (one["statuses"] as Array).is_empty():
		words.append("The target suffers %s." % " and ".join(PackedStringArray(one["statuses"])))
	words.append(one["effects"])
	_add_faint(" ".join(words))


## Skills that are more than a number, and those from classes.
func _add_special(page: String, title: String) -> void:
	var found: Array[Array] = []
	var kind := NpcRules.species_of(_sheet)
	if page == "rule" and str(kind.get("text", "")) != "":
		found.append([_sheet.species, kind["text"]])
	for one: Dictionary in _sheet.npc_skills:
		var rule := Rulebook.npc_part("skills", one["name"])
		var own_page: String = rule["page"] if not rule.is_empty() else "rule"
		if own_page == page and not (one["title"] == "" and one["text"] == "" and not (rule.get("options", []) as Array).is_empty()):
			found.append([one["title"] if one["title"] != "" else one["name"], one["text"] if one["text"] != "" else str(rule.get("text", ""))])
	if page == "rule":
		for class_title: String in _sheet.classes:
			for skill: Dictionary in Rulebook.skills_of(class_title):
				var have := _sheet.skill_level(class_title, skill["name"])
				if have > 0:
					found.append(["%s %d" % [skill["name"], have], Rulebook.words(skill["text"], have)])
	if found.is_empty():
		return
	_add_title(title)
	for one in found:
		_add_words(_rows, one[0]).add_theme_color_override("font_color", DicePanel.GOLD)
		_add_faint(one[1])


# --- Basics ---

func _fill_basics() -> void:
	var kinds: Dictionary = Rulebook.npcs().get("species", {})
	if not kinds.is_empty():
		var row := _add_flow()
		_add_label(row, "Species")
		_add_choice(row, kinds.keys(), kinds.keys(), _sheet.species, func(value: Variant) -> void: changed.emit(&"species", value))
		var kind := NpcRules.species_of(_sheet)
		if not kind.is_empty():
			_add_faint("%d skills to start with. %s" % [int(kind["skills"]), _about_species(kind)])
			var choose: Dictionary = kind["choose"]
			if not choose.is_empty():
				_add_words(_rows, "%s, choose %d:" % [HOW_WORDS[choose["how"]], int(choose["many"])])
				_add_toggles(choose["from"] if not (choose["from"] as Array).is_empty() else Rulebook.npc_list("types"), _sheet.species_picks, int(choose["many"]),
						func(type: String, on: bool) -> void: changed.emit(&"species_pick", [type, on]))
		var ranks := Rulebook.npc_list("ranks").map(func(one: Dictionary) -> String: return one["name"])
		row = _add_flow()
		_add_label(row, "Rank")
		_add_choice(row, ranks, ranks, NpcRules.rank_of(_sheet).get("name", ""), func(value: Variant) -> void: changed.emit(&"rank", value))
		if NpcRules.counts_soldiers(_sheet):
			_add_label(row, "in place of")
			_add_spin(row, "replaces", _sheet.replaces, 1, 10, func(value: int) -> void: changed.emit(&"replaces", value))
			_add_label(row, "of the lowest rank")
		_add_faint("%s HP x%d, MP x%d, %d more skills, %d turns each round, Initiative +%d." % [NpcRules.rank_of(_sheet)["text"], NpcRules.times(_sheet, "hp"),
				NpcRules.times(_sheet, "mp"), NpcRules.from_rank(_sheet, "skills"), NpcRules.from_rank(_sheet, "turns"), NpcRules.from_rank(_sheet, "initiative")])
		var villains: Array = Rulebook.npc_list("villains").map(func(one: Dictionary) -> String: return "%s, %d Ultima Points" % [one["name"], int(one["points"])])
		var names: Array = Rulebook.npc_list("villains").map(func(one: Dictionary) -> String: return one["name"])
		row = _add_flow()
		_add_label(row, "Villain")
		_add_choice(row, ["No"] + villains, [""] + names, _sheet.villain, func(value: Variant) -> void: changed.emit(&"villain", value))
	_add_title("Attributes")
	var dice := _add_flow()
	for attribute in CharacterSheet.ATTRIBUTES:
		_add_label(dice, CharacterSheet.SHORT[attribute])
		_add_choice(dice, CharacterSheet.DICE.map(func(die: int) -> String: return "d%d" % die), CharacterSheet.DICE, int(_sheet.get(attribute)),
				func(value: Variant) -> void: changed.emit(StringName(attribute), value))
	if not Rulebook.npc_list("arrays").is_empty():
		var arrays := Rulebook.npc_list("arrays")
		var row := _add_row(_rows)
		_add_words(row, "Spread one of these over them." + (" Then raise one by a size, %d times." % floori(_sheet.level / 20.0) if _sheet.level >= 20 else ""))
		var names: Array[String] = []
		for one: Dictionary in arrays:
			names.append("%s   %s" % [one["name"], "  ".join(PackedStringArray((one["dice"] as Array).map(func(die: float) -> String: return "d%d" % int(die))))])
		_add_menu(row, "Use an array", names, func(index: int) -> void: changed.emit(&"use_array", _spread(arrays[index]["dice"])))
	_add_title("Traits")
	_add_text(_rows, "traits", _sheet.traits, "Four words, such as hungry, patient, proud, afraid of fire", 160, func(value: String) -> void: changed.emit(&"traits", value))
	_add_title("Added by hand")
	_add_faint("For anything the other pages do not know. All rules are counted already.")
	var extras := GridContainer.new()
	extras.columns = 6
	_rows.add_child(extras)
	for one: Array in [[&"hp_bonus", "HP"], [&"defense_bonus", "Defense"], [&"move_bonus", "Movement"], [&"mp_bonus", "MP"], [&"magic_defense_bonus", "Magic def."], [&"initiative_bonus", "Initiative"]]:
		_add_label(extras, one[1])
		_add_spin(extras, str(one[0]), int(_sheet.get(one[0])), -99, 999, func(value: int) -> void: changed.emit(one[0], value))
	_add_title("Notes")
	_add_area("notes", _sheet.notes, "Tactics, the order it does things in, other phases, a swarm, what it wants", func(value: String) -> void: changed.emit(&"notes", value))


func _about_species(kind: Dictionary) -> String:
	var words: Array[String] = []
	for how in NpcRules.HOW:
		if not (kind[how] as Array).is_empty():
			words.append("%s %s." % [HOW_WORDS[how], " and ".join(PackedStringArray(kind[how]))])
	if not (kind["statuses"] as Array).is_empty():
		words.append("Cannot be %s." % ", ".join(PackedStringArray(kind["statuses"])))
	for title: String in kind["free"]:
		words.append("Has %s for free." % title)
	for title: String in kind["never"]:
		words.append("Cannot take %s." % title)
	words.append(kind["text"])
	return " ".join(words)


## The largest dice go where the largest are now, so changing the array keeps what it is good at.
func _spread(dice: Array) -> Array[int]:
	var order: Array = [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool:
		var first := int(_sheet.get(CharacterSheet.ATTRIBUTES[a]))
		var second := int(_sheet.get(CharacterSheet.ATTRIBUTES[b]))
		return first > second or (first == second and a < b))
	var made: Array[int] = [0, 0, 0, 0]
	for index in 4:
		made[order[index]] = int(dice[index])
	return made


# --- Skills ---

func _fill_skills() -> void:
	var types := Rulebook.npc_list("types")
	if not types.is_empty():
		var used := NpcRules.skills_used(_sheet)
		var allowed := NpcRules.skills_allowed(_sheet)
		_add_head("%d of %d skills used" % [used, allowed]).add_theme_color_override("font_color", WARNING if used > allowed else DicePanel.GOLD)
		_add_faint("%d from the Species, %d from the level (one every 10), %d from Vulnerabilities, %d from the rank." % [int(NpcRules.species_of(_sheet).get("skills", 0)),
				floori(_sheet.level / 10.0), NpcRules.from_vulnerabilities(_sheet), NpcRules.from_rank(_sheet, "skills")])
		_add_words(_rows, "Vulnerabilities: each buys a skill, %s two" % types[0])
		_add_toggles(types, _sheet.vulnerable, 0, func(type: String, on: bool) -> void: changed.emit(&"vulnerable_to", [type, on]))
	var adds := _add_flow()
	var rules := Rulebook.npc_list("skills")
	if not rules.is_empty():
		var names: Array[String] = []
		for rule: Dictionary in rules:
			names.append(rule["name"] + ("" if int(rule["most"]) == 0 else "   (at most %d)" % int(rule["most"])))
		_add_menu(adds, "+ NPC Skill", names, func(index: int) -> void: changed.emit(&"add_npc_skill", rules[index]["name"]))
	var titles: Array[String] = []
	for title: String in Rulebook.classes():
		if not _sheet.classes.has(title):
			titles.append(title)
	if not titles.is_empty():
		_add_menu(adds, "+ Skills of a class", titles, func(index: int) -> void: changed.emit(&"add_class", titles[index]))
	_add_button(adds, "+ Skill of my own", func() -> void: changed.emit(&"add_npc_skill", ""))
	for index in _sheet.npc_skills.size():
		_add_npc_skill(index, _sheet.npc_skills[index])
	for title: String in _sheet.classes:
		_rows.add_child(HSeparator.new())
		var head := _add_row(_rows)
		_add_words(head, title).add_theme_font_size_override("font_size", 20)
		_add_button(head, "Remove", func() -> void: changed.emit(&"drop_class", title))
		_add_faint("Each level of a skill counts as one skill. NPCs do not get what the class itself gives.")
		for skill: Dictionary in Rulebook.skills_of(title):
			_add_skill(title, skill)


func _add_npc_skill(index: int, one: Dictionary) -> void:
	_rows.add_child(HSeparator.new())
	var rule := Rulebook.npc_part("skills", one["name"])
	var edit := _editor(&"edit_npc_skill", index)
	var key := "skill%d" % index
	var row := _add_row(_rows)
	var title := _add_words(row, one["name"] if one["name"] != "" else "A skill of your own")
	title.add_theme_color_override("font_color", DicePanel.GOLD)
	_add_button(row, "Remove", func() -> void: changed.emit(&"drop_npc_skill", index))
	if not rule.is_empty():
		_add_faint(rule["text"])
		var options: Array = rule["options"]
		if not options.is_empty():
			_add_choice(_add_flow(), options.map(func(option: Dictionary) -> String: return option["name"]), range(options.size()), one["option"], edit.call("option"))
		if not (rule["types"] as Dictionary).is_empty():
			_add_toggles(Rulebook.npc_list("types"), one["types"], int(rule["types"]["many"]), func(type: String, on: bool) -> void: edit.call("types").call(_with(one["types"], type, on)))
		if int(rule["statuses"]) > 0:
			_add_toggles(Rulebook.npc_list("statuses"), one["statuses"], int(rule["statuses"]), func(status: String, on: bool) -> void: edit.call("statuses").call(_with(one["statuses"], status, on)))
		if rule["for"] != "":
			var sources := NpcRules.sources(_sheet, rule["for"])
			var flow := _add_flow()
			_add_label(flow, "Belongs to")
			_add_choice(flow, sources, sources, one["source"], edit.call("source"))
	if rule.is_empty() or rule["page"] != "":
		row = _add_row(_rows)
		if rule.is_empty() or rule["page"] != "attack":
			_add_text(row, key + "title", one["title"], "Its name", 60, edit.call("title"))
		var ideas: Array = rule.get("ideas", [])
		if not ideas.is_empty():
			var names: Array[String] = []
			names.assign(ideas)
			_add_menu(row, "Examples", names, func(which: int) -> void: edit.call("text").call((one["text"] + " " + names[which]).strip_edges()))
		_add_area(key + "text", one["text"], "What it does", edit.call("text"))


# --- Attacks ---

func _fill_attacks() -> void:
	var row := _add_row(_rows)
	_add_words(row, "As many as you like. They cost no skills.")
	_add_button(row, "+ Attack", func() -> void: changed.emit(&"add_attack", {"name": "New attack", "type": _first_type()}))
	var all := NpcRules.all_attacks(_sheet)
	for index in _sheet.attacks.size():
		_add_attack(index, _sheet.attacks[index], all[index])
	for one in all.slice(_sheet.attacks.size()):
		_rows.add_child(HSeparator.new())
		_add_words(_rows, "%s   (from Gear)" % one["name"]).add_theme_color_override("font_color", DicePanel.GOLD)
		_add_attack_words(one, false)
		_add_skills_for(one["name"], "attack")


func _add_attack(index: int, one: Dictionary, sums: Dictionary) -> void:
	_rows.add_child(HSeparator.new())
	var edit := _editor(&"edit_attack", index)
	var key := "attack%d" % index
	var row := _add_row(_rows)
	_add_text(row, key + "name", one["name"], "Name", 40, edit.call("name"))
	_add_button(row, "Remove", func() -> void: changed.emit(&"drop_attack", index))
	var flow := _add_flow()
	_add_choice(flow, ["Melee", "Ranged"], [false, true], one["ranged"], edit.call("ranged"))
	for place: String in ["first", "second"]:
		_add_choice(flow, CharacterSheet.SHORT.values(), CharacterSheet.ATTRIBUTES, one[place], edit.call(place))
	_add_choice(flow, ["Deals damage", "No damage"], [true, false], one["deals"], edit.call("deals"))
	if one["deals"] and not Rulebook.npc_list("types").is_empty():
		_add_choice(flow, Rulebook.npc_list("types"), Rulebook.npc_list("types"), sums["type"], edit.call("type"))
	flow = _add_flow()
	var kinds: Array = (Rulebook.book().get("kinds", {}) as Dictionary).keys()
	_add_label(flow, "Reaches")
	if not kinds.is_empty():
		_add_choice(flow, ["these squares:"] + kinds.map(func(kind: String) -> String: return "like %s" % kind), [""] + kinds, one["kind"], edit.call("kind"))
	if one["kind"] == "":
		_add_spin(flow, key + "squares", one["squares"], 1, 99, edit.call("squares"))
	_add_label(flow, "Base damage +")
	_add_spin(flow, key + "damage", one["damage"], 0, 99, edit.call("damage"))
	_add_label(flow, "More to hit +")
	_add_spin(flow, key + "bonus", one["bonus"], -9, 99, edit.call("bonus"))
	_add_text(_rows, key + "text", one["text"], "What it looks like, or anything else", 300, edit.call("text"))
	_add_attack_words(sums, false)
	_add_skills_for(one["name"], "attack")


## Buttons for the skills that make one attack or spell better.
func _add_skills_for(source: String, what: String) -> void:
	var flow := _add_flow()
	for rule: Dictionary in Rulebook.npc_list("skills"):
		if rule["for"] in [what, "any"]:
			var have := _sheet.npc_skills.filter(func(one: Dictionary) -> bool: return one["name"] == rule["name"] and one["source"] == source).size()
			if have == 0 or not rule["differ"]:
				_add_button(flow, "+ %s" % rule["name"], func() -> void: changed.emit(&"add_npc_skill", [rule["name"], source])).tooltip_text = "Costs a skill. Fill it in on the page Skills."
			if have > 0:
				_add_label(flow, "has %s%s" % [rule["name"], " x%d" % have if have > 1 else ""]).add_theme_color_override("font_color", DicePanel.GOLD)


# --- Spells ---

func _fill_spells() -> void:
	if not Rulebook.npcs().is_empty():
		_add_head("%d of %d spells learned" % [_sheet.spells.size(), NpcRules.spells_allowed(_sheet)])
		_add_faint("Spells are taught by a skill, on the page Skills. Each is a copy: rename it and change it as you like.")
	_add_faint("On the grid most spells reach the Willpower die in squares, here %d. Several targets are within the Insight die of each other, here %d." % [_sheet.willpower, _sheet.insight])
	var adds := _add_flow()
	if not Rulebook.npc_list("spells").is_empty():
		_add_spell_menu(adds, "+ NPC spell", Rulebook.npc_list("spells"))
	for list: String in Rulebook.npc_list("spells_from"):
		_add_spell_menu(adds, "+ " + list.trim_suffix(" spells"), Rulebook.abilities(list))
	_add_button(adds, "+ Spell of my own", func() -> void: changed.emit(&"add_spell", {"name": "New spell"}))
	var all := NpcRules.all_spells(_sheet)
	for index in _sheet.spells.size():
		_add_spell(index, _sheet.spells[index], all[index])
	if not _sheet.learns().is_empty():
		_add_title("Taught by skills of classes")
		_fill_abilities()


func _add_spell_menu(flow: Control, words: String, spells: Array) -> void:
	var names: Array[String] = []
	for one: Dictionary in spells:
		names.append(one["name"])
	_add_menu(flow, words, names, func(index: int) -> void: changed.emit(&"add_spell", Rulebook.npc_spell(spells[index])))


func _add_spell(index: int, one: Dictionary, sums: Dictionary) -> void:
	_rows.add_child(HSeparator.new())
	var edit := _editor(&"edit_spell", index)
	var key := "spell%d" % index
	var row := _add_row(_rows)
	_add_text(row, key + "name", one["name"], "Name", 40, edit.call("name"))
	_add_button(row, "Remove", func() -> void: changed.emit(&"drop_spell", index))
	if one["from"] != "" and one["from"] != one["name"]:
		_add_faint("Made from " + one["from"])
	var flow := _add_flow()
	_add_spin(flow, key + "mp", one["mp"], 0, 200, edit.call("mp"))
	_add_choice(flow, ["MP", "MP per target"], [false, true], one["each"], edit.call("each"))
	_add_choice(flow, ["Offensive", "Not offensive"], [true, false], one["offensive"], edit.call("offensive"))
	if one["offensive"]:
		_add_choice(flow, ["INS + WLP", "MIG + WLP"], ["insight", "might"], one["first"], edit.call("first"))
	flow = _add_flow()
	_add_choice(flow, ["No damage", "Higher die +", "Always"], [0, 1, 2], 0 if not one["deals"] else (2 if one["flat"] else 1), edit.call("way"))
	if one["deals"]:
		_add_spin(flow, key + "damage", one["damage"], 0, 200, edit.call("damage"))
		_add_choice(flow, Rulebook.npc_list("types"), Rulebook.npc_list("types"), one["type"], edit.call("type"))
		_add_label(flow, "damage")
	if one["status_many"] > 0 or one["from"] == "":
		_add_words(_rows, "Causes" if one["status_many"] == 0 else "Causes, choose %d:" % one["status_many"])
		_add_toggles(one["status_from"] if one["status_many"] > 0 else Rulebook.npc_list("statuses"), one["statuses"], one["status_many"],
				func(status: String, on: bool) -> void: edit.call("statuses").call(_with(one["statuses"], status, on)))
	row = _add_row(_rows)
	_add_text(row, key + "target", one["target"], "Who it can strike", 60, edit.call("target"))
	_add_text(row, key + "lasts", one["lasts"], "How long it lasts", 40, edit.call("lasts"))
	_add_area(key + "text", one["text"], "What else it does", edit.call("text"))
	_add_spell_words(sums, false)
	if one["deals"]:
		_add_skills_for(one["name"], "spell")


## What skills of classes taught it.
func _add_learned() -> void:
	var lists := _sheet.learns()
	for list in lists:
		for ability: Dictionary in Rulebook.abilities(list):
			if lists[list] < 0 or _sheet.knows(list, ability["name"]):
				_add_ability(list, ability, true)


# --- Gear ---

func _fill_npc_gear() -> void:
	var can_wear := NpcRules.total(_sheet, "equip") > 0
	if not Rulebook.npcs().is_empty() and not can_wear:
		_add_words(_rows, "It has no skill that lets it use equipment yet. Without one it still has the attacks on the page Attacks.").add_theme_color_override("font_color", WARNING)
	var adds := _add_flow()
	if Rulebook.is_there():
		for one: Array in [["Weapon", "weapons"], ["Armor", "armor"], ["Shield", "shields"]]:
			var items: Array = Rulebook.book()[one[1]]
			var names: Array[String] = []
			for item: Dictionary in items:
				names.append(item["name"])
			_add_menu(adds, "+ " + one[0], names, func(index: int) -> void: changed.emit(&"add_item", Rulebook.item(items[index])))
	_add_button(adds, "+ Accessory", func() -> void: changed.emit(&"add_item", {"type": "accessory", "name": "New accessory", "worn": false}))
	_add_button(adds, "+ Something else", func() -> void: changed.emit(&"add_item", {"type": "other", "name": "New item", "worn": false}))
	if _sheet.gear.is_empty():
		_add_faint("Nothing carried yet.")
	for index in _sheet.gear.size():
		_rows.add_child(HSeparator.new())
		_add_item(index, _sheet.gear[index])
		if _sheet.gear[index]["type"] != "other":
			_add_quality(index, _sheet.gear[index])


## What makes something a rare item: one quality, and for weapons other numbers and another type of damage.
func _add_quality(index: int, item: Dictionary) -> void:
	var edit := _editor(&"edit_item", index)
	var key := "item%d" % index
	if item["type"] == "weapon":
		var flow := _add_flow()
		for place: String in ["accuracy_first", "accuracy_second"]:
			_add_choice(flow, CharacterSheet.SHORT.values(), CharacterSheet.ATTRIBUTES, item[place], edit.call(place))
		_add_label(flow, "to hit +")
		_add_spin(flow, key + "hit", int(item["accuracy_bonus"]), 0, 20, edit.call("accuracy_bonus"))
		_add_label(flow, "damage +")
		_add_spin(flow, key + "damage", int(item["damage_bonus"]), 0, 99, edit.call("damage_bonus"))
		if not Rulebook.npc_list("types").is_empty():
			_add_choice(flow, Rulebook.npc_list("types"), Rulebook.npc_list("types"), item.get("damage_type", _first_type()), edit.call("damage_type"))
	var fitting := Rulebook.npc_list("qualities").filter(func(one: Dictionary) -> bool: return item["type"] in one["on"])
	var names := fitting.map(func(one: Dictionary) -> String: return one["name"])
	var row := _add_flow()
	if not names.is_empty():
		_add_label(row, "Rare quality")
		_add_choice(row, ["None"] + names, [""] + names, str(item.get("quality", "")), edit.call("quality"))
	var quality := NpcRules.quality_of(item)
	if not quality.is_empty():
		_add_faint(quality["text"])
		if not (quality["types"] as Dictionary).is_empty():
			_add_toggles(Rulebook.npc_list("types").slice(1), item.get("quality_types", []), int(quality["types"]["many"]),
					func(type: String, on: bool) -> void: edit.call("quality_types").call(_with(item.get("quality_types", []), type, on)))
		var many := int(quality["statuses"])
		if many > 0 and many < Rulebook.npc_list("statuses").size():
			_add_toggles(Rulebook.npc_list("statuses"), item.get("quality_statuses", []), many,
					func(status: String, on: bool) -> void: edit.call("quality_statuses").call(_with(item.get("quality_statuses", []), status, on)))
	_add_text(_rows, key + "words", str(item.get("quality_text", "")), "A quality of your own, or what the one above is for", 300, edit.call("quality_text"))


# --- Pieces ---

func _first_type() -> String:
	return Rulebook.npc_list("types")[0] if not Rulebook.npc_list("types").is_empty() else ""


static func _with(list: Array, one: String, on: bool) -> Array:
	var made := list.duplicate()
	made.erase(one)
	if on:
		made.append(one)
	return made


func _add_head(words: String) -> Label:
	var label := _add_words(_rows, words)
	label.add_theme_font_size_override("font_size", 20)
	return label


func _add_title(words: String) -> void:
	_rows.add_child(HSeparator.new())
	_add_head(words)


func _add_gold(words: String) -> void:
	_add_words(_rows, words).add_theme_color_override("font_color", DicePanel.GOLD)


## A row that goes on below when it is too long.
func _add_flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	_rows.add_child(flow)
	return flow


## Words no wider than they are, for inside a row.
func _add_label(row: Control, words: String) -> Label:
	var label := Label.new()
	label.text = words
	row.add_child(label)
	return label


## Gives, for each key of one thing in a list, what to do with a new value.
func _editor(what: StringName, index: int) -> Callable:
	return func(key: String) -> Callable:
		return func(value: Variant) -> void: changed.emit(what, [index, key, value])


func _add_choice(row: Control, names: Array, values: Array, now: Variant, action: Callable) -> void:
	var box := OptionButton.new()
	box.focus_mode = Control.FOCUS_NONE
	for index in names.size():
		box.add_item(str(names[index]))
		box.set_item_metadata(index, values[index])
	box.select(values.find(now))
	if box.selected < 0:
		box.text = "Choose"
	box.item_selected.connect(func(index: int) -> void: action.call(values[index]))
	row.add_child(box)


func _add_spin(row: Control, key: String, now: int, lowest: int, highest: int, action: Callable) -> void:
	var box := SpinBox.new()
	box.min_value = lowest
	box.max_value = highest
	box.rounded = true
	box.value = now
	box.get_line_edit().set_meta(&"key", key)
	box.get_line_edit().text_submitted.connect(func(_words: String) -> void: box.get_line_edit().release_focus.call_deferred())
	box.value_changed.connect(func(value: float) -> void: action.call(int(value)))
	row.add_child(box)


func _add_text(row: Control, key: String, now: String, hint: String, longest: int, action: Callable) -> void:
	var box := LineEdit.new()
	box.text = now
	box.placeholder_text = hint
	box.max_length = longest
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.set_meta(&"key", key)
	box.text_submitted.connect(func(_words: String) -> void: box.release_focus())
	box.focus_exited.connect(func() -> void:
		if box.text.strip_edges() != now:
			action.call(box.text.strip_edges()))
	row.add_child(box)


func _add_area(key: String, now: String, hint: String, action: Callable) -> void:
	var box := TextEdit.new()
	box.text = now
	box.placeholder_text = hint
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.scroll_fit_content_height = true
	box.custom_minimum_size.y = 64.0
	box.set_meta(&"key", key)
	box.focus_exited.connect(func() -> void:
		if box.text.strip_edges() != now:
			action.call(box.text.strip_edges()))
	_rows.add_child(box)


## A button for each, of which `many` are to be pressed. 0 is any number.
func _add_toggles(all: Array, chosen: Array, many: int, action: Callable) -> void:
	var flow := _add_flow()
	for one: String in all:
		var button := _add_button(flow, one, func() -> void: action.call(one, not one in chosen))
		button.toggle_mode = true
		button.button_pressed = one in chosen
	if many > 0:
		_add_label(flow, "%d of %d" % [chosen.size(), many]).add_theme_color_override("font_color", FAINT if chosen.size() == many else WARNING)
