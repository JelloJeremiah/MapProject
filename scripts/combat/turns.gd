class_name Turns
extends Node3D
## Runs a fight by the rules: initiative, whose turn it is, what they do with it, and what comes of it.
## Battle keeps the order, ActionRules knows the rules, and TurnBar and ActionMenu show it. DmScreen owns this and remembers for undo.

const GOLD := Color("f7cd72")
const HURT := Color("ff8d74")
const HEALED := Color("8ff0a4")
const MAGIC := Color("9cc4ff")
const DIM := Color(1.0, 1.0, 1.0, 0.7)
const AIM_COLOR := Color(1.0, 0.45, 0.25)

var battle := Battle.new()
## The DM lets everybody move as they like, without turns.
var free: bool = false
## What is being prepared: something from ActionRules, and at whom.
var act: Dictionary = {}
var targets: Array[Node3D] = []
## Changed by hand for whatever the rules here do not know.
var extra_bonus: int = 0
var extra_damage: int = 0
var chosen_status: String = ""

var _dm: DmScreen
var _bar := TurnBar.new()
var _menu := ActionMenu.new()
var _ring: Decal
var _marks: Array[Decal] = []
var _last_id: int = 0 # Of Battle.follows.
var _under_way: bool = false # Dice are rolling for somebody.
var _shown: String = "" # Whose turn the view went to last.
var _time: float = 0.0


func build(dm: DmScreen, hud: CanvasLayer) -> void:
	_dm = dm
	hud.add_child(_bar)
	_bar.build()
	_bar.hide()
	_bar.asked.connect(roll_initiative)
	_bar.chosen.connect(hand_to)
	hud.add_child(_menu)
	_menu.build(self)
	_menu.hide()
	_ring = Creature.new_ring(1)
	_ring.modulate = GOLD
	_ring.hide()
	add_child(_ring)


# --- Who is there ---

func key_of(who: Node3D) -> String:
	return "c%d" % (who as Creature).number if who is Creature else "p%d" % _dm.party().find(who as Player)


func fighters() -> Array[Battle.Fighter]:
	var found: Array[Battle.Fighter] = []
	for who: Node3D in _dm.party() + _dm.creatures:
		if who is Creature and (who as Creature).waiting:
			continue
		var one := Battle.Fighter.new()
		var sheet := DmScreen.sheet_of(who)
		one.key = key_of(who)
		one.who = who
		one.side = side_of(who)
		one.turns = maxi(NpcRules.from_rank(sheet, "turns"), 1) if sheet.is_npc else 1
		one.initiative = sheet.initiative()
		one.able = sheet.hp() > 0
		found.append(one)
	return found


func side_of(who: Node3D) -> Battle.Side:
	return (who as Creature).side_in(_dm.combat.title) if who is Creature else Battle.Side.HEROES


## Whoever has the turn, or nobody.
func current() -> Node3D:
	if not is_on() or battle.current == "":
		return null
	var one := Battle.find(battle.current, fighters())
	return one.who if one != null else null


## Whoever does what is prepared: usually the one whose turn it is, but free attacks can be anybody's.
func doer() -> Node3D:
	return _who_is(act["by"]) if str(act.get("by", "")) != "" else current()


## Whom the menu is about.
func speaker() -> Node3D:
	if not act.is_empty():
		return doer()
	var next := next_follow()
	return _who_is(next["who"]) if not next.is_empty() else current()


func _who_is(key: String) -> Node3D:
	var one := Battle.find(key, fighters())
	return one.who if one != null and is_on() else null


## Whether turns are being taken.
func is_on() -> bool:
	return _dm.combat.active and not free


func is_guarding(who: Node3D) -> bool:
	return is_on() and battle.guards.has(key_of(who))


## Whoever covers somebody, as long as they are near enough and still stand.
func cover_of(who: Node3D) -> Node3D:
	for key: String in battle.guards:
		if battle.guards[key] == key_of(who):
			var one := Battle.find(key, fighters())
			if one != null and one.able and _dm.combat.distance(one.who, who) <= int(ActionRules.guard(DmScreen.sheet_of(one.who))["reach"].x):
				return one.who
	return null


# --- The order ---

func begin() -> void:
	battle.reset()
	_stop()


func finish() -> void:
	battle.reset()
	_stop()
	refresh()


## Everybody on the heroes' side rolls. One leads, and each of the others who reaches 10 adds 1.
func roll_initiative(leader: Player = null) -> void:
	if not is_on() or battle.started or _under_way:
		return
	if leader == null:
		leader = _dm.party()[0]
	var help := 0
	for player in _dm.party():
		if player != leader and ActionRules.reaches(ActionRules.judge(_pick_for(player.sheet, "dexterity", "insight"), player.sheet.initiative()), ActionRules.NORMAL_LEVEL):
			help += 1
	var bonus := leader.sheet.initiative() + help
	var before := _dm._snapshot()
	_under_way = true
	_dm.roll_check([leader.sheet.die("dexterity"), leader.sheet.die("insight")] as Array[int], "Initiative", false, func(rolls: Array[Vector2i]) -> void:
		_under_way = false
		var result := ActionRules.judge(rolls, bonus)
		var level := highest_initiative()
		var first := ActionRules.reaches(result, level)
		battle.start(first, fighters())
		_dm.show_outcome("Initiative", rolls, bonus, [_line("The heroes begin every round." if first else "The foes begin every round.", HEALED if first else HURT),
				_line("Their highest Initiative is %d." % level, DIM, true)], false)
		_dm._remember(before)
		_dm._changed())
	refresh()


func highest_initiative() -> int:
	var highest := 0
	for one in fighters():
		if one.side == Battle.Side.FOES and one.able:
			highest = maxi(highest, one.initiative)
	return highest


func end_turn() -> void:
	if current() == null or _under_way or not may_command(current()):
		return
	_dm._remember()
	_stop()
	battle.end_turn(fighters())
	_dm._changed()


## Another one of the same side goes now, chosen in the bar at the top.
func hand_to(key: String) -> void:
	if current() == null or _under_way or not may_command(current()):
		return
	var before := _dm._snapshot()
	if battle.hand_to(key, fighters()):
		_stop()
		_dm._remember(before)
		_dm._changed()


## The DM gives somebody their move and action back.
func act_again() -> void:
	if current() == null or not _dm.open or _under_way:
		return
	_dm._remember()
	battle.moved = false
	battle.acted = false
	battle.follows.clear()
	battle.used.clear()
	_dm._changed()


## Whether whoever sits here decides for somebody: the DM for everybody, players only for their own.
func may_command(who: Node3D) -> bool:
	return who != null and (_dm.open or who == _dm._own_piece())


func may_move(who: Node3D) -> bool:
	return not is_on() or (who == current() and not battle.moved and not _under_way)


## Call after somebody set off on their own feet, and not where the DM put them.
func has_moved(who: Node3D) -> void:
	if is_on() and who == current():
		battle.moved = true
		refresh()


func set_free(on: bool) -> void:
	free = on
	_stop()
	_dm._changed()


# --- Preparing something ---

func prepare(what: Dictionary) -> void:
	act = what.duplicate(true)
	targets.clear()
	extra_bonus = 0
	extra_damage = 0
	chosen_status = act["choose_status"][0] if not (act["choose_status"] as Array).is_empty() else ""
	if act["selfish"]:
		targets.append(doer())
	if act["at"] != "" and _who_is(act["at"]) != null:
		targets.append(_who_is(act["at"]))
	refresh()


func _stop() -> void:
	act = {}
	targets.clear()
	_under_way = false
	_menu.go_to(ActionMenu.Page.MAIN)


## The dice under way no longer count. What was prepared is still there.
func call_off() -> void:
	_under_way = false
	_dm._changed()


func put_back() -> void:
	act = {}
	targets.clear()
	refresh()


## Whether a click on somebody means them as a target.
func is_aiming() -> bool:
	return is_on() and not act.is_empty() and not _under_way and int(act["many"]) > 0 and not act["selfish"] and may_command(doer())


func press_on(who: Node3D) -> void:
	if not is_aiming() or who == null:
		return
	if who in targets:
		targets.erase(who)
	elif why_not(who) == "":
		if int(act["many"]) == 1:
			targets.clear()
		if targets.size() < int(act["many"]):
			targets.append(who)
	refresh()


## Why somebody cannot be a target, or nothing if they can.
func why_not(who: Node3D) -> String:
	var from := doer()
	var sheet := DmScreen.sheet_of(who)
	if from == null or act.is_empty():
		return "nobody acts"
	if who is Creature and ((who as Creature).waiting or ((who as Creature).secret and not _dm.open)):
		return "unseen"
	if sheet.hp() <= 0:
		return "fallen"
	if act["at"] != "" and key_of(who) != act["at"]:
		return "not the one"
	if who == from:
		return "" if act["helps"] and act["what"] != "guard" and act["follow"].get("who", "") != "ally" else "not themselves"
	var away := _dm.combat.distance(from, who)
	var reach: Vector2i = act["reach"]
	if reach.x >= 0 and away > reach.x:
		return "too far"
	if away <= reach.y:
		return "too near"
	if act["what"] == "guard" and battle.guards.get(key_of(who), "") != "":
		return "covers somebody"
	if act["melee"] and cover_of(who) != null:
		return "covered"
	if not _dm.combat.sees(from, who):
		return "out of sight"
	if int(act["apart"]) > 0:
		for other in targets:
			if other != who and _dm.combat.distance(other, who) > int(act["apart"]):
				return "too far from the others"
	return ""


func possible_targets() -> Array[Node3D]:
	var found: Array[Node3D] = []
	if not is_aiming():
		return found
	var mine := side_of(doer())
	var wants_friends: bool = act["helps"]
	var others: Array[Node3D] = []
	for one in fighters():
		if why_not(one.who) == "" or one.who in targets:
			(found if (one.side == mine) == wants_friends and one.side != Battle.Side.NOBODY else others).append(one.who)
	return found + others


func mp_cost() -> int:
	return int(act["mp"]) * (maxi(targets.size(), 1) if act["each"] else 1)


## What still keeps it from happening, or nothing.
func missing() -> String:
	var who := doer()
	if who == null or act.is_empty():
		return "Nothing is prepared."
	var sheet := DmScreen.sheet_of(who)
	if _dm.combat.is_moving(who):
		return "Still on the way."
	if targets.size() < int(act["needs"]):
		return "Choose a target on the map."
	for one in targets:
		if one != who and why_not(one) != "":
			return "%s: %s." % [name_of(one), why_not(one)]
	if mp_cost() > sheet.mp():
		return "Costs %d MP, but only %d are left." % [mp_cost(), sheet.mp()]
	if int(act["ip"]) > sheet.ip():
		return "Costs %d IP, but only %d are left." % [act["ip"], sheet.ip()]
	return ""


# --- Doing it ---

## Rolls whatever the action needs. What comes of it follows once the dice lie still.
func confirm() -> void:
	var who := doer()
	if _under_way or (battle.acted and not act.get("free", false)) or not may_command(who) or missing() != "":
		return
	var before := _dm._snapshot()
	var doing := act.duplicate(true)
	var at := targets.duplicate()
	if not at.is_empty() and at[0] != who:
		_face(who, at[0])
	if not doing["rolls"] and doing["price"] == "":
		_resolve(who, doing, at, [] as Array[Vector2i], before)
		return
	_under_way = true
	var sheet := DmScreen.sheet_of(who)
	var dice: Array[int] = [sheet.die(doing["first"] if doing["rolls"] else doing["price"])]
	if doing["rolls"]:
		dice.append(sheet.die(doing["second"]))
	_dm.roll_check(dice, "%s: %s" % [name_of(who), doing["name"]], _is_secret(who), func(rolls: Array[Vector2i]) -> void:
		_under_way = false
		if is_instance_valid(who) and at.all(func(one: Variant) -> bool: return is_instance_valid(one)):
			_resolve(who, doing, at, rolls, before))
	refresh()


func _is_secret(who: Node3D) -> bool:
	return who is Creature and (who as Creature).is_hidden()


func _resolve(who: Node3D, doing: Dictionary, at: Array[Node3D], rolls: Array[Vector2i], before: Dictionary) -> void:
	var sheet := DmScreen.sheet_of(who)
	var lines: Array[Dictionary] = []
	var bonus: int = int(doing["bonus"]) + extra_bonus + (ActionRules.GUARD_BONUS if doing["against"] == "opposed" and is_guarding(who) else 0)
	var result := ActionRules.judge(rolls, bonus) if doing["rolls"] else {}
	sheet.change(&"mp", sheet.mp() - mp_cost())
	if int(doing["ip"]) > 0:
		sheet.change(&"ip", sheet.ip() - int(doing["ip"]))
	if doing["rolls"] and result["critical"]:
		lines.append(_line("Critical success! An opportunity for %s." % name_of(who), GOLD))
	elif doing["rolls"] and result["fumble"]:
		lines.append(_line("Fumble. An opportunity for the other side%s." % (", and a Fabula Point for %s" % name_of(who) if who is Player else ""), HURT))
	var paid := 0
	if doing["price"] != "" and not doing["rolls"]:
		paid = rolls[0].y
		_pay_hp(who, paid, lines)
	var stood := at.map(func(one: Node3D) -> bool: return DmScreen.sheet_of(one).hp() > 0)
	var missed := at.map(func(one: Node3D) -> bool: return doing["what"] == "attack" and not ActionRules.reaches(result, DmScreen.sheet_of(one).defense()))
	match doing["what"]:
		"guard":
			battle.guards[key_of(who)] = key_of(at[0]) if not at.is_empty() else ""
			lines.append(_line("%s guards%s." % [name_of(who), " and covers " + name_of(at[0]) if not at.is_empty() else ""], MAGIC))
		"study":
			lines.append(_line("Learns something new." if result["total"] >= ActionRules.STUDY[0] and not result["fumble"] else "Learns nothing certain.", GOLD))
			if not at.is_empty() and not result["fumble"]:
				for words in ActionRules.learned_from(DmScreen.sheet_of(at[0]), result["total"]):
					lines.append(_line(words, Color.WHITE))
		"objective", "other":
			_go_for_goal(doing, at, result, lines)
		_:
			for one in at:
				_strike(who, one, doing, result, lines)
			if doing["text"] != "":
				lines.append(_line(doing["text"], DIM))
	_show_deed(who, doing)
	battle.acted = battle.acted or not doing["free"]
	_follow_up(who, doing, at, paid, result, stood, missed)
	_dm._remember(before)
	_dm.show_outcome("%s: %s" % [name_of(who), doing["name"]], rolls, bonus, lines, _is_secret(who))
	act = {}
	targets.clear()
	_menu.go_to(ActionMenu.Page.MAIN)
	var choices := choices_of(next_follow())
	if choices.size() == 1:
		prepare(choices[0])
	_dm._changed()


# --- Free attacks ---

## What comes after something was done: the second of two strikes, the free attack a skill or spell grants, and answers from whoever was struck.
func _follow_up(who: Node3D, doing: Dictionary, at: Array[Node3D], paid: int, result: Dictionary, stood: Array, missed: Array) -> void:
	battle.follows = battle.follows.filter(func(one: Dictionary) -> bool: return not doing["free"] or one["id"] != doing["id"])
	var next: Array = []
	if not (doing["then"] as Dictionary).is_empty():
		next.append(_new_follow(doing["name"], who, {"only": doing["then"]}))
	var rule: Dictionary = doing["follow"]
	if not rule.is_empty() and rule["when"] == "" and DmScreen.sheet_of(who).hp() > 0:
		rule = rule.duplicate(true)
		rule["damage"] += paid if rule["rolled"] else 0
		for one: Node3D in [who] if rule["who"] == "self" else at:
			next.append(_new_follow(doing["name"], one, {"rule": rule}))
	for index in at.size() if doing["what"] == "attack" else 0:
		var one := at[index]
		var sheet := DmScreen.sheet_of(one)
		if sheet.hp() <= 0:
			if stood[index]:
				for answer in ActionRules.waiting_for(sheet, "falls"):
					next.append(_new_follow(answer["title"], one, {"rule": answer["rule"]}))
			continue
		if not doing["melee"] or side_of(one) == side_of(who):
			continue
		for answer in ActionRules.waiting_for(sheet, "attacked") + (ActionRules.waiting_for(sheet, "missed") if missed[index] else ([] as Array[Dictionary])):
			if answer["rule"]["even"] and int(result["total"]) % 2 != 0:
				continue
			var made := _new_follow(answer["title"], one, {"rule": answer["rule"], "at": key_of(who)})
			if choices_of(made).any(func(choice: Dictionary) -> bool: return _in_reach(one, who, choice)):
				next.append(made)
	battle.follows = next + battle.follows


func _new_follow(title: String, who: Node3D, more: Dictionary) -> Dictionary:
	_last_id += 1
	var made := {"id": _last_id, "title": title, "who": key_of(who), "at": "", "rule": {}, "only": {}}
	made.merge(more, true)
	return made


func _in_reach(from: Node3D, who: Node3D, doing: Dictionary) -> bool:
	var away := _dm.combat.distance(from, who)
	var reach: Vector2i = doing["reach"]
	return (reach.x < 0 or away <= reach.x) and away > reach.y and _dm.combat.sees(from, who)


## The first free attack that whoever sits here decides about, or nothing.
func next_follow() -> Dictionary:
	if is_on():
		for one: Dictionary in battle.follows:
			if may_command(_who_is(one["who"])):
				return one
	return {}


## The attacks to choose from for a free attack, ready to be prepared.
func choices_of(follow: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if follow.is_empty() or _who_is(follow["who"]) == null:
		return found
	if follow["only"].is_empty():
		found = ActionRules.free_attacks(DmScreen.sheet_of(_who_is(follow["who"])), follow["rule"], follow["title"])
	else:
		found.append(follow["only"].duplicate(true))
	for one in found:
		one.merge({"free": true, "by": follow["who"], "at": follow["at"], "id": follow["id"]}, true)
	return found


## Nobody has to make a free attack.
func skip_follow() -> void:
	var next := next_follow()
	if next.is_empty() or _under_way:
		return
	_dm._remember()
	battle.follows = battle.follows.filter(func(one: Dictionary) -> bool: return one["id"] != next["id"])
	put_back()
	_dm._changed()


## Skills that grant a free attack after something else was done this turn. Whether that was the right thing is up to the table.
func offers() -> Array[Dictionary]:
	var who := current()
	if who == null or not battle.acted:
		return [] as Array[Dictionary]
	var sheet := DmScreen.sheet_of(who)
	var found := ActionRules.waiting_for(sheet, "acted")
	if battle.guards.get(key_of(who), "nobody") == "": # Without covering anybody.
		found += ActionRules.waiting_for(sheet, "guards")
	return found.filter(func(one: Dictionary) -> bool: return not battle.used.has(one["title"]))


func take_offer(offer: Dictionary) -> void:
	if _under_way or not may_command(current()):
		return
	_dm._remember()
	battle.used[offer["title"]] = true
	battle.follows.push_front(_new_follow(offer["title"], current(), {"rule": offer["rule"]}))
	var choices := choices_of(next_follow())
	if choices.size() == 1:
		prepare(choices[0])
	_dm._changed()


## Whoever is gone or has fallen makes no free attack, except the last one that falling grants. Nor is one made on them.
func _drop_follows() -> void:
	battle.follows = battle.follows.filter(func(one: Dictionary) -> bool:
		var who := _who_is(one["who"])
		var at := _who_is(one["at"]) if one["at"] != "" else null
		return who != null and (DmScreen.sheet_of(who).hp() > 0 or one["rule"].get("when", "") == "falls") and (one["at"] == "" or (at != null and DmScreen.sheet_of(at).hp() > 0)))


## HP given up for something. Nothing makes that less.
func _pay_hp(who: Node3D, many: int, lines: Array[Dictionary]) -> void:
	var sheet := DmScreen.sheet_of(who)
	var was_weak := sheet.in_crisis()
	sheet.change(&"hp", maxi(sheet.hp() - many, 0))
	lines.append(_line("%s gives up %d HP." % [name_of(who), many], HURT))
	_dm.tags().pop(who, str(many), HURT)
	if sheet.hp() == 0:
		lines.append(_line("%s is down, and cannot go on." % name_of(who), GOLD))
	elif sheet.in_crisis() and not was_weak:
		lines.append(_line("%s is in Crisis." % name_of(who), GOLD))


## Everything one action does to one target.
func _strike(who: Node3D, one: Node3D, doing: Dictionary, result: Dictionary, lines: Array[Dictionary]) -> void:
	var sheet := DmScreen.sheet_of(one)
	var title := name_of(one)
	if doing["rolls"]:
		var level := 0
		var hit := true
		match doing["against"]:
			"defense":
				level = sheet.defense()
				hit = ActionRules.reaches(result, level)
			"magic_defense":
				level = sheet.magic_defense()
				hit = ActionRules.reaches(result, level)
			"fixed":
				level = int(doing["level"])
				hit = ActionRules.reaches(result, level)
			"opposed":
				var other := _answer(one, doing, result)
				hit = ActionRules.compare(result, other) > 0
				lines.append(_line("%s rolls %d against it." % [title, other["total"]], DIM))
		if level > 0:
			lines.append(_line("%s needs %d to be reached." % [title, level], DIM, true))
		if not hit:
			lines.append(_line("Misses %s." % title if doing["what"] in ["attack", "spell"] else "%s holds out." % title, DIM))
			_dm.tags().pop(one, "Miss", DIM)
			return
	if doing["what"] == "attack" and not doing["deals"]:
		lines.append(_line("Hits %s." % title, GOLD))
	if doing["deals"]:
		var amount: int = int(doing["damage"]) + extra_damage + (0 if doing["flat"] or doing["no_high"] or not doing["rolls"] else int(result["high"]))
		var how := ActionRules.takes(sheet, doing["type"], is_guarding(one), doing["ignores"])
		_hurt(one, ActionRules.suffered(amount, how), doing["type"], how, lines)
	if int(doing["drains"]) > 0:
		var drained := mini(int(doing["drains"]) + int(result["high"]), sheet.mp())
		sheet.change(&"mp", sheet.mp() - drained)
		lines.append(_line("%s loses %d MP." % [title, drained], MAGIC))
		_dm.tags().pop(one, "-%d MP" % drained, MAGIC)
	if int(doing["hp"]) > 0:
		_hurt(one, -int(doing["hp"]), "", "", lines)
	if int(doing["back"]) > 0:
		var before := sheet.mp()
		sheet.change(&"mp", mini(before + int(doing["back"]), sheet.most_mp()))
		lines.append(_line("%s recovers %d MP." % [title, sheet.mp() - before], MAGIC))
		_dm.tags().pop(one, "+%d MP" % (sheet.mp() - before), MAGIC)
	if int(doing["cure"]) > 0:
		var gone: Array = sheet.statuses.duplicate() if int(doing["cure"]) > 1 else ([chosen_status] if chosen_status in sheet.statuses else sheet.statuses.slice(0, 1))
		for status: String in gone:
			sheet.change(&"status", [status, false])
		lines.append(_line("%s is no longer %s." % [title, " or ".join(gone)] if not gone.is_empty() else "%s suffers from nothing." % title, HEALED))
	if sheet.hp() <= 0:
		return
	var causes: Array = doing["statuses"].duplicate()
	if doing["what"] == "hinder" and chosen_status != "":
		causes.append(chosen_status)
	for status: String in causes:
		if status in sheet.statuses:
			lines.append(_line("%s suffers %s already." % [title, status], DIM))
			continue
		sheet.change(&"status", [status, true])
		lines.append(_line("%s suffers %s." % [title, status] if status in sheet.statuses else "%s is immune to %s." % [title, status], GOLD))
		_dm.tags().pop(one, status.capitalize() if status in sheet.statuses else "Immune", GOLD)


## Takes HP away, or gives them back if `lost` is below 0.
func _hurt(one: Node3D, lost: int, type: String, how: String, lines: Array[Dictionary]) -> void:
	var sheet := DmScreen.sheet_of(one)
	var title := name_of(one)
	var was_weak := sheet.in_crisis()
	var before := sheet.hp()
	sheet.change(&"hp", clampi(before - lost, 0, sheet.most_hp()))
	if lost < 0:
		lines.append(_line("%s recovers %d HP%s." % [title, sheet.hp() - before, " from it" if how == "absorbs" else ""], HEALED))
		_dm.tags().pop(one, "+%d" % (sheet.hp() - before), HEALED)
	else:
		var about: String = {"vulnerable": " Vulnerable!", "resistant": " Resisted.", "immune": " Immune."}.get(how, "")
		lines.append(_line("%s suffers %d %s.%s" % [title, lost, (type + " damage").strip_edges(), about], HURT))
		_dm.tags().pop(one, str(lost) if lost > 0 else "Immune", HURT)
	lines.append(_line("%s has %d of %d HP left." % [title, sheet.hp(), sheet.most_hp()], DIM, one is Creature))
	if sheet.hp() == 0:
		lines.append(_line("%s is down. Surrender, or sacrifice?" % title if one is Player else "%s is defeated." % title, GOLD))
	elif sheet.in_crisis() and not was_weak:
		lines.append(_line("%s is in Crisis." % title, GOLD))


## A goal within the fight, against somebody or against a number from the DM.
func _go_for_goal(doing: Dictionary, at: Array[Node3D], result: Dictionary, lines: Array[Dictionary]) -> void:
	var ahead: int = int(result["total"]) - int(doing["level"])
	var good := ActionRules.reaches(result, int(doing["level"]))
	if not at.is_empty():
		var other := _answer(at[0], doing, result)
		ahead = int(result["total"]) - int(other["total"])
		good = ActionRules.compare(result, other) > 0
		lines.append(_line("%s rolls %d against it." % [name_of(at[0]), other["total"]], DIM))
	lines.append(_line("It works." if good else "It does not work.", HEALED if good else HURT))
	if good and doing["what"] == "objective":
		var many := ActionRules.progress(ahead)
		lines.append(_line("With a Clock, that is %d section%s." % [many, "" if many == 1 else "s"], DIM))


## The other side of an opposed check, rolled again for as long as nobody is ahead.
func _answer(one: Node3D, doing: Dictionary, result: Dictionary) -> Dictionary:
	var other := {}
	for again in 50:
		other = ActionRules.judge(_pick_for(DmScreen.sheet_of(one), doing["first"], doing["second"]), ActionRules.GUARD_BONUS if is_guarding(one) else 0)
		if ActionRules.compare(result, other) != 0:
			break
	return other


func _pick_for(sheet: CharacterSheet, first: String, second: String) -> Array[Vector2i]:
	var rolls: Array[Vector2i] = []
	for attribute: String in [first, second]:
		rolls.append(Vector2i(sheet.die(attribute), _dm.dice.pick(sheet.die(attribute))))
	return rolls


## Changing gear is the whole action, however many things change hands.
func wear(index: int, on: bool) -> void:
	var who := current()
	if not may_command(who) or _under_way:
		return
	_dm.change_sheet(who, &"wear", [index, on])
	battle.acted = true
	refresh()


func _line(words: String, color: Color, only_dm: bool = false) -> Dictionary:
	return {"text": words, "color": color, "dm": only_dm}


# --- Looks ---

func name_of(who: Node3D) -> String:
	return (who as Creature).title if who is Creature else DmScreen.character_of(who as Player)


func _face(who: Node3D, other: Node3D) -> void:
	var way := other.global_position - who.global_position
	if Vector2(way.x, way.z).length() < 0.1:
		return
	var angle := atan2(-way.x, -way.z)
	if who is Creature:
		(who as Creature).facing = angle
	else:
		(who as Player).turn_by(angle_difference((who as Player).model().rotation.y, angle))


func _show_deed(who: Node3D, doing: Dictionary) -> void:
	var how: StringName = {"attack": &"strike", "spell": &"cast", "skill": &"cast", "item": &"use", "guard": &"guard"}.get(doing["what"], &"")
	if how == &"strike" and not doing["melee"]:
		how = &"shoot"
	if how == &"":
		return
	if who is Creature:
		(who as Creature).show_deed(how)
	else:
		(who as Player).model().show_deed(how)


## Call after anything changed.
func refresh() -> void:
	if not _dm.combat.active:
		_bar.hide()
		_menu.hide()
		_shown = ""
		return
	if is_on() and not _under_way:
		var before := battle.current
		battle.tend(fighters())
		if battle.current != before:
			act = {}
			targets.clear()
			_menu.go_to(ActionMenu.Page.MAIN)
		_drop_follows()
	var who := current()
	var is_unseen := who != null and _is_secret(who) and not _dm.open
	_bar.visible = is_on()
	if _bar.visible:
		_bar.show_turns(self, fighters(), _dm.open, _under_way)
	var about := speaker()
	_menu.visible = about != null and may_command(about) and not _under_way and not _dm.sheet_is_open()
	if _menu.visible:
		_menu.show_for(about)
	if who != null and not is_unseen and _shown != "%s %d" % [battle.current, battle.round]:
		_shown = "%s %d" % [battle.current, battle.round]
		_dm.camera.glance(_dm.combat.goal_of(who))
		if _dm.open:
			_dm.choose_turn(who)


func _process(delta: float) -> void:
	_time += delta
	var who := current() if _dm != null else null
	_ring.visible = who != null and _dm.watching and not (_is_secret(who) and not _dm.open)
	if _ring.visible:
		var wide := Combat.width_of(who) * CombatGrid.SQUARE * (1.32 + 0.06 * sin(_time * 3.0))
		_ring.size = Vector3(wide, 1.3, wide)
		_ring.emission_energy = 2.2 + sin(_time * 3.0) * 0.8
		_ring.global_position = who.global_position
	if _dm != null:
		_dm.tags().turn = who if _ring.visible else null
		_show_marks()


## Rings around whoever can be aimed at, brighter around those who are.
func _show_marks() -> void:
	var these := possible_targets() if is_aiming() else ([] as Array[Node3D])
	while _marks.size() < these.size():
		var mark := Creature.new_ring(1)
		mark.modulate = AIM_COLOR
		add_child(mark)
		_marks.append(mark)
	for index in _marks.size():
		_marks[index].visible = index < these.size()
		if index < these.size():
			var wide := Combat.width_of(these[index]) * CombatGrid.SQUARE * 1.14
			_marks[index].size = Vector3(wide, 1.3, wide)
			_marks[index].emission_energy = 3.0 if these[index] in targets else 0.6
			_marks[index].modulate = AIM_COLOR if these[index] in targets else Color(AIM_COLOR, 0.65)
			_marks[index].global_position = these[index].global_position
