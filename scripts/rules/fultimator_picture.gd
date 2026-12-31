class_name FultimatorPicture
extends RefCounted
## Turns a picture saved from Fultimator, a free website for making characters, into a character sheet:
## the card of an NPC or the long sheet of a player. Names are looked up in the Rulebook, so none is written here.
## Numbers the picture shows but the sheet would work out differently become bonuses, so both always agree.

## Pictures narrower than this were shrunk on the way, and their small print is gone.
const NARROWEST: int = 640
const PLAYER_WIDTH: int = 1500
## The order of the damage types on a card, as it names them, and the label of each of NpcRules.HOW as black and white squares.
const TYPES: Array[String] = ["physical", "air", "bolt", "dark", "earth", "fire", "ice", "light", "poison"]
const LABEL := Vector2i(10, 8)
const LABELS: Dictionary[String, String] = {
	"vulnerable": "##.##.#.####.#..#.####.#..#.##.#.#..#.##.#.#..#.##.###..#.##.###..#.##..#...####",
	"resistant": "####..###.##.#..#..###.#..#..#####..##..##.#....####.#..#..###.#..#..###.##.####",
	"immune": "##.##...####.##...####.###.#####.###.#####.###.#.###.#####.###.##.#..###.##.#..#",
	"absorbs": ".##...###..###..#.##.###..#.##.#.#..######.#..#.######..#..#####..#.###..##.###."}
## The last digit of each die as `PictureWords.last_shape` draws it, in both looks and both kinds of picture.
const DICE_SHAPES: Dictionary[int, Array] = {
	6: ["089991692097790098795750792198790089790089693098079992", "179993594197692076693541698898692079692079594089189995", "189992695496793286797871797697793298793298597497058871", "289981794595892385897861896796892397892397696696068860", "289992692096790065797861792187790088790088694087069981", "389981891494980274983530998895980197980197881296399992", "399981870294960184965620971394960196960187970196499992"],
	8: ["179961791296880097692495299992890296880098890297179971", "189993693198792088395396299994692088791088693198289993", "289992794497793397397794498894793397793397696696068860", "299991680085680085491293198981680195870086780085299991", "299991890098890098693396399992890198990098890198189981", "389994892299991199694397499995992199991199992299499994", "399981893596892496596893597892892496892496795795178850"],
	10: ["179960693595790396790396790396790396790396693495179970", "189980693495791396791396791396791396791396595794068850", "189981694496691197691197691197691197691197496695058860", "289982892298880089880089880089880089880089791198299993", "289982892298880089880089880089880089880089891198299993", "389982891297980088980088980088980088980088881297399992", "599994970197970188970188970188970188970188970197599994"],
	12: ["189970496595693396573694003980029910089300397000599993", "189992597498695198574497001992019930189500398000599997", "289981793397892198671396002991028810199200694000799996", "289981893496991297771495003981029810299200693000899995"],
}
const TITLES: Array[String] = ["Immunities", "Basic attacks", "Spells", "Other actions", "Special rules", "Rare equipment", "Equipment", "Notes"]
const LINE_GAP: float = 54.0 # Lines of one thing are closer than this, and things farther apart.

var title: String = ""
var is_npc: bool = false
var sheet: CharacterSheet
## What could not be read for sure, in plain words.
var doubts: Array[String] = []

var _words: PictureWords
var _notes: Array[String] = []
var _dice: Dictionary = {}
var _closer: Array[Array] = []
var _shown_types: Dictionary[String, String] = {}


## Reads a picture into a new sheet. Takes a few seconds. Nothing if it is not one of Fultimator's; `why` then says so.
static func read(place: String, why: Array[String]) -> FultimatorPicture:
	var size := Image.load_from_file(place)
	if size != null and size.get_width() < NARROWEST:
		why.append("This picture is too small to read. Use the file that Fultimator saved, not a copy from a chat or a screenshot, and not the short character sheet.")
		return null
	var words := PictureWords.read(place, why)
	if words == null:
		return null
	var made := FultimatorPicture.new()
	made._words = words
	made.sheet = CharacterSheet.new()
	made.title = place.get_file().get_basename().trim_suffix("_sheet").replace("_", " ")
	if not words.find("Typical Traits").is_empty() or _starts(words, "Typical Traits"):
		made.is_npc = true
		made.sheet.is_npc = true
		made._read_card()
	elif words.picture.get_width() >= PLAYER_WIDTH and not words.find("Fabula Points", Rect2(), 0.7).is_empty() or not words.find("Free benefits").is_empty():
		made._read_player()
	else:
		why.append("This does not look like a picture from Fultimator.")
		return null
	made.sheet.notes = "\n".join(made._notes)
	return made


static func _starts(words: PictureWords, with: String) -> bool:
	return words.parts().any(func(one: Dictionary) -> bool: return PictureWords.plain(one["text"]).begins_with(PictureWords.plain(with)))


# --- Shared ---

static func _find(pattern: String, words: String) -> RegExMatch:
	return RegEx.create_from_string(pattern).search(words)


## The one of these names that was meant, or nothing.
static func _meant(words: String, names: Array, least: float = 0.8) -> String:
	var best := ""
	for one: String in names:
		var alike := PictureWords.likeness(words, one)
		if alike >= least:
			least = alike + 0.0001
			best = one
	return best


## The size of a die in something like "DEXdlO", or 0.
static func _die_in(words: String) -> int:
	var digits := str(PictureWords.number(words.right(3)))
	for die: int in [12, 10, 8, 6]:
		if digits.ends_with(str(die)):
			return die
	return 0


## A die by its shape, which is surer than reading it. 0 if there is none.
func _die_at(within: Rect2) -> int:
	var shape := _words.last_shape(within)
	var best := 0
	var most := 0.86
	for die in DICE_SHAPES:
		for one: String in DICE_SHAPES[die]:
			if PictureWords.same_shape(shape, one) > most:
				most = PictureWords.same_shape(shape, one)
				best = die
	return best


## An Attribute from its three letters, which are often read a little wrong.
static func _attribute(short: String) -> String:
	var best := ""
	var least := 0.6
	for one in CharacterSheet.ATTRIBUTES:
		var alike := PictureWords.likeness(short.left(3), CharacterSheet.SHORT[one])
		if alike > least:
			least = alike
			best = one
	return best


## The two Attributes and the bonus of a Check: ["might", "might", 2], or nothing.
static func _check_in(words: String) -> Array:
	words = words.replace("lNS", "INS").replace("|NS", "INS").replace("1NS", "INS")
	var found := _find("([DIMW][A-Za-z1]{2})\\s*\\+\\s*([DIMW][A-Za-z1]{2})[\\])IO}]?\\s*(?:\\+\\s*([\\dIOl]{1,2}))?", words)
	if found == null or _attribute(found.get_string(1)) == "" or _attribute(found.get_string(2)) == "":
		return []
	return [_attribute(found.get_string(1)), _attribute(found.get_string(2)), maxi(PictureWords.number(found.get_string(3)), 0)]


static func _damage_in(words: String) -> RegExMatch:
	return _find("(?:HR|I-IR|IR|HIR|KHR)\\s*\\+\\s*([\\dIOl]{1,2})", words)


## "LVL 12", or only the 12.
static func _level_in(words: String) -> RegExMatch:
	var found := _find("L[VWY][LI1]\\s*([\\dIO]{1,2})(?=\\s|$)", words)
	return found if found != null else _find("(?:^|\\s)([\\dIO]{1,2})(?=\\s|$)", words)


## "MARY ANN" as "Mary Ann". Numerals and single letters stay.
static func _as_name(words: String) -> String:
	var made: Array[String] = []
	for word in words.strip_edges().split(" ", false):
		made.append(word.left(1).to_upper() + (word.substr(1).to_lower() if word == word.to_upper() and _find("^[IVX]+$", word) == null else word.substr(1)))
	return " ".join(made)


## The name in the picture, or the one in the name of its file, which cannot be misread, if it is the same.
func _settle_title(read_as: String) -> void:
	title = _as_name(title if PictureWords.likeness(title, read_as) > 0.65 else read_as)


func _set_dice(level_hint: Dictionary) -> void:
	for attribute in CharacterSheet.ATTRIBUTES:
		if int(_dice.get(attribute, 0)) == 0:
			var guess := int(level_hint.get(attribute, 0))
			_dice[attribute] = guess if guess in CharacterSheet.DICE else 8
			if not guess in CharacterSheet.DICE:
				doubts.append("The die of %s could not be read. It is a d8 for now." % attribute.capitalize())
		sheet.set(attribute, _dice[attribute])


## A bonus for whatever the picture shows more or less of. Below 0 means it could not be read.
func _make_agree(field: StringName, shown: int, now: int) -> void:
	if shown >= 0 and shown != now:
		sheet.set(field, int(sheet.get(field)) + shown - now)


# --- The card of an NPC ---

func _read_card() -> void:
	var wide := float(_words.picture.get_width())
	var bands := _bands()
	var stats := _stats_row()
	if stats < 0.0:
		doubts.append("The row with the dice could not be read.")
		stats = 200.0
	var header := _header()
	_read_header(header, wide, stats)
	var cell := wide * 0.125
	var red := _box_of(stats, func(color: Color) -> bool: return color.r > 0.55 and color.g < 0.3 and color.b < 0.35)
	var blue := _box_of(stats, func(color: Color) -> bool: return color.b > 0.6 and color.r < 0.25)
	_closer = _words.look_closer([red, blue, Rect2(blue.end.x + 4.0, stats - 20.0, wide - blue.end.x - 4.0, 40.0),
			Rect2(2.0, stats + 43.0, cell - 10.0, 40.0), Rect2(cell + 4.0, stats + 43.0, cell - 14.0, 40.0)])
	for index in 4:
		var die := _die_at(Rect2(cell * index + cell * 0.48, stats - 19.0, cell * 0.46, 38.0))
		if die > 0:
			_dice[["dexterity", "insight", "might", "willpower"][index]] = die
			continue
		var votes: Array = []
		for one in _words.readings(Rect2(cell * index, stats - 20.0, cell, 40.0)):
			if _die_in(one) > 0:
				votes.append(_die_in(one))
		_dice[["dexterity", "insight", "might", "willpower"][index]] = PictureWords.vote(votes) if not votes.is_empty() else 0
	var shown := _read_right_side()
	var rank := {"initiative": NpcRules.from_rank(sheet, "initiative"), "mp": NpcRules.times(sheet, "mp")}
	var hints := {"willpower": floori((float(shown["mp"]) / rank["mp"] - sheet.level) / 5.0) if shown["mp"] > 0 else 0}
	for pair: Array in [["dexterity", "insight"], ["insight", "dexterity"]]:
		if int(_dice[pair[1]]) > 0 and shown["init"] > 0:
			for more: int in [0, int(rank["initiative"])]:
				var double := 2 * (int(shown["init"]) - more) - int(_dice[pair[1]])
				if double + double % 2 in CharacterSheet.DICE:
					hints[pair[0]] = double + double % 2
	_set_dice(hints)
	_read_affinities(wide, stats + 62.0)
	for index in bands.size():
		var from := bands[index].y
		var to := bands[index + 1].x if index + 1 < bands.size() else float(_words.picture.get_height())
		var name_of := _meant(_words.text(Rect2(0.0, bands[index].x, wide * 0.6, from - bands[index].x)), TITLES, 0.7)
		if name_of == "" and not _words.find(TITLES[0], Rect2(0.0, bands[index].x, wide * 0.25, from - bands[index].x), 0.7).is_empty():
			name_of = TITLES[0]
		match TITLES.find(name_of) if index > 0 or name_of != "" else 0:
			0:
				_read_immunities(Rect2(wide * 0.17, bands[index].x - 4.0, wide, from - bands[index].x + 8.0))
			1:
				for thing in _things(from, to, 80.0):
					_read_attack(thing)
			2:
				for thing in _things(from, to, 80.0):
					_read_spell(thing)
			3, 4:
				for thing in _things(from, to, 80.0 if name_of == TITLES[3] else 0.0):
					_read_rule(thing)
			_:
				for thing in _things(from, to):
					_notes.append(_clean(_words.text(thing[0].merge(thing[-1]))))
	var given := NpcRules.affinities(sheet)
	for type: String in _shown_types:
		if given.get(type, "") != _shown_types[type]:
			doubts.append("%s damage: the card shows %s, but with this Species and these skills it is %s." % [type.capitalize(), _shown_types[type] if _shown_types[type] != "" else "nothing", given[type] if given.get(type, "") != "" else "nothing"])
	# The sheet adds what level, rank and skills give. What the card shows on top of it was typed there.
	var hits := NpcRules.all_attacks(sheet)
	for index in sheet.attacks.size():
		sheet.attacks[index]["bonus"] -= hits[index]["hit"] - sheet.attacks[index]["bonus"]
		if sheet.attacks[index]["deals"]:
			sheet.attacks[index]["damage"] -= hits[index]["deal"] - sheet.attacks[index]["damage"]
	var casts := NpcRules.all_spells(sheet)
	for index in sheet.spells.size():
		if sheet.spells[index]["deals"]:
			sheet.spells[index]["damage"] -= casts[index]["deal"] - sheet.spells[index]["damage"]
	if NpcRules.counts_soldiers(sheet) and _dice.get("soldiers", 0) == 0:
		sheet.replaces = 1
		sheet.replaces = clampi(roundi(float(shown["hp"]) / sheet.most_hp()), 1, 10) if shown["hp"] > 0 else 1
		doubts.append("The card does not say how many soldiers the %s stands for. It is %d for now." % [sheet.rank, sheet.replaces])
	_make_agree(&"hp_bonus", shown["hp"], sheet.most_hp())
	_make_agree(&"mp_bonus", shown["mp"], sheet.most_mp())
	_make_agree(&"initiative_bonus", shown["init"], sheet.initiative())
	_make_agree(&"defense_bonus", _defense_shown(_closer[3], sheet.dexterity), sheet.defense())
	_make_agree(&"magic_defense_bonus", _defense_shown(_closer[4], sheet.insight), sheet.magic_defense())
	for pair: Array in [["hp", "HP"], ["mp", "MP"], ["init", "Initiative"]]:
		if shown[pair[0]] < 0:
			doubts.append("The %s could not be read, so the sheet works it out." % pair[1])


func _stats_row() -> float:
	var votes: Array[float] = []
	for one in _words.parts():
		var box: Rect2 = one["box"]
		if box.position.x < 60.0 and PictureWords.plain(one["text"]).begins_with("DEX"):
			votes.append(box.get_center().y)
	votes.sort()
	return votes[votes.size() / 2] if not votes.is_empty() else -1.0


## The purple stripes with a title: from and to.
func _bands() -> Array[Vector2]:
	var found: Array[Vector2] = []
	var from := -1
	for y in _words.picture.get_height() + 1:
		var color := _words.at(4.0, y)
		var is_purple := y < _words.picture.get_height() and color.b - color.g > 0.14 and color.b > color.r
		if is_purple and from < 0:
			from = y
		elif not is_purple and from >= 0:
			if y - from > 36 and from > 90:
				var many := maxi(roundi((y - from) / 60.0), 1) # Empty parts have only a title, one right below the other.
				for index in many:
					found.append(Vector2(from + (y - from) * index / many, from + (y - from) * (index + 1) / many))
			from = -1
	return found


## Where the stripe with the name ends, to the right and below.
func _header() -> Vector2:
	var made := Vector2(4.0, 4.0)
	while made.x < _words.picture.get_width() - 1 and _is_purple(_words.at(made.x, 4.0)):
		made.x += 1.0
	while made.y < _words.picture.get_height() - 1 and _is_purple(_words.at(4.0, made.y)):
		made.y += 1.0
	return made


static func _is_purple(color: Color) -> bool:
	return color.b - color.g > 0.03


func _read_header(header: Vector2, wide: float, stats: float) -> void:
	_settle_title(_words.text(Rect2(0.0, 0.0, header.x, header.y)))
	var about := _words.readings(Rect2(header.x, 0.0, wide - header.x, header.y))
	var levels: Array = []
	for one in about:
		var found := _level_in(one)
		if found != null and PictureWords.number(found.get_string(1)) in range(1, 61):
			levels.append(PictureWords.number(found.get_string(1)))
		var many := _find("[\\[(]\\s*(\\d)\\s*[\\])]", one)
		if many != null:
			_dice["soldiers"] = int(many.get_string(1))
	if levels.is_empty():
		doubts.append("The level could not be read. It is %d for now." % sheet.level)
	else:
		sheet.level = PictureWords.vote(levels)
	for word in " ".join(about).split(" ", false):
		var species := _meant(word, (Rulebook.npcs().get("species", {}) as Dictionary).keys())
		var rank := _meant(word, Rulebook.npc_list("ranks").map(func(one: Dictionary) -> String: return one["name"]))
		if species != "":
			sheet.species = species
		if rank != "":
			sheet.rank = rank
	if sheet.species == "":
		doubts.append("The Species could not be read.")
	if _dice.has("soldiers"):
		sheet.replaces = _dice["soldiers"]
	var from := header.y
	for villain: Dictionary in Rulebook.npc_list("villains"):
		var found := _words.find(villain["name"], Rect2(0.0, header.y, wide, 70.0))
		if not found.is_empty():
			sheet.villain = villain["name"]
			from = (found["box"] as Rect2).end.y + 8.0
	var traits := stats - 60.0
	for one in _words.parts(Rect2(0.0, header.y, wide, stats - header.y)):
		if PictureWords.plain(one["text"]).begins_with("TYPICALTRAITS"):
			traits = (one["box"] as Rect2).position.y - 6.0
	var words := _words.text(Rect2(0.0, traits, wide, stats - 25.0 - traits))
	sheet.traits = words.substr(words.find(":") + 1).strip_edges() if words.contains(":") else ""
	var description := _words.text(Rect2(0.0, from, wide, traits - from))
	if description != "":
		_notes.append(description)


## The colored box behind a number, in the row with the dice.
func _box_of(stats: float, is_it: Callable) -> Rect2:
	var wide := _words.picture.get_width()
	var from := wide
	var to := 0
	for x in range(wide / 2, wide):
		if is_it.call(_words.at(x, stats - 19.0)):
			from = mini(from, x)
			to = maxi(to, x)
	return Rect2(from + 1, stats - 19.0, to - from - 1, 38.0) if to > from else Rect2()


## HP stand on red, MP on blue, and Initiative beside them. -1 for whatever could not be read.
func _read_right_side() -> Dictionary:
	var made := {"hp": -1, "mp": -1, "init": -1}
	var votes: Array = []
	var halves: Array = []
	for one: String in _closer[0]:
		var found := _find("([\\dIOl]{2,4})\\s*[^\\dIOl]{1,3}\\s*([\\dIOl]{2,4})$", one)
		if found != null and PictureWords.number(found.get_string(1)) / 2 == PictureWords.number(found.get_string(2)):
			votes.append(PictureWords.number(found.get_string(1)))
		var half := _find("[•-]\\s*(\\d{2,3})$", one) # Crisis is half of it.
		if half != null:
			halves.append(2 * int(half.get_string(1)))
	if not votes.is_empty() or not halves.is_empty():
		made["hp"] = PictureWords.vote(votes if not votes.is_empty() else halves)
	votes = []
	for one: String in _closer[1]:
		var found := _find("^\\D*([\\dO]{2,3})\\D*$", one)
		if found != null and PictureWords.number(found.get_string(1)) >= sheet.level + 30:
			votes.append(PictureWords.number(found.get_string(1)))
	if not votes.is_empty():
		made["mp"] = PictureWords.vote(votes)
	votes = []
	for one: String in _closer[2]:
		var found := _find("n[il1]t[.,]?\\s*([\\dIOl]{1,2})", one)
		if found != null:
			votes.append(PictureWords.number(found.get_string(1)))
	if not votes.is_empty():
		made["init"] = PictureWords.vote(votes)
	return made


## "DEF +2" is two more than the die. With armor it is a number by itself.
func _defense_shown(these: Array, die: int) -> int:
	var votes: Array = []
	for one: String in these:
		var found := _find("[+]\\s*([\\dIOl]{1,2})", one)
		if found != null:
			votes.append(die + PictureWords.number(found.get_string(1)))
		elif _find("F\\s*(\\d[\\dIOl]?)$", one) != null:
			votes.append(PictureWords.number(_find("F\\s*(\\d[\\dIOl]?)$", one).get_string(1)))
	return PictureWords.vote(votes) if not votes.is_empty() else -1


## The nine small boxes with a sign for each damage type, and a red label where there is something to say.
func _read_affinities(wide: float, middle: float) -> void:
	var from := wide * 0.2542
	var cell := (wide - from) / TYPES.size()
	var now := NpcRules.affinities(sheet)
	var others: Dictionary = {}
	for index in TYPES.size():
		var how := _label_at(Rect2(from + cell * (index + 0.5), middle - 19.0, cell * 0.5, 38.0))
		var type: String = TYPES[index]
		_shown_types[type] = how
		if not now.has(type) or how == now[type]:
			continue
		if how == "vulnerable":
			sheet.vulnerable.append(type)
		elif how != "":
			others[how] = others.get(how, []) + [type]
	var choose: Dictionary = NpcRules.species_of(sheet).get("choose", {})
	for how: String in others:
		var these: Array = others[how]
		while not choose.is_empty() and choose["how"] == how and sheet.species_picks.size() < int(choose["many"]) and not these.is_empty():
			sheet.species_picks.append(these.pop_front())
		_add_skills(these, "types", func(rule: Dictionary) -> int: return int(rule["types"]["many"]) if rule["types"].get("how", "") == how else 0)


## Takes the skill that gives these, as often as it needs.
func _add_skills(these: Array, field: String, many_of: Callable) -> void:
	for rule: Dictionary in Rulebook.npc_list("skills"):
		var many: int = many_of.call(rule)
		if many > 0 and rule["for"] == "":
			for from in range(0, these.size(), many):
				sheet.change(&"add_npc_skill", rule["name"])
				sheet.npc_skills[-1][field] = these.slice(from, from + many)
			return


func _label_at(within: Rect2) -> String:
	var squares := squares_at(within)
	var best := ""
	var most := 0.7
	for how: String in LABELS:
		var same := 0
		for index in squares.length():
			same += 1 if squares[index] == LABELS[how][index] else 0
		if squares != "" and float(same) / squares.length() > most:
			most = float(same) / squares.length()
			best = how
	return best


## What is written in red, as a few black and white squares.
func squares_at(within: Rect2) -> String:
	var ink: Dictionary[Vector2i, bool] = {}
	var box := Rect2i()
	for y in range(int(within.position.y), int(within.end.y)):
		for x in range(int(within.position.x), int(within.end.x)):
			var color := _words.at(x, y)
			if color.r > 0.3 and color.r > color.g * 1.9 and color.r > color.b * 1.7:
				ink[Vector2i(x, y)] = true
				box = Rect2i(x, y, 1, 1) if not box.has_area() else box.merge(Rect2i(x, y, 1, 1))
	if ink.size() < 60:
		return ""
	var made := ""
	for row in LABEL.y:
		for column in LABEL.x:
			var full := 0
			for step in 9:
				var spot := box.position + Vector2i((Vector2(column + (step % 3 + 0.5) / 3.0, row + (step / 3 + 0.5) / 3.0) / Vector2(LABEL) * Vector2(box.size)).floor())
				full += 1 if ink.has(spot) else 0
			made += "#" if full > 4 else "."
	return made


func _read_immunities(within: Rect2) -> void:
	var found: Array = []
	var now := NpcRules.immunities(sheet)
	for one in _words.readings(within):
		for word in one.split(" ", false):
			var status := _meant(word, Rulebook.npc_list("statuses"))
			if status != "" and not status in found and not status in now:
				found.append(status)
	_add_skills(found, "statuses", func(rule: Dictionary) -> int: return int(rule["statuses"]))


## Everything listed between two titles: the lines of each. Attacks and spells have a sign in front, so their words start farther in.
func _things(from: float, to: float, left: float = 0.0) -> Array[Array]:
	var found: Array[Array] = []
	var last := -1000.0
	var wide := _words.picture.get_width() - left
	for middle in _words.lines(Rect2(left, from, wide, to - from)):
		if middle - last > LINE_GAP:
			found.append([])
		found[-1].append(Rect2(left, middle - 17.0, wide, 34.0))
		last = middle
	return found


static func _clean(words: String) -> String:
	return words.replace(" • ", ": ").replace("•", "").replace("  ", " ").strip_edges()


func _read_attack(lines: Array) -> void:
	var whole: Rect2 = lines[0]
	for one: Rect2 in lines:
		whole = whole.merge(one)
	var names: Array[String] = []
	var checks: Array = []
	var damages: Array = []
	var types: Array = []
	var rests: Array[String] = []
	for one in _words.readings(whole):
		names.append(_name_in(one))
		var check := _check_in(one)
		if not check.is_empty():
			checks.append(check)
		var damage := _damage_in(one)
		if damage != null:
			damages.append(PictureWords.number(damage.get_string(1)))
			var rest := one.substr(damage.get_end()).lstrip(" ])I}")
			var type := _find("^\\W*(\\w+)(?:\\s+damage|$)", rest)
			if type != null:
				types.append(_meant(type.get_string(1), TYPES, 0.6))
				rest = rest.substr(type.get_end())
			rests.append(rest.lstrip(" -—–.").strip_edges())
	if checks.is_empty() or damages.is_empty():
		for one: String in _words.look_closer([lines[0]])[0]:
			if checks.is_empty() and not _check_in(one).is_empty():
				checks.append(_check_in(one))
			if damages.is_empty() and _damage_in(one) != null:
				damages.append(PictureWords.number(_damage_in(one).get_string(1)))
	var made := NpcRules.NEW_ATTACK.duplicate(true)
	var called := PictureWords.agreed(names)
	made["name"] = called.left(1).to_upper() + called.substr(1) if called != "" else "Attack"
	var weapon := _find("\\((.+)\\)", made["name"])
	if weapon != null:
		for one: Dictionary in Rulebook.book().get("weapons", []):
			if PictureWords.likeness(one["name"], weapon.get_string(1)) > 0.8:
				made["kind"] = one["kind"]
	made["ranged"] = _is_bow(whole.position.y + 17.0)
	if made["ranged"]:
		made["squares"] = NpcRules.RANGED_SQUARES
	if checks.is_empty():
		doubts.append("%s: its dice could not be read." % made["name"])
	else:
		var check: Array = PictureWords.vote(checks)
		made["first"] = check[0]
		made["second"] = check[1]
		made["bonus"] = check[2]
	made["deals"] = not damages.is_empty()
	if made["deals"]:
		made["damage"] = PictureWords.vote(damages)
		made["type"] = PictureWords.vote(types) if not types.is_empty() else ""
	else:
		doubts.append("%s: its damage could not be read." % made["name"])
	made["text"] = PictureWords.agreed(rests)
	sheet.change(&"add_attack", made)


## What stands before the first diamond, or before the dice.
static func _name_in(words: String) -> String:
	var end := words.find("•")
	var check := _find("[\\[(]?\\s*[DIMW][A-Z1l]{2}\\s*\\+", words)
	if check != null and (end < 0 or check.get_start() < end):
		end = check.get_start()
	return words.left(end).strip_edges().rstrip("+\"'*,.") if end >= 0 else ""


## The sign for attacks from afar is a bow. It fills the upper left corner, and a sword does not.
func _is_bow(middle: float) -> bool:
	var paper := _words.at(8.0, middle)
	var box := Rect2i()
	var ink: Array[Vector2i] = []
	for y in range(int(middle) - 24, int(middle) + 25):
		for x in range(14, 72):
			if PictureWords._differ(_words.at(x, y), paper) > 0.4:
				ink.append(Vector2i(x, y))
				box = Rect2i(x, y, 1, 1) if not box.has_area() else box.merge(Rect2i(x, y, 1, 1))
	var corner := ink.filter(func(spot: Vector2i) -> bool: return spot.x - box.position.x < box.size.x * 0.4 and spot.y - box.position.y < box.size.y * 0.4)
	return not ink.is_empty() and float(corner.size()) / ink.size() > 0.08


## Name, dice, MP, target and how long it lasts stand between diamonds, and what it does begins on a new line.
func _read_spell(lines: Array) -> void:
	var heads: Array[String] = []
	var checks: Array = []
	var ends: Array = []
	for count in range(1, lines.size() + 1):
		var above: Rect2 = lines[0]
		for index in count:
			above = above.merge(lines[index])
		for one in _words.readings(above):
			var check := _check_in(one)
			if count == 1 and not check.is_empty():
				checks.append(check)
			var parts := one.split("•")
			if parts.size() == (5 if not check.is_empty() else 4) and (PictureWords.plain(parts[-1]) != "" or lines.size() == 1):
				ends.append(count)
		if ends.size() > 1:
			heads = _words.readings(above)
			break
	var made := NpcRules.NEW_SPELL.duplicate(true)
	if heads.is_empty(): # Not every diamond was seen. The first line is the best guess.
		heads = _words.readings(lines[0])
		ends = [1]
	var names: Array[String] = []
	var targets: Array[String] = []
	var lasts: Array[String] = []
	var costs: Array = []
	for one in heads:
		names.append(_name_in(one))
		var cost := _find("([\\dIOl]{1,3})\\s*([x×X]\\s*T)?\\s*MP", one)
		if cost != null:
			costs.append([maxi(PictureWords.number(cost.get_string(1)), 0), cost.get_string(2) != ""])
			var rest := one.substr(cost.get_end()).lstrip(" •+").split("•")
			targets.append(rest[0].strip_edges())
			if rest.size() > 1:
				lasts.append(rest[1].strip_edges())
	var called := PictureWords.agreed(names)
	made["name"] = called.left(1).to_upper() + called.substr(1) if called != "" else "Spell"
	made["offensive"] = not checks.is_empty()
	if not checks.is_empty():
		made["first"] = PictureWords.vote(checks)[0]
	if costs.is_empty():
		doubts.append("%s: its MP could not be read." % made["name"])
	else:
		made["mp"] = PictureWords.vote(costs)[0]
		made["each"] = PictureWords.vote(costs)[1]
	if not targets.is_empty():
		made["target"] = PictureWords.agreed(targets).capitalize() if PictureWords.agreed(targets).length() < 5 else PictureWords.agreed(targets)
	if not lasts.is_empty():
		made["lasts"] = PictureWords.agreed(lasts).left(1).to_upper() + PictureWords.agreed(lasts).substr(1)
	var effect: Array[String] = []
	for index in range(ends.max(), lines.size()):
		effect.append(_words.text(lines[index]))
	made["text"] = " ".join(effect)
	var damage := _damage_in(made["text"])
	if damage != null:
		made["deals"] = true
		made["damage"] = PictureWords.number(damage.get_string(1))
		var type := _find("^[\\s\\])I}]*(\\w+)\\s+damage", (made["text"] as String).substr(damage.get_end()))
		made["type"] = _meant(type.get_string(1), TYPES, 0.6) if type != null else ""
		if made["type"] == "":
			doubts.append("%s: choose its damage type." % made["name"])
		else: # The sheet says this itself.
			var from := (made["text"] as String).rfind(". ", damage.get_start()) + 1
			var to := (made["text"] as String).find(".", damage.get_end())
			made["text"] = ((made["text"] as String).left(from) + ((made["text"] as String).substr(to + 1) if to >= 0 else "")).strip_edges()
	sheet.change(&"add_spell", made)


## Other actions and special rules become skills of the DM's own.
func _read_rule(lines: Array) -> void:
	var words: Array[String] = []
	for one: Rect2 in lines:
		words.append(_words.text(one))
	var whole := " ".join(words)
	var cut := whole.find("•")
	sheet.change(&"add_npc_skill", "")
	sheet.npc_skills[-1]["title"] = whole.left(cut).strip_edges() if cut > 0 else ""
	sheet.npc_skills[-1]["text"] = whole.substr(cut + 1).strip_edges()


# --- The sheet of a player ---

func _read_player() -> void:
	var tall := float(_words.picture.get_height())
	var wide := float(_words.picture.get_width())
	_read_top()
	var shown := _read_numbers()
	_read_traits(tall)
	_read_classes()
	_read_abilities()
	_set_dice(_dice_from(shown))
	_read_gear(wide, tall)
	_read_notes(tall)
	_make_agree(&"hp_bonus", shown["hp"].y, sheet.most_hp())
	_make_agree(&"mp_bonus", shown["mp"].y, sheet.most_mp())
	_make_agree(&"ip_bonus", shown["ip"].y, sheet.most_ip())
	for field: StringName in [&"hp", &"mp", &"ip"]:
		if shown[String(field)].x >= 0:
			sheet.change(field, shown[String(field)].x)
	_make_agree(&"defense_bonus", shown["defense"], sheet.defense())
	_make_agree(&"magic_defense_bonus", shown["magic_defense"], sheet.magic_defense())
	if shown["initiative"] > -99 and absi(shown["initiative"]) != absi(sheet.initiative()):
		sheet.initiative_bonus += shown["initiative"] - sheet.initiative()
	for pair: Array in [[&"hp_bonus", "HP"], [&"mp_bonus", "MP"], [&"ip_bonus", "IP"], [&"defense_bonus", "Defense"], [&"magic_defense_bonus", "Magic Defense"], [&"initiative_bonus", "Initiative"]]:
		if int(sheet.get(pair[0])) != 0:
			doubts.append("%s: classes and gear do not explain the number in the picture, so the sheet has a bonus of %+d." % [pair[1], sheet.get(pair[0])])


func _read_top() -> void:
	var names := _words.parts(Rect2(60.0, 30.0, 1600.0, 110.0)).filter(func(one: Dictionary) -> bool: return (one["box"] as Rect2).position.x < 200.0)
	if names.is_empty():
		doubts.append("The name could not be read.")
		return
	var box: Rect2 = names[0]["box"]
	_settle_title(PictureWords.agreed(Array(names.map(func(one: Dictionary) -> String: return one["text"]), TYPE_STRING, &"", null)))
	var edge := box.end.x
	while edge < _words.picture.get_width() - 1 and _words.at(edge, box.position.y - 6.0).g - _words.at(edge, box.position.y - 6.0).r > 0.05:
		edge += 1.0
	var levels: Array = []
	var about: Array[String] = []
	for one in _words.readings(Rect2(edge, box.position.y - 10.0, 345.0, box.size.y + 20.0)):
		var found := _level_in(one)
		if found != null and PictureWords.number(found.get_string(1)) in range(1, 61):
			levels.append(PictureWords.number(found.get_string(1)))
		about.append(one.split("•")[0].strip_edges().to_lower())
	if levels.is_empty():
		doubts.append("The level could not be read. It is %d for now." % sheet.level)
	else:
		sheet.level = PictureWords.vote(levels)
	var pronouns := _find("^[a-z]+/[a-z]+$", PictureWords.agreed(about))
	_notes.append(title + (" (%s)" % pronouns.get_string() if pronouns != null else ""))


func _read_numbers() -> Dictionary:
	var made := {"hp": Vector2i(-1, -1), "mp": Vector2i(-1, -1), "ip": Vector2i(-1, -1), "defense": -1, "magic_defense": -1, "initiative": -99}
	var top := Rect2(0.0, 100.0, _words.picture.get_width(), 1100.0)
	# Three bars, one below the other. Two of them say where the third is.
	var bars: Dictionary[int, Rect2] = {}
	var fields: Array[String] = ["hp", "mp", "ip"]
	for index in 3:
		for one in _words.parts(top):
			if _find("^%s\\s*[\\dIOl]" % ["HP", "MP", "[Il1]P"][index], one["text"]) != null:
				bars[index] = one["box"]
	if not bars.is_empty():
		var known: int = bars.keys()[0]
		var step := bars[known].size.y * 1.7
		if bars.size() > 1:
			step = (bars[bars.keys()[-1]].get_center().y - bars[known].get_center().y) / (bars.keys()[-1] - known)
		var spots: Array[Rect2] = []
		for index in 3:
			var middle := bars[known].get_center() + Vector2(0.0, step * (index - known))
			spots.append(Rect2(middle - Vector2(step * 1.8, step * 0.42), Vector2(step * 3.4, step * 0.84)))
		var read_again := _words.look_closer(spots, true)
		for index in 3:
			var votes: Array = []
			for one: String in read_again[index] + _words.readings(spots[index]):
				var pair := _now_and_most(one, 6 if index == 2 else sheet.level + 30)
				if pair.y > 0:
					votes.append(pair)
			if not votes.is_empty():
				made[fields[index]] = PictureWords.vote(votes)
	for field in fields:
		if made[field].y < 0:
			doubts.append("The %s could not be read. The sheet works out the most, and they are full for now." % field.to_upper())
	# Four dice, one below the other. From two of their names follows where all of them are.
	var rows: Dictionary[int, float] = {}
	var left := 9999.0
	for index in 4:
		var short: String = CharacterSheet.SHORT[CharacterSheet.ATTRIBUTES[index]]
		for one in _words.parts(top):
			if PictureWords.plain(one["text"]).left(3) == PictureWords.plain(short) and (one["text"] as String).length() < 9 and (one["box"] as Rect2).size.x < 220.0:
				rows[index] = (one["box"] as Rect2).get_center().y
				left = minf(left, (one["box"] as Rect2).position.x)
	if rows.size() > 1:
		var first: int = rows.keys()[0]
		var last: int = rows.keys()[-1]
		var step := (rows[last] - rows[first]) / (last - first)
		for index in 4:
			_dice[CharacterSheet.ATTRIBUTES[index]] = _die_at(Rect2(left + step * 0.85, rows[first] + step * (index - first - 0.42), step * 1.6, step * 0.84))
	# Three numbers, each below its name and beside a sign.
	var labels: Array[String] = []
	var places: Array[Rect2] = []
	for pair: Array in [["defense", "DEF"], ["magic_defense", "M.DEF"], ["initiative", "INIT"]]:
		for one in _words.parts(top):
			var box: Rect2 = one["box"]
			if PictureWords.plain(one["text"]) == PictureWords.plain(pair[1]) and not pair[0] in labels:
				labels.append(pair[0])
				places.append(Rect2(box.get_center().x - box.size.y * 1.15, box.end.y - box.size.y * 0.3, box.size.y * 5.4, box.size.y * 3.9))
	var closer := _words.look_closer(places) if not places.is_empty() else []
	for index in labels.size():
		var minus := 0
		var votes: Array = []
		for one: String in closer[index] + _words.readings(places[index]):
			var found := _find("([-—–]?)\\s*([\\dIOl]{1,2})$", one)
			var many := PictureWords.number(found.get_string(2)) if found != null else -1
			if many >= (0 if labels[index] == "initiative" else 6): # No die is smaller. A digit was lost.
				votes.append(many)
				minus += 1 if found.get_string(1) != "" else 0
		if not votes.is_empty(): # A minus is easily lost, but never made up.
			made[labels[index]] = PictureWords.vote(votes) * (-1 if minus > 1 else 1)
	return made


## "HP 30/42" as 30 and 42. The stroke is often read as a 1: then there must be only one way to take it apart.
static func _now_and_most(words: String, least: int) -> Vector2i:
	var found := _find("([\\dO]+)\\s*/\\s*([\\dO]+)$", words)
	if found != null:
		var pair := Vector2i(PictureWords.number(found.get_string(1)), PictureWords.number(found.get_string(2)))
		return pair if pair.y >= least else Vector2i(-1, -1)
	found = _find("P\\s*(\\d{3,7})$", words)
	var ways: Array[Vector2i] = []
	if found != null:
		var digits := found.get_string(1)
		for index in range(1, digits.length() - 1):
			var pair := Vector2i(digits.left(index).to_int(), digits.substr(index + 1).to_int())
			if digits[index] == "1" and digits[index + 1] != "0" and pair.x <= pair.y and pair.y >= least:
				ways.append(pair)
	return ways[0] if ways.size() == 1 else Vector2i(-1, -1)


## Might and Willpower follow from HP and MP, once the classes are known.
func _dice_from(shown: Dictionary) -> Dictionary:
	var made := {}
	for pair: Array in [["might", "hp"], ["willpower", "mp"]]:
		if shown[pair[1]].y > 0:
			made[pair[0]] = roundi((shown[pair[1]].y - sheet.level - sheet._from_classes(pair[1])) / 5.0)
	if shown["magic_defense"] > 0 and not made.has("insight"):
		made["insight"] = shown["magic_defense"] - shown["magic_defense"] % 2
	return made


func _read_traits(tall: float) -> void:
	var found: Array[String] = []
	for label: String in ["Identity", "Theme", "Origin"]:
		var votes: Array[String] = []
		for one in _words.parts(Rect2(0.0, 100.0, _words.picture.get_width(), tall)):
			var said := _find("^%s\\s*[:.]\\s*(.+)$" % label.to_upper(), one["text"])
			if said != null:
				votes.append(said.get_string(1))
		if not votes.is_empty():
			found.append("%s: %s" % [label, _as_name(PictureWords.agreed(votes))])
	if not found.is_empty():
		_notes.append("\n".join(found))
	var money: Array = []
	for one in _words.parts():
		var said := _find("^ZENIT\\s*:\\s*([\\dIOl]+)$", one["text"])
		if said != null:
			money.append(PictureWords.number(said.get_string(1)))
	if not money.is_empty():
		sheet.zenit = PictureWords.vote(money)


## Each class stands on a stripe with its level, and each skill on one with a star for every level.
func _read_classes() -> void:
	var levels: Dictionary[String, Array] = {}
	var places: Dictionary[String, Rect2] = {}
	var stripes: Array[Rect2] = []
	for one in _words.parts():
		var box: Rect2 = one["box"]
		var middle := box.get_center()
		if box.size.y < 28.0:
			continue
		if PictureWords.likeness(one["text"], "Free benefits") > 0.8: # Always right below the stripe.
			var ends := _words.band(middle.x, box.position.y - 4.0)
			middle = Vector2((ends.x + ends.y) / 2.0, middle.y - box.size.y * 2.4)
		elif _find("^\\W", one["text"]) != null or _meant((one["text"] as String).split(" -")[0], Rulebook.classes().keys()) == "":
			continue
		if not stripes.any(func(other: Rect2) -> bool: return absf(other.get_center().y - middle.y) < 40.0 and absf(other.get_center().x - middle.x) < 400.0):
			stripes.append(Rect2(middle.x - 330.0, middle.y - 28.0, 660.0, 56.0))
	var closer := _words.look_closer(stripes) if not stripes.is_empty() else []
	for index in stripes.size():
		for one: String in closer[index] + _words.readings(stripes[index]):
			var found := _find("^(.+?)\\s*[-—–]\\s*(?:[LI1][VWY]?[LI1]?)?\\s*([\\dIO]{1,2})$", one)
			var named := _meant(found.get_string(1), Rulebook.classes().keys()) if found != null else ""
			if named != "":
				levels.get_or_add(named, []).append(PictureWords.number(found.get_string(2)))
				places[named] = stripes[index]
	var sum := 0
	for named in levels:
		sum += PictureWords.vote(levels[named])
	if sum != sheet.level and not levels.is_empty():
		doubts.append("The levels of the classes found add up to %d, but the character is level %d." % [sum, sheet.level])
	if levels.is_empty():
		doubts.append("None of the classes could be read." if Rulebook.is_there() else "Without the rulebook, classes and skills must be added by hand.")
	for named in levels:
		var level: int = PictureWords.vote(levels[named])
		var skills := {}
		for skill: Dictionary in Rulebook.skills_of(named):
			for one in _words.parts():
				var box: Rect2 = one["box"]
				if box.size.y > 24.0 and PictureWords.likeness(one["text"], skill["name"]) > 0.8:
					var stars := _stars_beside(box)
					if stars > 0:
						skills[skill["name"]] = mini(stars, int(skill["most"]))
						break
		var choice := "hp"
		var place := places[named]
		for one in _words.parts(Rect2(place.get_center().x - 900.0, place.end.y, 1800.0, 420.0)):
			if _find("aximum Mind", one["text"]) != null and PictureWords.likeness("Permanently increase your maximum Mind Points by 5", one["text"]) > 0.7:
				choice = "mp"
		sheet.classes[named] = {"skills": skills, "choice": choice}
		if sheet.class_level(named) != level:
			doubts.append("%s is level %d in the picture, but its skills found add up to %d." % [named, level, sheet.class_level(named)])


## How many of the stars at the end of a stripe are yellow.
func _stars_beside(box: Rect2) -> int:
	var end := _words.band(box.position.x - 8.0, box.get_center().y).y
	if end - box.position.x < 200.0: # A star or a letter was in the way: look below the words.
		end = _words.band(box.position.x + 4.0, box.end.y + 5.0).y
	var most := 0
	for y in range(int(box.get_center().y) - 24, int(box.get_center().y) + 25, 2):
		var count := 0
		var run := 0
		for x in range(int(box.end.x), int(end) + 1):
			var color := _words.at(x, y)
			if color.r > 0.75 and color.g > 0.62 and color.b < 0.4:
				run += 1
				count += 1 if run == 4 else 0
			else:
				run = 0
		most = maxi(most, count)
	return most


func _read_abilities() -> void:
	var lists := sheet.learns()
	for list: String in lists:
		var known: Array = []
		for ability: Dictionary in Rulebook.abilities(list):
			var words: int = (ability["name"] as String).split(" ").size()
			if _words.parts().any(func(one: Dictionary) -> bool: return (one["text"] as String).split(" ").size() <= words + 1 and PictureWords.likeness(one["text"], ability["name"]) > 0.84):
				known.append(ability["name"])
		if not known.is_empty():
			sheet.learned[list] = known
		if lists[list] > known.size():
			doubts.append("%s: %d of %d found. Choose the rest on the page Abilities." % [list, known.size(), lists[list]])


# --- What a player carries ---

func _read_gear(wide: float, tall: float) -> void:
	var tables: Array[Dictionary] = []
	for kind: Array in [["WEAPON", "weapon"], ["ARMOR", "armor"], ["SHIELD", "shield"], ["ACCESSORY", "accessory"]]:
		for one in _words.parts():
			var box: Rect2 = one["box"]
			if box.size.y < 26.0 or (one["text"] as String) != (one["text"] as String).to_upper() or PictureWords.likeness((one["text"] as String).split(" ")[0], kind[0]) < 0.8:
				continue
			var ends := _words.band(box.get_center().x, box.position.y - 6.0)
			var has_cost := _words.parts(Rect2(ends.x, box.position.y - 12.0, ends.y - ends.x, box.size.y + 24.0)).any(func(other: Dictionary) -> bool: return (other["text"] as String).contains("COST"))
			if has_cost and not tables.any(func(other: Dictionary) -> bool: return absf(other["y"] - box.get_center().y) < 30.0 and absf(other["ends"].x - ends.x) < 60.0):
				tables.append({"what": kind[1], "y": box.get_center().y, "ends": ends})
	tables.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["y"] > b["y"])
	for table in tables:
		var ends: Vector2 = table["ends"]
		var rows: Array[Rect2] = []
		var last: float = table["y"]
		for middle in _words.lines(Rect2(ends.x, table["y"] + 40.0, ends.y - ends.x, minf(700.0, tall))):
			var row := Rect2(ends.x, middle - 17.0, ends.y - ends.x, 34.0)
			if middle - last > (130.0 if rows.is_empty() else 100.0) or _meant(_words.text(row), ["Armor", "Shield", "Accessory", "Weapons", "Modifiers", "Shields", "Accessories"]) != "":
				break
			rows.append(row)
			last = middle
		if rows.is_empty():
			doubts.append("Something of the kind %s could not be read." % (table["what"] as String).capitalize())
		else:
			_read_item(table["what"], rows)


func _read_item(what: String, rows: Array[Rect2]) -> void:
	var names: Array[String] = []
	var costs: Array = []
	var checks: Array = []
	var damages: Array = []
	var types: Array = []
	var guards: Array = []
	for one in _words.readings(rows[0]):
		var found := _find("^(.*?)\\W*\\s([\\dIOl]+)\\s*[zZ](?:\\s|$)", one)
		if found == null:
			continue
		names.append(found.get_string(1).strip_edges())
		costs.append(PictureWords.number(found.get_string(2)))
		var rest := one.substr(found.get_end())
		if not _check_in(rest).is_empty():
			checks.append(_check_in(rest))
		var damage := _damage_in(rest)
		if damage != null:
			damages.append(PictureWords.number(damage.get_string(1)))
			var type := _find("(\\w+)\\s*$", rest)
			types.append(_meant(type.get_string(1), TYPES, 0.6) if type != null else "")
		var guard := _find("(DEX\\s*die\\s*\\+\\s*)?(\\d+)\\s+(?:INS\\s*die\\s*\\+\\s*)?(\\d+)\\s+([-—–]?)\\s*(\\d+)$", rest)
		if guard != null:
			guards.append([guard.get_string(1) != "", int(guard.get_string(2)), int(guard.get_string(3)), int(guard.get_string(5)) * (-1 if guard.get_string(4) != "" else 1)])
	if names.is_empty():
		doubts.append("Something of the kind %s could not be read." % what.capitalize())
		return
	var called := PictureWords.agreed(names)
	var known: Dictionary = {}
	for list: String in ["weapons", "armor", "shields"]:
		for one: Dictionary in Rulebook.book().get(list, []):
			if one["type"] == what and PictureWords.likeness(called, one["name"]) > 0.85:
				known = one
	var item := Rulebook.item(known)
	if known.is_empty():
		item = {"type": what, "name": called, "worn": false, "cost": 0, "martial": _is_martial(rows[0]), "fixed": 0, "defense": 0, "magic_defense": 0, "initiative": 0}
	item["cost"] = PictureWords.vote(costs)
	var quality_from := 1
	if what == "weapon":
		quality_from = 2
		if known.is_empty():
			var about := _words.text(rows[1]) if rows.size() > 1 else ""
			item["kind"] = _meant(about.split(" ")[0], (Rulebook.book().get("kinds", {}) as Dictionary).keys(), 0.7) if about != "" else ""
			item["hands"] = 2 if _find("(?i)two", about) != null else 1
			item["ranged"] = _find("(?i)ranged|distance", about) != null
			item["accuracy_first"] = "dexterity"
			item["accuracy_second"] = "might"
			item["accuracy_bonus"] = 0
			item["damage_bonus"] = 0
		if not checks.is_empty():
			var check: Array = PictureWords.vote(checks)
			item["accuracy_first"] = check[0]
			item["accuracy_second"] = check[1]
			item["accuracy_bonus"] = check[2]
		elif known.is_empty():
			doubts.append("%s: its dice could not be read." % called)
		if not damages.is_empty():
			item["damage_bonus"] = PictureWords.vote(damages)
		elif known.is_empty():
			doubts.append("%s: its damage could not be read." % called)
		if not types.is_empty() and PictureWords.vote(types) != "":
			item["damage_type"] = PictureWords.vote(types)
	elif what != "accessory" and known.is_empty():
		if guards.is_empty():
			doubts.append("%s: its Defense could not be read." % called)
		else:
			var guard: Array = PictureWords.vote(guards)
			item["fixed" if what == "armor" and not guard[0] else "defense"] = guard[1]
			item["magic_defense"] = guard[2]
			item["initiative"] = guard[3]
	var quality: Array[String] = []
	for index in range(quality_from, rows.size()):
		quality.append(_words.text(rows[index]))
	var words := " ".join(quality).strip_edges()
	if words != "" and PictureWords.likeness(words, "No Qualities") < 0.7:
		item["quality_text"] = words
		_notes.append("%s: %s" % [item["name"], words])
	sheet.change(&"add_item", item)
	sheet.change(&"wear", [sheet.gear.size() - 1, true])


## A red diamond behind the name.
func _is_martial(row: Rect2) -> bool:
	var red := 0
	for x in range(int(row.position.x), int(row.position.x + row.size.x * 0.4)):
		var color := _words.at(x, row.get_center().y)
		red += 1 if color.r > 0.55 and color.g < 0.35 and color.b < 0.35 else 0
	return red > 5


func _read_notes(tall: float) -> void:
	var from := _words.find("NOTES")
	if from.is_empty() or (from["box"] as Rect2).size.y < 26.0:
		return
	var box: Rect2 = from["box"]
	var ends := _words.band(box.get_center().x, box.position.y - 6.0)
	var last := box.get_center().y
	for middle in _words.lines(Rect2(ends.x, box.end.y + 20.0, ends.y - ends.x, tall)):
		var words := _words.text(Rect2(ends.x, middle - 17.0, ends.y - ends.x, 34.0))
		if middle - last > 260.0 or _find("[-—–]\\s*L[VWY][LI1]\\s*\\d+$", words) != null or PictureWords.plain(words).begins_with("MADEWITH"):
			break
		if middle - last > 72.0 or words.begins_with("•"):
			_notes.append(words)
		else:
			_notes[-1] += " " + words
		last = middle
