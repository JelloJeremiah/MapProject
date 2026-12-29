class_name PictureWords
extends RefCounted
## The words in a picture and where they stand. Windows reads them, offline (read_picture.ps1), several times over,
## because small words are easily missed or misread once. Whoever asks gets every reading of a place and takes the best.

const SCRIPT_PLACE: String = "res://scripts/rules/read_picture.ps1"
## The sizes a small and a large picture are read at. Below 0, thick brackets are erased first.
const SIZES: String = "0.75,1,1.5,2,-1,-1.5,-2"
const SIZES_LARGE: String = "0.75,1,1.5,-1.5,-2"
const LARGE: int = 4000000
## Words this far apart, in heights of a letter, belong to different things.
const APART: float = 1.7
## The sheet for a closer look: its width, and each place's line, how tall it is there and the gap between copies.
const CLOSER_WIDE: int = 1500
const CLOSER_ROW: int = 130
const CLOSER_TALL: float = 80.0
const CLOSER_GAP: int = 40
const SHAPE := Vector2i(6, 9)

var picture: Image
var _words: Array[Dictionary] = [] # {pass, box, text}
var _passes: Array[String] = []
var _parts: Array[Dictionary] = []


## Reads a picture. Takes a few seconds, so call it on another thread. Nothing if it cannot be done; `why` then says so.
static func read(place: String, why: Array[String]) -> PictureWords:
	if OS.get_name() != "Windows":
		why.append("Pictures can only be read on Windows.")
		return null
	var made := PictureWords.new()
	made.picture = Image.load_from_file(place)
	if made.picture == null or made.picture.is_empty():
		why.append("This picture cannot be opened.")
		return null
	made.picture.convert(Image.FORMAT_RGB8)
	var is_large := made.picture.get_width() * made.picture.get_height() > LARGE
	var code := made._run(place, SIZES_LARGE if is_large else SIZES, made._add)
	if made._words.is_empty():
		why.append("Windows could not read this picture. It needs English under Settings, Time & language, Language." if code != 0 else "There are no words in this picture.")
		return null
	return made


## Lets Windows read a picture and hands on every word. 0 if it could.
func _run(place: String, sizes: String, add: Callable) -> int:
	var result := OS.get_user_data_dir().path_join("picture_words_%d.txt" % Time.get_ticks_usec())
	var code := OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", ProjectSettings.globalize_path(SCRIPT_PLACE).replace("/", "\\"),
			"-Picture", ProjectSettings.globalize_path(place).replace("/", "\\"), "-Result", result.replace("/", "\\"), "-Sizes", sizes])
	if code == 0 and FileAccess.file_exists(result):
		for line in FileAccess.get_file_as_string(result).split("\n", false):
			var cells := line.strip_edges(false, true).split("\t")
			if cells.size() == 7:
				add.call(cells[0], int(cells[1]), Rect2(cells[2].to_float(), cells[3].to_float(), cells[4].to_float(), cells[5].to_float()), cells[6])
	DirAccess.remove_absolute(result)
	return code


## Short words standing alone are often overlooked in a large picture. This cuts out places, makes them black on white,
## repeats each across a line of its own and reads those. `on_bars` is for words on colors that change from left to right. Gives every reading of each place, one per copy.
func look_closer(places: Array[Rect2], on_bars: bool = false) -> Array[Array]:
	var found: Array[Array] = []
	var sheet := Image.create_empty(CLOSER_WIDE, CLOSER_ROW * places.size() + CLOSER_ROW, false, Image.FORMAT_RGB8)
	sheet.fill(Color.WHITE)
	var steps: Array[float] = []
	for index in places.size():
		found.append([])
		var spot := Rect2i(places[index]).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
		if spot.size.x < 4 or spot.size.y < 4:
			steps.append(CLOSER_WIDE)
			continue
		var cut := _black_on_white(picture.get_region(spot), on_bars)
		var by := minf(CLOSER_TALL / cut.get_height(), (CLOSER_WIDE - 80.0) / cut.get_width())
		cut.resize(maxi(int(cut.get_width() * by), 1), maxi(int(cut.get_height() * by), 1), Image.INTERPOLATE_CUBIC)
		steps.append(cut.get_width() + CLOSER_GAP)
		var x := 40
		while x + cut.get_width() <= CLOSER_WIDE - 40:
			sheet.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), Vector2i(x, index * CLOSER_ROW + CLOSER_ROW / 2))
			x += int(steps[index])
	var place := OS.get_user_data_dir().path_join("picture_closer_%d.png" % Time.get_ticks_usec())
	sheet.save_png(place)
	var words: Dictionary[Vector3i, String] = {} # Reading, place and copy.
	var sizes: Array[String] = []
	_run(place, "1,0.6,0.4", func(size: String, _line: int, box: Rect2, text_there: String) -> void:
		if not size in sizes:
			sizes.append(size)
		var row := int((box.get_center().y - CLOSER_ROW / 2.0) / CLOSER_ROW)
		if row >= 0 and row < places.size():
			var key := Vector3i(sizes.find(size), row, int((box.get_center().x - 40.0) / steps[row]))
			words[key] = (words[key] + " " if words.has(key) else "") + text_there)
	DirAccess.remove_absolute(place)
	for key in words:
		found[key.y].append(words[key])
	return found


## The last letter in a place as a small drawing: SHAPE squares, 0 for paper to 9 for ink, whatever its size and colors.
## Tells things apart that always look the same, such as "d6" and "d8". Empty if nothing is there.
func last_shape(place: Rect2) -> String:
	var cut := _black_on_white(picture.get_region(Rect2i(place).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))))
	var right := -1
	for x in cut.get_width(): # Whatever comes after a wide gap is something else.
		if _has_ink(cut, Rect2i(x, 0, 1, cut.get_height())):
			if right >= 0 and x - right > 18:
				break
			right = x
	var left := right
	while left > 0 and _has_ink(cut, Rect2i(left - 1, 0, 1, cut.get_height())):
		left -= 1
	if right < 0:
		return ""
	var top := 0
	while not _has_ink(cut, Rect2i(left, top, right - left + 1, 1)):
		top += 1
	var bottom := cut.get_height() - 1
	while not _has_ink(cut, Rect2i(left, bottom, right - left + 1, 1)):
		bottom -= 1
	if bottom - top < 10 or right - left < 3:
		return ""
	var letter := cut.get_region(Rect2i(left, top, right - left + 1, bottom - top + 1))
	letter.resize(SHAPE.x * 8, SHAPE.y * 8, Image.INTERPOLATE_BILINEAR)
	letter.resize(SHAPE.x, SHAPE.y, Image.INTERPOLATE_BILINEAR)
	var made := ""
	for index in SHAPE.x * SHAPE.y:
		made += str(clampi(roundi((1.0 - letter.get_pixel(index % SHAPE.x, index / SHAPE.x).r) * 9.0), 0, 9))
	return made


static func _has_ink(cut: Image, within: Rect2i) -> bool:
	for y in range(within.position.y, within.end.y):
		for x in range(within.position.x, within.end.x):
			if cut.get_pixel(x, y).r < 0.65:
				return true
	return false


## 1 for the same drawing, 0 for its opposite.
static func same_shape(one: String, other: String) -> float:
	var apart := 0.0
	for index in mini(one.length(), other.length()):
		apart += absf(one.unicode_at(index) - other.unicode_at(index))
	return 1.0 - apart / (9.0 * maxi(one.length(), 1)) if one.length() == other.length() else 0.0


## Whatever is unlike the most common color becomes black.
static func _black_on_white(cut: Image, by_column: bool = false) -> Image:
	if by_column: # The color above each spot is its paper.
		var strongest := 0.15
		for x in cut.get_width():
			for y in cut.get_height():
				strongest = maxf(strongest, _differ(cut.get_pixel(x, y), cut.get_pixel(x, 0)))
		for x in cut.get_width():
			var above := cut.get_pixel(x, 0)
			for y in cut.get_height():
				var ink := clampf(_differ(cut.get_pixel(x, y), above) / strongest * 1.2, 0.0, 1.0)
				cut.set_pixel(x, y, Color(1.0 - ink, 1.0 - ink, 1.0 - ink))
		return cut
	var count := {}
	for y in cut.get_height():
		for x in cut.get_width():
			var color := cut.get_pixel(x, y).to_rgba32()
			count[color] = count.get(color, 0) + 1
	var paper: int = count.keys()[0]
	for color: int in count:
		if count[color] > count[paper]:
			paper = color
	var most := 0.2
	for y in cut.get_height():
		for x in cut.get_width():
			most = maxf(most, _differ(cut.get_pixel(x, y), Color.hex(paper)))
	for y in cut.get_height():
		for x in cut.get_width():
			var light := 1.0 - _differ(cut.get_pixel(x, y), Color.hex(paper)) / most
			cut.set_pixel(x, y, Color(light, light, light))
	return cut


func _add(size: String, line: int, box: Rect2, text: String) -> void:
	if not size in _passes:
		_passes.append(size)
	_words.append({"pass": size, "box": box, "text": text})
	var last: Dictionary = _parts.back() if not _parts.is_empty() else {}
	if not last.is_empty() and last["line"] == line and last["pass"] == size and box.position.x - (last["box"] as Rect2).end.x < box.size.y * APART:
		last["text"] += " " + text
		last["box"] = (last["box"] as Rect2).merge(box)
	else:
		_parts.append({"pass": size, "line": line, "box": box, "text": text})


## Words that stand together, from every reading: {pass, box, text}.
func parts(within: Rect2 = Rect2()) -> Array[Dictionary]:
	if not within.has_area():
		return _parts
	return _parts.filter(func(one: Dictionary) -> bool: return within.has_point((one["box"] as Rect2).get_center()))


## The part that is most like some words, or nothing. `least` is how like it must be.
func find(words: String, within: Rect2 = Rect2(), least: float = 0.8) -> Dictionary:
	var best := {}
	for one in parts(within):
		var alike := likeness(one["text"], words)
		if alike >= least:
			least = alike + 0.0001
			best = one
	return best


## The middle of every line of text in a place, from top to bottom.
func lines(within: Rect2) -> Array[float]:
	var middles: Array[float] = []
	for one in _words:
		var middle := (one["box"] as Rect2).get_center()
		if within.has_point(middle) and plain(one["text"]) != "":
			middles.append(middle.y)
	middles.sort()
	var groups: Array[Array] = []
	for middle in middles:
		if groups.is_empty() or middle - groups[-1][0] > 18.0:
			groups.append([])
		groups[-1].append(middle)
	var found: Array[float] = []
	for group in groups:
		if group.size() > 1:
			found.append(group[group.size() / 2])
	return found


## What each reading makes of a place. Those that saw nothing there are left out.
func readings(within: Rect2) -> Array[String]:
	var found: Array[String] = []
	for size in _passes:
		var here := _words.filter(func(one: Dictionary) -> bool: return one["pass"] == size and within.has_point((one["box"] as Rect2).get_center()))
		here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["box"].get_center().y < b["box"].get_center().y)
		var rows: Array[Array] = []
		for one: Dictionary in here:
			if rows.is_empty() or one["box"].get_center().y - rows[-1][-1]["box"].get_center().y > 16.0:
				rows.append([])
			rows[-1].append(one)
		var words: Array[String] = []
		for row in rows:
			row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["box"].position.x < b["box"].position.x)
			for one: Dictionary in row:
				words.append(one["text"])
		if not words.is_empty():
			found.append(" ".join(words))
	return found


## The reading of a place that agrees best with the others.
func text(within: Rect2) -> String:
	return agreed(readings(within))


static func agreed(these: Array[String]) -> String:
	var best := ""
	var most := -1.0
	for one in these:
		var sum := 0.0
		for other in these:
			sum += likeness(one, other) + (0.1 if one == other else 0.0)
		if sum > most:
			most = sum
			best = one
	return best


## Whatever most of them say, or nothing if there are none.
static func vote(these: Array) -> Variant:
	var best: Variant = null
	for one: Variant in these:
		if best == null or these.count(one) > these.count(best):
			best = one
	return best


## Letters and digits alone, where those that look the same are the same.
static func plain(words: String) -> String:
	var made := ""
	for letter in words.to_upper():
		var at := "01|58".find(letter)
		if at >= 0:
			made += "OIISB"[at]
		elif (letter >= "A" and letter <= "Z") or (letter >= "2" and letter <= "9"):
			made += letter
	return made


## 1 for the same words, 0 for nothing in common.
static func likeness(one: String, other: String) -> float:
	var a := plain(one)
	var b := plain(other)
	var longest := maxi(a.length(), b.length())
	if longest == 0 or a == b:
		return 1.0 if a == b and longest > 0 else 0.0
	if absi(a.length() - b.length()) > longest / 2:
		return 0.0
	if longest > 60: # Long texts only need a rough answer.
		return a.similarity(b)
	var row := range(b.length() + 1)
	for i in a.length():
		var before: int = row[0]
		row[0] = i + 1
		for j in b.length():
			var kept: int = row[j + 1]
			row[j + 1] = mini(mini(row[j + 1], row[j]) + 1, before + (0 if a[i] == b[j] else 1))
			before = kept
	return 1.0 - float(row[b.length()]) / longest


## The number in what was read, also with an O for 0 and an I for 1. -1 if there is none.
static func number(words: String) -> int:
	var made := ""
	for letter in words:
		if letter in "0123456789":
			made += letter
		elif letter in "OoQ":
			made += "0"
		elif letter in "Il|i!":
			made += "1"
		elif letter in "B":
			made += "8"
		elif letter in "S":
			made += "5"
	return made.to_int() if made != "" else -1


func at(x: float, y: float) -> Color:
	return picture.get_pixel(clampi(int(x), 0, picture.get_width() - 1), clampi(int(y), 0, picture.get_height() - 1))


## How far a patch of one color goes to the left and right.
func band(x: float, y: float) -> Vector2:
	var color := at(x, y)
	var ends := Vector2(x, x)
	for way: int in [-1, 1]:
		var strange := 0
		var spot := int(x)
		while strange < 6 and spot > 0 and spot < picture.get_width() - 1:
			spot += way
			strange = strange + 1 if _differ(at(spot, y), color) > 0.12 else 0
		ends[0 if way < 0 else 1] = spot - way * strange
	return ends


static func _differ(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))
