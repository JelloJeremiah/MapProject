class_name ScrapHouse
extends MapBuilding
## A building from the kit, dressed the way the undercity builds: sheets, boards and plates nailed
## over a frame. Style WOOD is scrap all the way up. Style TIMBER keeps the ground floor of an old
## brick house from before the plate, with stories of scrap stacked on it.

## The share of boards among the metal sheets outside. Inside there are always more boards.
var boards: float = 0.35
var brick_color := Color("6c5046")

var _nailed := ScrapBuilder.new()
var _grafts: Array[Array] = []


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, kind: Style) -> void:
	super(map, spot, turn, plan, kind)
	stone_color = brick_color
	inner_color = Color("8a7866")
	wall_color = Color("5c4c40")
	beam_color = Color("4a3c32")
	floor_color = Color("6a5844")
	door_color = Color("56696a")
	var town := map as UndercityMap
	town._add_looks(_nailed)
	_nailed.add_look("brick", PaintKit.paint(Color.WHITE, PaintKit.Surface.STONE))
	_nailed.borrow_props(town._scrap)


func finish() -> void:
	super()
	for graft in _grafts:
		_build_graft(graft[0], graft[1], graft[2], graft[3])
	_nailed.finish(_map)


func _is_old(level: int) -> bool:
	return style == Style.TIMBER and level == 0


func _outside(level: int) -> Array:
	return [stone_color, PaintKit.Surface.STONE] if _is_old(level) else [wall_color, PaintKit.Surface.PLANKS]


## Walls: old brick stays as the kit makes it. Everything else is a dark core with scrap nailed to both sides.
func _panel(line: Transform3D, from: float, to: float, low: float, high: float, thick: float, outer: Array) -> void:
	if to - from < 0.01 or high - low < 0.01:
		return
	if not outer.is_empty() and outer[1] == PaintKit.Surface.STONE:
		super(line, from, to, low, high, thick, outer)
		return
	var middle := Vector3((from + to) * 0.5, (low + high) * 0.5, 0.0)
	var core := maxf(thick - 0.1, 0.06)
	_nailed.stuff = ScrapBuilder.WOOD
	_nailed.box(transform * line * Transform3D(Basis(), middle), Vector3(to - from, high - low, core), Color("2e2825"))
	_nailed.stuff = ScrapBuilder.METAL
	_solid(line * Transform3D(Basis(), middle), Vector3(to - from, high - low, thick))
	_nail_over(line * Transform3D(Basis(), middle), Vector2(to - from, high - low), core * 0.5, 0.8 if outer.is_empty() else boards)
	_nail_over(line * Transform3D(Basis(), middle) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), Vector2(to - from, high - low), core * 0.5, 0.8)


func _nail_over(wall: Transform3D, plan: Vector2, face: float, share: float) -> void:
	var x := -plan.x * 0.5
	while x < plan.x * 0.5 - 0.02:
		var piece := minf(_random.randf_range(0.7, 1.7), plan.x * 0.5 - x)
		if plan.x * 0.5 - x - piece < 0.35:
			piece = plan.x * 0.5 - x
		var place := transform * wall * Transform3D(Basis(), Vector3(x + piece * 0.5, 0.0, face + _random.randf_range(0.025, 0.045)))
		if _random.randf() < share:
			_nailed.planks(place, piece, plan.y, _pick(UndercityMap.BOARDS), _random)
		elif _random.randf() < 0.8 or piece < 0.5:
			_nailed.sheet(place, piece, plan.y, _pick(UndercityMap.RUST).darkened(_random.randf() * 0.15))
		else: # A flat plate, bolted along its edges.
			_nailed.box(place, Vector3(piece, plan.y, 0.03), _pick(UndercityMap.RUST))
			for bolt in 8:
				var at := Vector3((piece * 0.5 - 0.07) * (1.0 if bolt % 2 == 0 else -1.0), (floorf(bolt * 0.5) / 3.0 - 0.5) * (plan.y - 0.16), 0.015)
				_nailed.put("bolt", place * Transform3D(Basis(), at), UndercityMap.STEEL.lightened(0.2))
		x += piece


func _pick(colors: Array[Color]) -> Color:
	return colors[_random.randi() % colors.size()]


func _dress_wall(line: Transform3D, length: float, tall: float, openings: Array, level: int, side: Wall) -> void:
	var is_end := side == Wall.LEFT or side == Wall.RIGHT
	var reach := length * 0.5 + (THICK if is_end else 0.0)
	var face := THICK * 0.5
	var out := transform * line
	if _is_old(level):
		if not is_end: # The front and the back each bring two corners of old brick.
			for end: float in [-1.0, 1.0]:
				# The model's outer corner points along +X and -Z.
				var turn := Basis(Vector3.UP, -PI * 0.5) if end > 0.0 else Basis(Vector3.UP, PI)
				_nailed.put("quoin", out * Transform3D(turn.scaled(Vector3(1.0, tall / 3.0, 1.0)), Vector3(end * (reach - 0.02), 0.0, face - 0.02)), brick_color.lightened(0.1))
		for one: Opening in openings:
			if one.hole == Hole.WINDOW:
				_put(line, Vector3(one.at, one.tall + 0.14, face), Vector3(one.wide + 0.5, 0.26, 0.12), brick_color.lightened(0.12), PaintKit.Surface.STONE, -1, false)
				_put(line, Vector3(one.at, one.sill - 0.06, face + 0.03), Vector3(one.wide + 0.3, 0.12, 0.18), brick_color.lightened(0.16), PaintKit.Surface.STONE, -1, false)
			elif one.wide < 1.6:
				_nailed.put("brick_frame", out * Transform3D(Basis.from_scale(Vector3((one.wide + 0.5) / 1.58, (one.tall + 0.2) / 2.37, 0.6)), Vector3(one.at, 0.0, face)), brick_color.lightened(0.05))
		for patch in int(length / 1.6): # Where the plaster has come off.
			var at := Vector2(_random.randf_range(-0.5, 0.5) * (length - 1.6), _random.randf_range(0.3, tall - 0.7))
			_bare_brick(line, at, Vector2(_random.randf_range(0.5, 1.1), _random.randf_range(0.4, 0.9)), face, openings)
		return
	_dress_with_beams(line, length, reach, tall, openings, false)
	for one: Opening in openings:
		if one.hole != Hole.WINDOW:
			if level == 0: # A little roof of boards over the way in.
				_nailed.put("wood_awning", out * Transform3D(Basis.from_scale(Vector3((one.wide + 0.7) / 2.26, 0.45, 0.65)), Vector3(one.at, one.tall + 0.2, face)), _pick(UndercityMap.BOARDS))
			continue
		var pane := Vector2(one.wide, one.tall - one.sill)
		for edge: float in [-0.5, 0.5]:
			_put(line, Vector3(one.at, one.sill + (edge + 0.5) * pane.y, face + 0.02), Vector3(pane.x + 0.3, 0.11, 0.1), beam_color, PaintKit.Surface.WOOD, 0, false)
			_put(line, Vector3(one.at + edge * pane.x, one.sill + pane.y * 0.5, face + 0.02), Vector3(0.11, pane.y + 0.14, 0.09), beam_color, PaintKit.Surface.WOOD, 1, false)
		if _random.randf() < 0.65 and _is_free(openings, one.at, pane.x * 0.95, one) and absf(one.at) + pane.x * 0.95 < reach:
			var fit := Vector2(pane.x / 1.34, pane.y / 1.43)
			_nailed.put("shutters", out * Transform3D(Basis.from_scale(Vector3(fit.x, fit.y, 0.7)), Vector3(one.at, one.sill - 1.09 * fit.y, face - 0.03)), _pick(UndercityMap.RUST).lightened(0.1))
	for patch in int(length / 3.0): # Holes get covered with whatever is at hand.
		var at := _random.randf_range(-0.42, 0.42) * length
		if _is_free(openings, at, 0.6):
			_nailed.sheet(out * Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.25, 0.25)), Vector3(at, _random.randf_range(0.6, tall - 0.6), face + 0.07)),
					_random.randf_range(0.5, 1.0), _random.randf_range(0.4, 0.8), _pick(UndercityMap.RUST))


## A ragged patch of brickwork, leaving out bricks that would hang over a door or window.
func _bare_brick(line: Transform3D, middle: Vector2, half: Vector2, face: float, openings: Array) -> void:
	var tall := levels[1]
	for row in range(-int(half.y / 0.095), int(half.y / 0.095) + 1):
		for column in range(-int(half.x / 0.25), int(half.x / 0.25) + 1):
			var at := middle + Vector2((column + (0.5 if row % 2 == 0 else 0.0)) * 0.25, row * 0.095)
			var out := ((at - middle) / half).length()
			if out > _random.randf_range(0.75, 1.05) or at.y < 0.1 or at.y > tall - 0.2:
				continue
			var is_clear := true
			for one: Opening in openings:
				if absf(at.x - one.at) < one.wide * 0.5 + 0.35 and at.y > one.sill - 0.25 and at.y < one.tall + 0.35:
					is_clear = false
			if is_clear:
				_nailed.box(transform * line * Transform3D(Basis(), Vector3(at.x, at.y, face)), Vector3(0.235, 0.082, 0.03 + _random.randf() * 0.02),
						Color("7e4a3a").lightened(_random.randf() * 0.12).darkened(_random.randf() * 0.3), "brick")


## A closet somebody bolted onto the outside of an upper floor, propped up from below.
## `at` is measured like the kit's openings. It cannot be entered.
func add_graft(level: int, side: Wall, at: float, plan := Vector3(1.8, 2.0, 0.9)) -> void:
	_grafts.append([level, side, at, plan])


func _build_graft(level: int, side: Wall, at: float, plan: Vector3) -> void:
	var foot := transform * _wall_line(side, level) * Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.03, 0.03)), Vector3(at, 0.15, THICK * 0.5))
	var middle := foot * Transform3D(Basis(), Vector3(0.0, plan.y * 0.5, plan.z * 0.5))
	_nailed.stuff = ScrapBuilder.WOOD
	_nailed.box(middle, plan - Vector3(0.08, 0.0, 0.0), Color("2e2825"))
	for end: float in [-0.42, 0.42]:
		_nailed.pipe(foot * Vector3(end * plan.x, 0.0, plan.z * 0.9), foot * Vector3(end * plan.x, -1.0, 0.02), 0.05, beam_color, 6)
	_nailed.stuff = ScrapBuilder.METAL
	var color := _pick(UndercityMap.RUST)
	_nailed.sheet(middle * Transform3D(Basis(), Vector3(0.0, 0.0, plan.z * 0.5 + 0.03)), plan.x, plan.y, color)
	for end: float in [-1.0, 1.0]:
		_nailed.planks(middle * Transform3D(Basis(Vector3.UP, end * PI * 0.5), Vector3(end * plan.x * 0.5, 0.0, 0.0)), plan.z, plan.y, _pick(UndercityMap.BOARDS), _random)
	_nailed.sheet(middle * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.2), Vector3(0.0, plan.y * 0.5 + 0.14, 0.05)), plan.x + 0.35, plan.z + 0.5, _pick(UndercityMap.RUST).darkened(0.1))
	var pane := middle * Transform3D(Basis(), Vector3(0.0, 0.15, plan.z * 0.5 + 0.08))
	_map.windows.add_window(pane, Vector2(0.62, 0.55), MapWindows.Room.ANY, 1.0, Color.TRANSPARENT)
	_nailed.stuff = ScrapBuilder.WOOD
	for edge: float in [-0.5, 0.5]:
		_nailed.box(pane * Transform3D(Basis(), Vector3(0.0, edge * 0.55, 0.0)), Vector3(0.8, 0.09, 0.07), beam_color)
		_nailed.box(pane * Transform3D(Basis(), Vector3(edge * 0.62, 0.0, 0.0)), Vector3(0.09, 0.62, 0.07), beam_color)
	_nailed.stuff = ScrapBuilder.METAL
	_solid(transform.affine_inverse() * middle, plan)


## Beams go into the scrap, floors keep the kit's boards, and a terrace is boarded over too.
func _add(place: Transform3D, plan: Vector3, color: Color, surface: PaintKit.Surface, grain: int = -1, dry: bool = false, line: Transform3D = Transform3D.IDENTITY) -> void:
	if surface == PaintKit.Surface.WOOD:
		_nailed.stuff = ScrapBuilder.WOOD
		_nailed.box(transform * place, plan, color)
		_nailed.stuff = ScrapBuilder.METAL
	elif surface == PaintKit.Surface.STONE and plan.y < 0.1 and place.origin.y > 1.0:
		super(place, plan, floor_color.darkened(0.2), PaintKit.Surface.PLANKS, 0, dry, line)
	else:
		super(place, plan, color, surface, grain, dry, line)


## Gable ends boarded up, each board cut to the slope.
func _prism(frame: Transform3D, x: float, thick: float, span: float, rise: float, color: Color, surface: PaintKit.Surface, dry: bool) -> void:
	if dry:
		super(frame, x, thick, span, rise, inner_color, PaintKit.Surface.PLANKS, dry)
		return
	super(frame, x, thick, span, rise, color, surface, dry)
	_nailed.stuff = ScrapBuilder.WOOD
	var z := -span * 0.5
	while z < span * 0.5 - 0.05:
		var board := minf(_random.randf_range(0.16, 0.3), span * 0.5 - z)
		var middle := z + board * 0.5
		var tall := rise * (1.0 - absf(middle) / (span * 0.5))
		_nailed.box(transform * frame * Transform3D(Basis(), Vector3(x + signf(x) * (thick * 0.5 + 0.02), tall * 0.5, middle)), Vector3(0.04, tall, board - 0.015),
				_pick(UndercityMap.BOARDS).darkened(_random.randf() * 0.3))
		z += board
	_nailed.stuff = ScrapBuilder.METAL


## Corrugated sheets in place of shingles, held down by tires and bricks.
func _shingle(sheet: Transform3D, length: float, slope: float) -> void:
	var strips := maxi(int(length / 1.15), 1)
	for strip in strips:
		var x := ((strip + 0.5) / strips - 0.5) * length
		var turn := Basis(Vector3.UP, _random.randf_range(-0.03, 0.03)) * Basis(Vector3.RIGHT, -PI * 0.5)
		var long := slope * _random.randf_range(0.98, 1.1)
		_nailed.sheet(transform * sheet * Transform3D(turn, Vector3(x, 0.12 + strip % 2 * 0.045, long * 0.5)), length / strips + 0.25, long, _pick(UndercityMap.RUST).darkened(0.1))
		if _random.randf() < 0.4:
			_nailed.put("tire", transform * sheet * Transform3D(Basis(), Vector3(x, 0.17, _random.randf_range(0.3, 0.75) * slope)), Color("38373c"))
