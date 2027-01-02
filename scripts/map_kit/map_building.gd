class_name MapBuilding
extends Node3D
## One building people can walk into, with as many floors as you like. Made by `MapBuildings.add`.
## Plans are in metres from the middle of the building: x to the right and y toward the FRONT,
## as seen on a drawing with the front at the bottom. Level 0 is the ground floor.

## TIMBER is plaster and beams over a stone ground floor, each story a little wider than the last.
## IRON is sheets, plates or panels over a frame, on a masonry ground floor if it has upper ones. LOCAL is whatever people here
## build with, for a house of its wealth: use it wherever nothing speaks against it. On a map with a `building_style`, the others
## too are only a wish, and the style says what is built in their place.
enum Style { TIMBER, STONE, WOOD, ADOBE, IRON, LOCAL }
## GABLE leaves an attic under it. FLAT is a terrace with a low wall. Stairs can lead up to either.
enum Roof { GABLE, FLAT }
enum Wall { FRONT, BACK, LEFT, RIGHT }
enum Hole { DOOR, GAP, WINDOW }

const THICK: float = 0.3 # Outer walls.
const SLAB: float = 0.28 # Floors, with the ceiling below them.
const STEP: float = 0.18
const SLOPE: float = 1.35 # Metres forward for each metre up a staircase.
const HEADROOM: float = 2.0


## One opening in a wall.
class Opening:
	var hole: Hole
	var side: Wall
	var at: float
	var wide: float
	var tall: float
	var sill: float
	var is_open: bool
	var is_indoors: bool = false # Leads into a wing, so it needs no steps.


## How much deeper than usual the hollows of walls and floors look (see shaders/depth.gdshaderinc).
const WALL_RELIEF: Dictionary[PaintKit.Surface, float] = {
	PaintKit.Surface.STONE: 0.8, PaintKit.Surface.PLANKS: 1.5, PaintKit.Surface.WOOD: 1.3,
	PaintKit.Surface.BLOCKS: 1.4, PaintKit.Surface.FIELDSTONE: 1.4, PaintKit.Surface.BRICK: 1.4, PaintKit.Surface.FLAGSTONES: 1.3}


## The colors, to change before the map has finished building.
var wall_color := Color("ddd2ba")
var stone_color := Color("9a9288")
var beam_color := Color("5a4232")
var floor_color := Color("8a6a48")
var inner_color := Color("d6cab2")
var roof_color := Color("7a4a3a")
var door_color := Color("6a4a34")
var chimney_color := Color("8a5442")
var mortar_color := Color("9c9484")
## What stone walls are built of: BLOCKS, FIELDSTONE or BRICK. The style chooses, and the map can change it.
var masonry: PaintKit.Surface = PaintKit.Surface.FIELDSTONE
var chimney: PaintKit.Surface = PaintKit.Surface.BRICK
## How much plaster has fallen off the outside, baring brick behind it. 0 is none, 0.3 some, 0.6 a ruin.
var crumble: float = 0.0
var bare_color := Color("7f4a38") ## The brick behind the plaster.
## How dusty and broken the windows are, against the rest of the map.
var wear: float = 1.0
## How steep a gable is. 1 is 45 degrees.
var pitch: float = 0.95

## How people build here, or null for a map without a style. See BuildStyle.
var kit: BuildStyle
## From 0, the poorest, to 1. With `purpose` it decides on the roof and everything hung on the house. A house on a plot of a
## settlement takes both from there.
var wealth: float = 0.5
var purpose: BuildStyle.Purpose = BuildStyle.Purpose.HOME

var size: Vector2
var style: Style
## Height of every floor above the ground floor's, and of the attic or terrace on top.
var levels: Array[float] = [0.0]
## For tests: where each staircase begins and ends, in the world.
var climbs: Array[PackedVector3Array] = []
var doors: Array[MapDoor] = []
var roof: Roof = Roof.GABLE
## What this building tells about the place. A building with the name of a settlement plot takes over its `why`.
var why: String = ""
## The building this is a wing of, or null.
var part_of: MapBuilding
## Sides that touch a neighbor. No roof hangs over them, and the ridge runs from one to the other.
var joined: Array[Wall] = []

var _parts: HouseParts # Null without a style.
var _given_roof: Color
var _map: GameMap
var _random := RandomNumberGenerator.new()
var _bottom: float = -0.6 # How far down the foundation goes.
var _jetty: float = 0.0
var _stories: Array[Array] = []
var _stairs: Array[Dictionary] = []
var _inner_walls: Array[Dictionary] = []
var _balconies: Array[Dictionary] = []
var _tools: Dictionary[Material, SurfaceTool] = {}
var _looks: Dictionary[String, Material] = {}
var _weave: PaintKit.Fabric = PaintKit.Fabric.LINEN # How the next cloth is woven.
var _body := StaticBody3D.new()
var _fit := WallFit.new() # Where plaster meets timber, windows and corners.
var _strips: EdgeStrips # Worn edges of stone and brick, on maps with `edge_wear`.
var _sides_here: Array[WallFit.WallSide] = [] # Of the wall being raised now.
var _shared: int = -1 # The side a wing has in common with its house. It has no wall of its own there.
var _lean_tos: Array[Dictionary] = []
var _landings: Array[Dictionary] = []
var _wings: Array[MapBuilding] = []
var _is_attic: bool = false # While building what lies close under a roof.


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, kind: Style) -> void:
	_map = map
	if map.edge_wear > 0.0:
		_strips = EdgeStrips.new()
	_random.seed = map.map_seed + roundi(spot.x * 31.0 + spot.y * 57.0)
	size = plan
	if part_of != null:
		kit = part_of.kit
		wealth = part_of.wealth
		purpose = part_of.purpose
	else:
		kit = map.buildings.style_at(spot)
		if kit != null:
			kind = kit.kind_for(kind, wealth, _luck_of(1)) as Style
	if kind == Style.LOCAL:
		kind = Style.TIMBER
	style = kind
	_jetty = 0.22 if kind == Style.TIMBER else 0.0
	if kind == Style.ADOBE:
		wall_color = Color("c89a6a")
		inner_color = Color("d8bc94")
		roof = Roof.FLAT
		chimney = PaintKit.Surface.CLAY
		chimney_color = wall_color
	elif kind == Style.WOOD:
		wall_color = Color("80624a")
		inner_color = Color("94765a")
		chimney = PaintKit.Surface.FIELDSTONE
		chimney_color = stone_color
	elif kind == Style.STONE:
		wall_color = stone_color
		inner_color = Color("aca294")
		masonry = PaintKit.Surface.BLOCKS
		chimney = PaintKit.Surface.BLOCKS
		chimney_color = stone_color
	if kit != null:
		_take_style()
	rotation.y = turn
	var highest := -INF
	var lowest := INF
	var steps := Vector2i((plan / 1.0).ceil()) + Vector2i.ONE
	for x in steps.x + 1:
		for z in steps.y + 1:
			var out := Vector3((x / float(steps.x) - 0.5) * (plan.x + 0.8), 0.0, (z / float(steps.y) - 0.5) * (plan.y + 0.8))
			var there := Vector3(spot.x, 0.0, spot.y) + basis * out
			var height := map.terrain.height_at(there.x, there.z)
			highest = maxf(highest, height)
			lowest = minf(lowest, height)
			map.terrain.keep_clear(Vector2(there.x, there.z), 4.0, 1.3)
			map.terrain.keep_bare(Vector2(there.x, there.z), 1.1)
	position = Vector3(spot.x, highest + 0.15, spot.y)
	_bottom = lowest - position.y - 0.6


## The colors and materials of the place, for this house.
func _take_style() -> void:
	masonry = kit.masonry
	chimney = kit.masonry
	stone_color = kit.stone_color
	chimney_color = kit.stone_color
	if kit.frame == BuildStyle.Frame.WOOD: # Otherwise only what is outside is made of it.
		beam_color = kit.frame_color
	wall_color = BuildStyle.one_of(kit.wall_colors.get(style, PackedColorArray()), _luck_of(2), stone_color if style == Style.STONE else wall_color)
	door_color = BuildStyle.one_of(kit.door_colors, _luck_of(3), door_color)
	if style == Style.IRON:
		inner_color = Color("94765a") if kit.frame != BuildStyle.Frame.SMOOTH else Color("c9ccca")
	pitch = kit.steepness
	if _map.window_frost > 0.2: # Snow must slide off.
		pitch = maxf(pitch, 1.05)
	if _map.sandy_ground: # Sun and sand take the color out of everything.
		wall_color = wall_color.lerp(Color("c8b08a"), 0.2)
	if part_of == null and _luck_of(4) < kit.flat_roofs:
		roof = Roof.FLAT
	_given_roof = roof_color


## The same number from 0 to 1 every time, for one house and one question.
func _luck_of(question: int) -> float:
	return absi(hash(Vector2i(_random.seed % 1000003, question))) % 1000 / 1000.0


# --- Openings, for `add_story` and `add_inner_wall` ---

## A door people can open. `at` is metres from the middle of the wall, to the right as seen from outside.
static func door(side: Wall, at: float = 0.0, wide: float = 1.15, tall: float = 2.2, is_open: bool = false) -> Opening:
	return _opening(Hole.DOOR, side, at, wide, tall, 0.0, is_open)


## A doorway without a door.
static func gap(side: Wall, at: float = 0.0, wide: float = 1.2, tall: float = 2.2) -> Opening:
	return _opening(Hole.GAP, side, at, wide, tall, 0.0, true)


## A window of true glass. `sill` is its height above the floor.
static func window(side: Wall, at: float = 0.0, wide: float = 1.1, tall: float = 1.2, sill: float = 0.95) -> Opening:
	return _opening(Hole.WINDOW, side, at, wide, sill + tall, sill, false)


static func _opening(hole: Hole, side: Wall, at: float, wide: float, tall: float, sill: float, is_open: bool) -> Opening:
	var made := Opening.new()
	made.hole = hole
	made.side = side
	made.at = at
	made.wide = wide
	made.tall = tall
	made.sill = sill
	made.is_open = is_open
	return made


# --- What a building is made of. Call these from the bottom up ---

## The next story up, with its doors and windows. `tall` is from its floor to the floor above.
func add_story(openings: Array = [], tall: float = 3.2) -> void:
	_stories.append(openings)
	levels.append(levels[-1] + tall)


## Stairs from `level` to the one above. `foot` is the middle of the bottom step and `way` the direction
## they climb, along the plan: Vector2.LEFT, RIGHT, UP (toward the back) or DOWN (toward the front).
## They need about 1.35 metres of floor for each metre up. The hole above and its railing come by themselves.
func add_stairs(level: int, foot: Vector2, way: Vector2, wide: float = 1.15) -> void:
	_stairs.append({"level": level, "foot": foot, "way": way.normalized(), "wide": wide})


## A thin wall between rooms. Its openings are placed from its middle; which side they name does not matter.
func add_inner_wall(level: int, from: Vector2, to: Vector2, openings: Array = []) -> void:
	_inner_walls.append({"level": level, "from": from, "to": to, "openings": openings})


## A balcony outside an upper level. Give that story a door or gap at the same place.
func add_balcony(level: int, side: Wall, at: float = 0.0, wide: float = 3.0, deep: float = 1.3) -> void:
	_balconies.append({"level": level, "side": side, "at": at, "wide": wide, "deep": deep})


## A lamp hanging from the ceiling.
func add_lamp(level: int, at: Vector2) -> void:
	var ceiling := (levels[level + 1] - levels[level] - SLAB) if level < levels.size() - 1 else 2.4
	_map.lights.add(MapLights.Kind.HANGING, _in_world(at, level), rotation.y, Color.WHITE, ceiling)


## A place on one of the floors, in the world, to put your own things on.
func spot_on(level: int, at: Vector2, turn: float = 0.0) -> Transform3D:
	return transform * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(at.x, levels[level], at.y))


func add_table(level: int, at: Vector2, turn: float = 0.0, long: float = 1.7) -> void:
	var place := _on_floor(level, at, turn)
	var wood := _wood_like(floor_color, 0.61)
	_boards(place, Vector3(0.0, 0.76, 0.0), Vector3(long, 0.07, 0.85), wood, 0, 2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_put(place, Vector3(x * (long * 0.5 - 0.12), 0.37, z * 0.32), Vector3(0.09, 0.74, 0.09), _beams(), PaintKit.Surface.WOOD, 1)
		_put(place, Vector3(0.0, 0.44, x * 0.72), Vector3(long - 0.2, 0.06, 0.28), wood, PaintKit.Surface.WOOD, 0)
		for end: float in [-1.0, 1.0]:
			_put(place, Vector3(end * (long * 0.5 - 0.3), 0.21, x * 0.72), Vector3(0.07, 0.42, 0.24), _beams(), PaintKit.Surface.WOOD, 1)
	_solid(place * Transform3D(Basis(), Vector3(0.0, 0.4, 0.0)), Vector3(long, 0.8, 0.85))
	for x: float in [-1.0, 1.0]:
		_solid(place * Transform3D(Basis(), Vector3(0.0, 0.23, x * 0.72)), Vector3(long - 0.2, 0.46, 0.28))


## A bed with its head at the back.
func add_bed(level: int, at: Vector2, turn: float = 0.0, blanket: Color = Color("7a3f3a")) -> void:
	var place := _on_floor(level, at, turn)
	_put(place, Vector3(0.0, 0.25, 0.0), Vector3(1.05, 0.22, 2.05), _beams(), PaintKit.Surface.WOOD, 2)
	_put(place, Vector3(0.0, 0.42, 0.0), Vector3(0.95, 0.16, 1.95), Color("d6cbb4"), PaintKit.Surface.CLOTH, -1)
	_weave = PaintKit.Fabric.WOOL
	_put(place, Vector3(0.0, 0.47, 0.3), Vector3(1.03, 0.14, 1.4), blanket, PaintKit.Surface.CLOTH, -1)
	_weave = PaintKit.Fabric.LINEN
	_put(place, Vector3(0.0, 0.55, -0.74), Vector3(0.62, 0.13, 0.36), Color("e6dfcd"), PaintKit.Surface.CLOTH, -1)
	for end: float in [-1.0, 1.0]:
		_boards(place, Vector3(0.0, 0.5 if end < 0.0 else 0.32, end * 1.04), Vector3(1.12, 1.0 if end < 0.0 else 0.64, 0.07), _beams(), 0, 1)
	_solid(place * Transform3D(Basis(), Vector3(0.0, 0.3, 0.0)), Vector3(1.1, 0.6, 2.15))


## Shelves with their back at the back, holding books, jars and boxes.
func add_shelves(level: int, at: Vector2, turn: float = 0.0, wide: float = 1.4) -> void:
	var place := _on_floor(level, at, turn)
	for end: float in [-0.5, 0.5]:
		_put(place, Vector3(end * wide, 0.95, 0.0), Vector3(0.05, 1.9, 0.34), _beams(), PaintKit.Surface.WOOD, 1)
	_boards(place, Vector3(0.0, 0.95, -0.15), Vector3(wide, 1.88, 0.03), _beams().darkened(0.2), 1, 0)
	for row in 5:
		var up := 0.1 + row * 0.44
		_put(place, Vector3(0.0, up, 0.0), Vector3(wide, 0.04, 0.32), _beams().lightened(0.08), PaintKit.Surface.WOOD, 0)
		var x := -wide * 0.5 + 0.08
		while row < 4 and x < wide * 0.5 - 0.12:
			var thing := Vector3(_random.randf_range(0.04, 0.09), _random.randf_range(0.2, 0.32), 0.2)
			if _random.randf() < 0.18:
				thing = Vector3(0.18, 0.2, 0.22)
			if x + thing.x < wide * 0.5 - 0.04 and _random.randf() < 0.82:
				var dye: Color = [Color("7a3b34"), Color("3f5a55"), Color("8a7440"), Color("4a4660"), Color("6a5038")][_random.randi() % 5]
				_put(place, Vector3(x + thing.x * 0.5, up + 0.02 + thing.y * 0.5, 0.0), thing, dye, PaintKit.Surface.CLOTH, -1)
			x += thing.x + 0.015
	_solid(place * Transform3D(Basis(), Vector3(0.0, 0.95, 0.0)), Vector3(wide + 0.05, 1.9, 0.36))


## A brick-shaped chimney of stone, from the ground through every floor and out of the roof.
func add_chimney(at: Vector2, plan: Vector2 = Vector2(1.3, 0.7)) -> void:
	_stairs.append({"chimney": Rect2(at - plan * 0.5, plan)})


## Another part of the house, standing out from one of its walls and open to it through a wide doorway. `plan` is its width
## along that wall and how far it reaches out. Give this house its own ground story first, then call `add_story` on the
## wing it returns, whose FRONT faces away from this house. If both are equally tall, their roofs grow together.
func add_wing(side: Wall, at: float, plan: Vector2, way_in: float = 0.0, wide: float = 1.5) -> MapBuilding:
	if _stories.is_empty():
		push_error("%s: add its ground story before a wing" % name)
		return null
	var wing := _kin()
	var line := transform * _wall_line(side, 0) * Transform3D(Basis(), Vector3(at, 0.0, plan.y * 0.5 - THICK * 0.5))
	wing.part_of = self
	_map.buildings.add("%s wing %d" % [name, _wings.size() + 1], Vector2(line.origin.x, line.origin.z), rad_to_deg(line.basis.get_euler().y), plan, style, wing)
	var highest := wing.position.y - 0.15
	if highest > position.y + 0.05:
		push_error("%s: the hill is %.1f m too high for a wing there; level the ground, or choose another side" % [name, highest - position.y])
	wing._bottom += wing.position.y - position.y
	wing.position.y = position.y - 0.004 # So their floors never flicker where they meet.
	wing._jetty = 0.0
	wing._shared = Wall.BACK
	for color: StringName in [&"wall_color", &"stone_color", &"beam_color", &"floor_color", &"inner_color", &"roof_color", &"door_color",
			&"chimney_color", &"mortar_color", &"masonry", &"chimney", &"crumble", &"bare_color", &"wear", &"pitch", &"roof"]:
		wing.set(color, get(color))
	_wings.append(wing)
	var way := gap(side, at + way_in, wide)
	way.is_indoors = true
	_stories[0].append(way)
	var middle := _wall_line(side, 0) * Transform3D(Basis(), Vector3(at + way_in, 0.1, 0.0))
	_map.ways.append(PackedVector3Array([transform * (middle * Vector3(0.0, 0.0, 1.1)), transform * (middle * Vector3(0.0, 0.0, -1.1))]))
	return wing


## A shed against a wall, under a roof of its own that slopes away: for firewood, a cow or a stall. `closed` boards up its
## ends and leaves the front half open. Builds nothing and answers false where the hill would bury it.
func add_lean_to(side: Wall, at: float, wide: float, deep: float = 2.0, closed: bool = false, tall: float = 2.65) -> bool:
	var line := transform * _wall_line(side, 0)
	for along: float in [-wide * 0.5, 0.0, wide * 0.5]:
		var edge := line * Vector3(at + along, 0.0, deep + 0.3)
		if _map.terrain.height_at(edge.x, edge.z) - position.y > tall - 0.32 * deep - 1.6:
			return false # Too low to stand under.
	_lean_tos.append({"side": side, "at": at, "wide": wide, "deep": deep, "closed": closed, "tall": tall})
	for x in ceili(wide) + 1:
		for z in ceili(deep) + 1:
			var spot := line * Vector3(at - wide * 0.5 + minf(x, wide), 0.0, 0.3 + minf(z, deep))
			_map.terrain.keep_clear(Vector2(spot.x, spot.z), 3.4, 0.8)
			_map.terrain.keep_bare(Vector2(spot.x, spot.z), 0.8)
	return true


## A place on the ground under a lean-to or beside a wall, in the world: `along` the wall and `out` from it.
func spot_beside(side: Wall, along: float, out: float, turn: float = 0.0) -> Transform3D:
	var place := transform * _wall_line(side, 0) * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(along, 0.0, THICK * 0.5 + out))
	place.origin.y = _map.terrain.height_at(place.origin.x, place.origin.z)
	return place


## A small bridge of boards from a door on an upper floor to the hill behind the house, so it has a street on two levels.
## Give that story a door in the same place, and call `MapLinks.join_up` after it, so no terrace wall stands in the way.
func add_landing(level: int, side: Wall, at: float = 0.0, wide: float = 1.5) -> void:
	_landings.append({"level": level, "side": side, "at": at, "wide": wide})
	for step in 21: # Until a little beyond where the boards meet the hill.
		var spot := transform * _wall_line(side, level) * Vector3(at, 0.0, step * 0.5)
		_map.back_doors.append(Vector2(spot.x, spot.z))
		if _map.terrain.height_at(spot.x, spot.z) > spot.y + 0.3:
			break


# --- Building it ---

## Called by MapBuildings once the map has said everything it wants.
func finish() -> void:
	if _stories.is_empty():
		add_story()
	if kit != null:
		_parts = HouseParts.new(self)
	_body.set_meta(&"footing", "wood") # What floors and stairs sound like.
	add_child(_body)
	_lay_foundation()
	for level in _stories.size():
		_raise_story(level)
	for level in range(1, levels.size()):
		_lay_floor(level)
	for stairs in _stairs:
		if stairs.has("level"):
			_build_stairs(stairs)
	for wall in _inner_walls:
		_build_inner_wall(wall)
	for balcony in _balconies:
		_build_balcony(balcony)
	for landing in _landings:
		_build_landing(landing)
	for shed in _lean_tos:
		_build_lean_to(shed)
	if roof == Roof.GABLE and _shared >= 0:
		_build_wing_roof()
	elif roof == Roof.GABLE:
		_build_gable()
	else:
		_build_parapet()
	_build_chimneys()
	if _parts != null:
		_parts.finish()
	if not _fit.is_empty():
		var picture := _fit.make_picture()
		for look: ShaderMaterial in _looks.values():
			if look.get_shader_parameter(&"surface_kind") == PaintKit.Surface.PLASTER:
				look.set_shader_parameter(&"fit_map", picture)
	for look in _tools:
		PaintKit.add_mesh(self, _tools[look].commit(), look)
	_tools.clear()
	var worn := _strips.make() if _strips != null else null
	if worn != null:
		TownModels.lay_edges(self, worn, _map.buildings.edge_look(), Transform3D.IDENTITY, position)
	_strips = null


## Whether nothing has been added to its one box.
func is_plain() -> bool:
	return joined.is_empty() and _wings.is_empty() and _lean_tos.is_empty() and _balconies.is_empty() and _landings.is_empty()


## The space rain and snow stay out of: a box one metre across, moved and stretched over the inside.
func dry_space() -> Transform3D:
	var top := levels[-1] + (_span(levels.size() - 1) * 0.5 * pitch if roof == Roof.GABLE else 0.0)
	var plan := _plan(levels.size() - 1)
	return transform * Transform3D(Basis.from_scale(Vector3(plan.x, top + 0.4, plan.y)), Vector3(0.0, top * 0.5 - 0.2, 0.0))


## Width and depth of a level, outside. The top one is the size of the story under it.
func _plan(level: int) -> Vector2:
	return size + Vector2.ONE * 2.0 * _jetty * mini(level, _stories.size() - 1)


func _span(level: int) -> float:
	var plan := _plan(level)
	return plan.y if _ridge_along_x(level) else plan.x


## Which way the ridge runs: along the longer side, or from neighbor to neighbor, or straight out for a wing.
func _ridge_along_x(level: int) -> bool:
	if _shared >= 0:
		return false
	if not joined.is_empty():
		return Wall.LEFT in joined or Wall.RIGHT in joined
	var plan := _plan(level)
	return plan.x >= plan.y


## What a wing or neighbor is made as. Other kinds of building give their own.
func _kin() -> MapBuilding:
	return MapBuilding.new()


func _in_world(at: Vector2, level: int) -> Vector3:
	return transform * Vector3(at.x, levels[level], at.y)


func _on_floor(level: int, at: Vector2, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(at.x, levels[level], at.y))


## The middle of a wall at floor height: X runs right as seen from outside, Z points out.
func _wall_line(side: Wall, level: int) -> Transform3D:
	var plan := _plan(level) * 0.5 - Vector2.ONE * THICK * 0.5
	var up := levels[level]
	match side:
		Wall.FRONT:
			return Transform3D(Basis(), Vector3(0.0, up, plan.y))
		Wall.BACK:
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, up, -plan.y))
		Wall.RIGHT:
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(plan.x, up, 0.0))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-plan.x, up, 0.0))


func _wall_length(side: Wall, level: int) -> float:
	var plan := _plan(level)
	return plan.x if side == Wall.FRONT or side == Wall.BACK else plan.y - THICK * 2.0 + 0.04 # Tucked into the other two, so no light gets in.


func _holes_in(level: int) -> Array[Rect2]:
	var holes: Array[Rect2] = []
	for stairs in _stairs:
		if stairs.has("chimney"):
			holes.append(stairs.chimney)
		elif stairs.level == level - 1:
			holes.append(_stair_hole(stairs))
	return holes


func _stair_run(stairs: Dictionary) -> float:
	return (levels[stairs.level + 1] - levels[stairs.level]) * SLOPE


func _stair_hole(stairs: Dictionary) -> Rect2:
	var rise: float = levels[stairs.level + 1] - levels[stairs.level]
	var clear := maxf((rise - SLAB - 0.15 - HEADROOM) * SLOPE, 0.2)
	var across: Vector2 = Vector2(stairs.way.y, stairs.way.x).abs() * (stairs.wide * 0.5 + 0.06)
	var near: Vector2 = stairs.foot + stairs.way * clear
	var far: Vector2 = stairs.foot + stairs.way * _stair_run(stairs)
	return Rect2(near - across, Vector2.ZERO).expand(near + across).expand(far - across).expand(far + across)


func _lay_foundation() -> void:
	var plan := _plan(0)
	var deep := -_bottom
	_add(Transform3D(Basis(), Vector3(0.0, _bottom * 0.5 - 0.05, 0.0)), Vector3(plan.x + 0.16, deep - 0.1, plan.y + 0.16), stone_color.darkened(0.12), masonry)
	_solid(Transform3D(Basis(), Vector3(0.0, _bottom * 0.5, 0.0)), Vector3(plan.x + 0.1, deep, plan.y + 0.1))
	var boards := style != Style.STONE and style != Style.ADOBE
	_add(Transform3D(Basis(), Vector3(0.0, -0.06, 0.0)), Vector3(plan.x - 0.1, 0.12, plan.y - 0.1), floor_color if boards else stone_color.darkened(0.05),
			PaintKit.Surface.PLANKS if boards else PaintKit.Surface.FLAGSTONES, 0, true)
	for opening: Opening in _stories[0]:
		if opening.hole != Hole.WINDOW and not opening.is_indoors:
			_build_doorstep(opening)


## Steps from a door down to the ground outside.
func _build_doorstep(opening: Opening) -> void:
	var line := _wall_line(opening.side, 0) * Transform3D(Basis(), Vector3(opening.at, 0.0, THICK * 0.5))
	var land := 0.55
	var drop := 0.0
	for guess in 3: # The more steps there are, the farther out they reach the ground.
		var toe := transform * line * Vector3(0.0, 0.0, land + ceilf(drop / STEP) * 0.3)
		drop = maxf(position.y - _map.terrain.height_at(toe.x, toe.z), 0.0)
	var wide := opening.wide + 0.6
	var count := ceili(drop / STEP)
	var tint := stone_color.darkened(0.06)
	for step in count + 1:
		var top := -step * drop / maxi(count, 1) - 0.01
		var from := 0.0 if step == 0 else land + (step - 1) * 0.3
		var to := land + step * 0.3
		_add(line * Transform3D(Basis(), Vector3(0.0, (top + _bottom) * 0.5, (from + to) * 0.5)), Vector3(wide, top - _bottom, to - from), tint, PaintKit.Surface.STONE)
	_solid(line * Transform3D(Basis(), Vector3(0.0, _bottom * 0.5, land * 0.5)), Vector3(wide, -_bottom, land))
	if count > 0:
		_solid_ramp(line * Vector3(0.0, -drop, land + count * 0.3), line * Vector3(0.0, 0.0, land), wide)


func _raise_story(level: int) -> void:
	var tall := levels[level + 1] - levels[level]
	for side: Wall in Wall.values():
		if side == _shared:
			continue
		var openings: Array = _stories[level].filter(func(one: Opening) -> bool: return one.side == side)
		var line := _wall_line(side, level)
		var length := _wall_length(side, level)
		_check_openings(openings, length, tall, level)
		_raise_wall(line, length, tall, THICK, openings, _outside(level))
		_dress_wall(line, length, tall, openings, level, side)


## Color and material of a story's outer walls.
func _outside(level: int) -> Array:
	match style:
		Style.TIMBER:
			return [stone_color, masonry] if level == 0 else [wall_color, PaintKit.Surface.PLASTER]
		Style.WOOD:
			return [wall_color, PaintKit.Surface.PLANKS]
		Style.IRON:
			return [stone_color, masonry] if _is_stone(level) else [wall_color, PaintKit.Surface.METAL]
		Style.ADOBE:
			return [wall_color, PaintKit.Surface.CLAY]
	return [wall_color, masonry]


## Whether the outer walls of a story are masonry with cut corners.
func _is_stone(level: int) -> bool:
	return style == Style.STONE or (level == 0 and (style == Style.TIMBER or (style == Style.IRON and _stories.size() > 1)))


func _inside() -> Array:
	match style:
		Style.WOOD:
			return [inner_color, PaintKit.Surface.PLANKS]
		Style.IRON:
			return [inner_color, PaintKit.Surface.PLASTER if kit != null and kit.frame == BuildStyle.Frame.SMOOTH else PaintKit.Surface.PLANKS]
		Style.STONE:
			return [inner_color, masonry]
		Style.ADOBE:
			return [inner_color, PaintKit.Surface.CLAY]
	return [inner_color, PaintKit.Surface.PLASTER]


func _check_openings(openings: Array, length: float, tall: float, level: int) -> void:
	openings.sort_custom(func(a: Opening, b: Opening) -> bool: return a.at < b.at)
	var free := -length * 0.5
	for one: Opening in openings:
		if one.at - one.wide * 0.5 < free or one.at + one.wide * 0.5 > length * 0.5:
			push_error("%s: an opening at %.1f on level %d overlaps another or runs off its %.1f m wall" % [name, one.at, level, length])
		if one.tall > tall - SLAB:
			push_error("%s: an opening on level %d reaches into the ceiling; make the story taller" % [name, level])
		free = one.at + one.wide * 0.5


## A wall with holes in it, painted differently on each side. An empty `outer` means indoors on both.
func _raise_wall(line: Transform3D, length: float, tall: float, thick: float, openings: Array, outer: Array) -> void:
	var from := -length * 0.5
	var out := line * Transform3D(Basis(), Vector3(from, 0.0, thick * 0.5))
	var back := line * Transform3D(Basis(Vector3.UP, PI), Vector3(-from, 0.0, thick * -0.5))
	_describe_side(out, Vector2(length, tall), _inside() if outer.is_empty() else outer, openings, 1.0, not outer.is_empty())
	_describe_side(back, Vector2(length, tall), _inside(), openings, -1.0, false)
	for one: Opening in openings:
		var left := one.at - one.wide * 0.5
		var right := one.at + one.wide * 0.5
		_panel(line, from, left, 0.0, tall, thick, outer)
		_panel(line, left, right, one.tall, tall, thick, outer)
		_panel(line, left, right, 0.0, one.sill, thick, outer)
		from = right
		var hole := line * Transform3D(Basis(), Vector3(one.at, (one.sill + one.tall) * 0.5, 0.0))
		if one.hole == Hole.WINDOW:
			var pane := Vector2(one.wide, one.tall - one.sill)
			_solid(hole, Vector3(pane.x, pane.y, 0.1)) # Glass stops people.
			_map.windows.add_clear_window(transform * hole, pane, wear, _beams() if kit == null or kit.frame == BuildStyle.Frame.WOOD else kit.frame_color)
		else:
			_frame_doorway(line, one, thick)
	_panel(line, from, length * 0.5, 0.0, tall, thick, outer)
	_sides_here.clear()


## Notes down one side of a wall if it is plastered. `turned` is -1 when looking at it from behind.
func _describe_side(frame: Transform3D, plan: Vector2, made_of: Array, openings: Array, turned: float, outdoors: bool) -> void:
	if made_of[1] != PaintKit.Surface.PLASTER:
		return
	var side := _fit.add_side(frame, plan)
	if side == null:
		return
	_sides_here.append(side)
	for one: Opening in openings:
		var middle := Vector3(plan.x * 0.5 + one.at * turned, (one.sill + one.tall) * 0.5, 0.0)
		_fit.add_thing(frame * Transform3D(Basis(), middle), Vector3(one.wide, one.tall - one.sill, 0.1))
		if outdoors and one.hole == Hole.WINDOW:
			side.sills.append(Rect2(middle.x - one.wide * 0.5, one.sill, one.wide, 0.0))


func _panel(line: Transform3D, from: float, to: float, low: float, high: float, thick: float, outer: Array) -> void:
	if to - from < 0.01 or high - low < 0.01:
		return
	var middle := Vector3((from + to) * 0.5, (low + high) * 0.5, 0.0)
	var plan := Vector3(to - from, high - low, thick)
	var inner := _inside()
	if outer.is_empty():
		_add(line * Transform3D(Basis(), middle), plan, inner[0], inner[1], 1, true, line)
	else:
		var half := Vector3(plan.x, plan.y, thick * 0.5)
		_add(line * Transform3D(Basis(), middle + Vector3.BACK * thick * 0.25), half, outer[0], outer[1], 1, false, line)
		if _parts != null and outer[1] == PaintKit.Surface.METAL:
			_parts.clad(line, from, to, low, high, thick)
		_add(line * Transform3D(Basis(), middle - Vector3.BACK * thick * 0.25), half, inner[0], inner[1], 1, true, line)
	_solid(line * Transform3D(Basis(), middle), plan)


func _frame_doorway(line: Transform3D, one: Opening, thick: float) -> void:
	var clean := _parts != null and kit.frame == BuildStyle.Frame.SMOOTH and thick == THICK
	for end: float in [-1.0, 1.0]:
		_put(line, Vector3(one.at + end * (one.wide * 0.5 - 0.03), one.tall * 0.5, 0.0), Vector3(0.12, one.tall, thick + 0.1), _beams(), PaintKit.Surface.WOOD, 1, not clean)
	_put(line, Vector3(one.at, one.tall, 0.0), Vector3(one.wide + 0.24, 0.16, thick + 0.12), _beams(), PaintKit.Surface.WOOD, 0, not clean)
	if one.hole == Hole.DOOR:
		var leaf := MapDoor.new()
		leaf.transform = line * Transform3D(Basis(), Vector3(one.at - one.wide * 0.5 + 0.03, 0.02, 0.0))
		if kit != null and thick == THICK:
			leaf.skin = kit.door
			leaf.rust = kit.rust * 0.7
		leaf.build(Vector2(one.wide - 0.08, one.tall - 0.1), door_color if leaf.skin != "" else _wood_like(door_color, 0.37), one.is_open, _random)
		add_child(leaf)
		doors.append(leaf)


## Beams, corner stones, shutters and lintels on the outside of a wall.
func _dress_wall(line: Transform3D, length: float, tall: float, openings: Array, level: int, side: Wall) -> void:
	var face := THICK * 0.5
	var is_end := side == Wall.LEFT or side == Wall.RIGHT
	var reach := length * 0.5 + (THICK if is_end else 0.0) # Wall walls stand between the other two.
	for one: Opening in openings:
		if one.hole != Hole.WINDOW:
			continue
		if _parts != null:
			_parts.dress_window(line, one, level)
		if kit != null and kit.hood != "":
			pass
		elif _is_stone(level):
			_put(line, Vector3(one.at, one.tall + 0.17, face), Vector3(one.wide + 0.5, 0.26, 0.1), stone_color.lightened(0.12), PaintKit.Surface.STONE, -1, false)
		else:
			_put(line, Vector3(one.at, one.tall + 0.13, face), Vector3(one.wide + 0.4, 0.16, 0.12), _beams(), PaintKit.Surface.WOOD, 0, false)
		if style != Style.STONE and style != Style.ADOBE and (kit == null or kit.shutters) and _random.randf() < 0.75:
			for end: float in [-1.0, 1.0]:
				var hinge := one.at + end * (one.wide * 0.75 + 0.1)
				if _is_free(openings, hinge, one.wide * 0.25, one) and absf(hinge) + one.wide * 0.25 < reach - 0.15:
					_boards(line, Vector3(hinge, (one.sill + one.tall) * 0.5, face + 0.05), Vector3(one.wide * 0.48, one.tall - one.sill, 0.05), _wood_like(door_color, 0.37), 1, 0, false)
	if _is_stone(level) and (kit == null or kit.frame != BuildStyle.Frame.SMOOTH):
		var up := 0.2
		var row := 0
		while up < tall - 0.1:
			for end: float in [-1.0, 1.0]:
				var wide := 0.55 if (row % 2 == 0) == is_end else 0.32
				_put(line, Vector3(end * (reach - wide * 0.5 + 0.03), up, face), Vector3(wide, 0.34, 0.08), stone_color.lightened(_random.randf_range(0.04, 0.16)), PaintKit.Surface.STONE, -1, false)
			up += 0.38
			row += 1
	elif style == Style.ADOBE:
		var logs := int(length / 1.1)
		for index in logs:
			if not is_end:
				_put(line, Vector3(((index + 0.5) / logs - 0.5) * length, tall - 0.3, face + 0.18), Vector3(0.15, 0.15, 0.4), _beams(), PaintKit.Surface.WOOD, 2, false)
	else:
		_dress_with_beams(line, length, reach, tall, openings, style == Style.TIMBER)


func _dress_with_beams(line: Transform3D, length: float, reach: float, tall: float, openings: Array, is_frame: bool) -> void:
	var face := THICK * 0.5 + 0.02
	for end: float in [-1.0, 1.0]:
		_put(line, Vector3(end * (reach - 0.08), tall * 0.5, face), Vector3(0.2, tall, 0.1), _beams(), PaintKit.Surface.WOOD, 1, false)
	for up: float in [0.09, tall - 0.1]:
		if up > 0.2 or _is_free(openings, 0.0, reach, null, true):
			_put(line, Vector3(0.0, up, face), Vector3(reach * 2.0, 0.2, 0.09), _beams(), PaintKit.Surface.WOOD, 0, false)
	if not is_frame:
		return
	var bays := maxi(roundi(length / 1.35), 1)
	var bay := length / bays
	for index in range(1, bays):
		var x: float = -length * 0.5 + index * bay
		if _is_free(openings, x, 0.12):
			_put(line, Vector3(x, tall * 0.5, face), Vector3(0.15, tall - 0.3, 0.08), _beams(), PaintKit.Surface.WOOD, 1, false)
	for index in [0, bays - 1]: # A leaning brace in each end bay.
		var x: float = -length * 0.5 + (index + 0.5) * bay
		if bays > 1 and _is_free(openings, x, bay * 0.5):
			var lean := atan2(bay - 0.15, tall - 0.4) * (1.0 if index == 0 else -1.0)
			_put(line * Transform3D(Basis(), Vector3(x, tall * 0.5, face - 0.01)) * Transform3D(Basis(Vector3.BACK, -lean), Vector3.ZERO), Vector3.ZERO,
					Vector3(0.13, Vector2(bay - 0.15, tall - 0.4).length(), 0.07), _beams(), PaintKit.Surface.WOOD, 1, false)


## Whether nothing opens within `half` metres of x along a wall.
func _is_free(openings: Array, x: float, half: float, but: Opening = null, doors_only: bool = false) -> bool:
	for one: Opening in openings:
		if one != but and not (doors_only and one.hole == Hole.WINDOW) and absf(one.at - x) < half + one.wide * 0.5 + 0.08:
			return false
	return true


## The floor of a level above the ground, the beams under it, and rails around its stairs.
func _lay_floor(level: int) -> void:
	var is_top := level == levels.size() - 1
	var is_terrace := is_top and roof == Roof.FLAT
	var plan := _plan(level) - Vector2.ONE * 0.04
	var whole := Rect2(plan * -0.5, plan)
	var holes := _holes_in(level)
	var up := levels[level]
	var stone := style == Style.STONE or style == Style.ADOBE
	_is_attic = is_top and roof == Roof.GABLE
	for piece in _cut(whole, holes):
		var middle := piece.get_center()
		var top_color := stone_color.darkened(0.05) if is_terrace else _wood_like(floor_color, 0.61)
		_add(Transform3D(Basis(), Vector3(middle.x, up - 0.04, middle.y)), Vector3(piece.size.x, 0.08, piece.size.y), top_color,
				PaintKit.Surface.FLAGSTONES if is_terrace else PaintKit.Surface.PLANKS, 0, not is_terrace)
		_add(Transform3D(Basis(), Vector3(middle.x, up - 0.18, middle.y)), Vector3(piece.size.x, SLAB - 0.08, piece.size.y),
				inner_color.darkened(0.12) if stone else floor_color.darkened(0.25), PaintKit.Surface.PLANKS, 2, true)
		_solid(Transform3D(Basis(), Vector3(middle.x, up - SLAB * 0.5, middle.y)), Vector3(piece.size.x, SLAB, piece.size.y))
	_is_attic = false
	# Beams run the short way, stopping at any hole.
	var below := _plan(level - 1) - Vector2.ONE * THICK * 2.0
	var along := 0 if below.x >= below.y else 1
	var count := int(below[along] / 1.25)
	for index in count:
		var beam := Rect2(below * -0.5, below)
		beam.position[along] = ((index + 0.5) / count - 0.5) * below[along] - 0.09
		beam.size[along] = 0.18
		for piece in _cut(beam, holes):
			var middle := piece.get_center()
			_add(Transform3D(Basis(), Vector3(middle.x, up - SLAB - 0.08, middle.y)), Vector3(piece.size.x, 0.18, piece.size.y), _beams(),
					PaintKit.Surface.WOOD, 2 if along == 0 else 0, true)
	for stairs in _stairs:
		if stairs.has("level") and stairs.level == level - 1:
			_rail_hole(stairs, plan * 0.5 - Vector2.ONE * THICK, up)


## Whatever is left of a rectangle once some others are cut out of it.
static func _cut(whole: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var pieces: Array[Rect2] = [whole]
	for hole in holes:
		var next: Array[Rect2] = []
		for piece in pieces:
			var gone := piece.intersection(hole)
			if not gone.has_area():
				next.append(piece)
				continue
			for part: Rect2 in [
					Rect2(piece.position, Vector2(piece.size.x, gone.position.y - piece.position.y)),
					Rect2(Vector2(piece.position.x, gone.end.y), Vector2(piece.size.x, piece.end.y - gone.end.y)),
					Rect2(Vector2(piece.position.x, gone.position.y), Vector2(gone.position.x - piece.position.x, gone.size.y)),
					Rect2(Vector2(gone.end.x, gone.position.y), Vector2(piece.end.x - gone.end.x, gone.size.y))]:
				if part.size.x > 0.01 and part.size.y > 0.01:
					next.append(part)
		pieces = next
	return pieces


## Railing on three sides of a stairwell, leaving out sides that run along a wall.
func _rail_hole(stairs: Dictionary, inner: Vector2, up: float) -> void:
	var hole := _stair_hole(stairs)
	var way: Vector2 = stairs.way
	var middle := hole.get_center()
	var half := hole.size * 0.5
	for out: Vector2 in [Vector2(way.y, way.x), -Vector2(way.y, way.x), -way]:
		var edge := middle + out * half
		if (absf(edge.x) > inner.x - 0.35 and out.x * edge.x > 0.0) or (absf(edge.y) > inner.y - 0.35 and out.y * edge.y > 0.0):
			continue
		var run := Vector2(out.y, out.x).abs() * half
		edge += out * 0.05
		_rail(Vector3(edge.x - run.x, up, edge.y - run.y), Vector3(edge.x + run.x, up, edge.y + run.y))


func _rail(from: Vector3, to: Vector3, solid: bool = true, dry: bool = true) -> void:
	if _parts != null and not dry and kit.frame == BuildStyle.Frame.IRON:
		_parts.rail(from, to)
		if solid:
			var way := (to - from).normalized()
			_solid(Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)).orthonormalized(), (from + to) * 0.5 + Vector3.UP * 0.52), Vector3(from.distance_to(to), 1.04, 0.08))
		return
	var length := from.distance_to(to)
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length() < 0.2:
		return
	var turn := Basis(flat.normalized(), Vector3.UP, flat.normalized().cross(Vector3.UP))
	var tilt := turn * Basis(Vector3.BACK, atan2(to.y - from.y, flat.length()))
	_add(Transform3D(tilt, (from + to) * 0.5 + Vector3.UP * 0.98), Vector3(length + 0.08, 0.07, 0.1), _beams(), PaintKit.Surface.WOOD, 0, dry, Transform3D(turn))
	var count := maxi(roundi(flat.length() / 0.24), 1)
	for index in count + 1:
		var post := index == 0 or index == count or index % 5 == 0
		var wide := 0.1 if post else 0.04
		_add(Transform3D(turn, from.lerp(to, index / float(count)) + Vector3.UP * 0.48), Vector3(wide, 0.96, wide), _beams(), PaintKit.Surface.WOOD, 1, dry)
	if solid:
		_solid(Transform3D(tilt, (from + to) * 0.5 + Vector3.UP * 0.52), Vector3(length, 1.04, 0.08))


func _build_stairs(stairs: Dictionary) -> void:
	var level: int = stairs.level
	if level < 0 or level + 1 >= levels.size():
		push_error("%s: stairs from level %d lead nowhere; add another story first" % [name, level])
		return
	var up := levels[level]
	var rise := levels[level + 1] - up
	var run := _stair_run(stairs)
	var wide: float = stairs.wide
	var way := Vector3(stairs.way.x, 0.0, stairs.way.y)
	var foot := Vector3(stairs.foot.x, up, stairs.foot.y)
	var room := _plan(level) * 0.5 - Vector2.ONE * (THICK - 0.02)
	var end: Vector2 = stairs.foot + stairs.way * run
	var side := Vector2(stairs.way.y, stairs.way.x).abs() * wide * 0.5
	for corner: Vector2 in [stairs.foot - side, stairs.foot + side, end - side, end + side]:
		if absf(corner.x) > room.x or absf(corner.y) > room.y:
			push_error("%s: stairs on level %d run into a wall. They need %.1f m, ending at (%.1f, %.1f)" % [name, level, run, end.x, end.y])
			break
	for landing: Vector2 in [end + stairs.way * 0.8, stairs.foot - stairs.way * 0.8]:
		if absf(landing.x) > room.x or absf(landing.y) > room.y:
			push_error("%s: no room to step on or off the stairs from level %d. They run from (%.1f, %.1f) to (%.1f, %.1f); leave 0.8 m before the walls" % [
					name, level, stairs.foot.x, stairs.foot.y, end.x, end.y])
	var line := Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), foot)
	var count := roundi(rise / STEP)
	var tread := run / count
	var stone := style == Style.STONE
	for step in count:
		var top := (step + 1) * rise / count
		if stone:
			_put(line, Vector3(0.0, top - 0.17, -(step + 0.5) * tread), Vector3(wide, 0.34, tread + 0.02), stone_color.lightened(_random.randf() * 0.08), PaintKit.Surface.STONE, -1)
		else:
			_put(line, Vector3(0.0, top - 0.025, -(step + 0.5) * tread), Vector3(wide, 0.05, tread + 0.05), _wood_like(floor_color, 0.61).lightened(_random.randf() * 0.08), PaintKit.Surface.WOOD, 0)
			_put(line, Vector3(0.0, top - 0.11, -(step + 0.06) * tread), Vector3(wide - 0.06, 0.16, 0.025), floor_color.darkened(0.25), PaintKit.Surface.WOOD, 0)
	var lean := atan2(rise, run)
	for edge: float in [-1.0, 1.0]:
		var board := line * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(edge * (wide * 0.5 - 0.01), rise * 0.5 - 0.1, -run * 0.5))
		_put(board, Vector3.ZERO, Vector3(0.06, 0.3, Vector2(rise, run).length() - 0.2), _beams(), PaintKit.Surface.WOOD, 2)
		# A handrail on the open side only.
		var beside: Vector2 = stairs.foot + stairs.way * run * 0.5 + Vector2(line.basis.x.x, line.basis.x.z) * edge * (wide * 0.5 + 0.35)
		if absf(beside.x) < room.x and absf(beside.y) < room.y:
			var stop: float = (_stair_hole(stairs).get_center() - stairs.foot).dot(stairs.way) / run
			stop = 1.0 - (1.0 - stop) * 2.0 # Above that, the stairwell has its own railing.
			_rail(line * Vector3(edge * (wide * 0.5 - 0.05), 0.0, 0.0), line * Vector3(edge * (wide * 0.5 - 0.05), rise * stop, -run * stop), false)
	_solid_ramp(line * Vector3(0.0, 0.0, tread * 0.5), line * Vector3(0.0, rise, -run + tread * 0.5), wide)
	climbs.append(PackedVector3Array([transform * (foot - way * 0.5), transform * (foot + way * (run + 0.45) + Vector3.UP * rise)]))


func _build_inner_wall(wall: Dictionary) -> void:
	var level: int = wall.level
	var from: Vector2 = wall.from
	var to: Vector2 = wall.to
	var way := (to - from).normalized()
	var along := Vector3(way.x, 0.0, way.y)
	var line := Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3((from.x + to.x) * 0.5, levels[level], (from.y + to.y) * 0.5))
	var tall := levels[level + 1] - levels[level] - SLAB + 0.02
	_check_openings(wall.openings, from.distance_to(to), tall + SLAB, level)
	_raise_wall(line, from.distance_to(to), tall, 0.16, wall.openings, [])


func _build_balcony(balcony: Dictionary) -> void:
	var line := _wall_line(balcony.side, balcony.level) * Transform3D(Basis(), Vector3(balcony.at, 0.0, THICK * 0.5))
	var wide: float = balcony.wide
	var deep: float = balcony.deep
	_put(line, Vector3(0.0, -0.05, deep * 0.5), Vector3(wide, 0.1, deep), floor_color, PaintKit.Surface.PLANKS, 0, false)
	_solid(line * Transform3D(Basis(), Vector3(0.0, -0.1, deep * 0.5 - 0.05)), Vector3(wide, 0.2, deep + 0.1))
	for end: float in [-1.0, 1.0]:
		var x := end * (wide * 0.5 - 0.12)
		_put(line, Vector3(x, -0.18, deep * 0.5), Vector3(0.16, 0.18, deep), _beams(), PaintKit.Surface.WOOD, 2, false)
		var brace := line * Transform3D(Basis(Vector3.RIGHT, -PI * 0.25), Vector3(x, -0.62, deep * 0.32))
		_put(brace, Vector3.ZERO, Vector3(0.12, 0.12, deep * 0.95), _beams(), PaintKit.Surface.WOOD, 2, false)
		_rail(line * Vector3(end * (wide * 0.5 - 0.06), 0.0, 0.05), line * Vector3(end * (wide * 0.5 - 0.06), 0.0, deep - 0.06), true, false)
	_rail(line * Vector3(-wide * 0.5 + 0.06, 0.0, deep - 0.06), line * Vector3(wide * 0.5 - 0.06, 0.0, deep - 0.06), true, false)


func _build_gable() -> void:
	var level := levels.size() - 1
	var plan := _plan(level)
	var span := _span(level)
	var length := plan.x if _ridge_along_x(level) else plan.y
	var top := levels[level]
	var frame := Transform3D(Basis() if _ridge_along_x(level) else Basis(Vector3.UP, PI * 0.5), Vector3.UP * top) # The ridge runs along X.
	var rise := span * 0.5 * pitch
	var lean := atan(pitch)
	var over := 0.45
	var slope := (span * 0.5 + over) / cos(lean)
	# How far the roof hangs over at each end: not at all over a neighbor. `long` is its whole length and `off` its middle.
	var left := 0.0 if Wall.LEFT in joined or Wall.BACK in joined else 1.0
	var right := 0.0 if Wall.RIGHT in joined or Wall.FRONT in joined else 1.0
	if not _ridge_along_x(level): # Seen along the ridge, the back is at the right.
		left = 0.0 if Wall.FRONT in joined else 1.0
		right = 0.0 if Wall.BACK in joined else 1.0
	var hang := over * (left + right)
	var off := (right - left) * over * 0.4
	var outer := _outside(maxi(level - 1, 1))
	var inner := _inside()
	_is_attic = true
	for end: float in [-1.0, 1.0]:
		_prism(frame, end * (length * 0.5 - THICK * 0.25), THICK * 0.5, span, rise, outer[0], outer[1], false)
		_prism(frame, end * (length * 0.5 - THICK * 0.75), THICK * 0.5, span, rise, inner[0], inner[1], true)
		var wall := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for x: float in [length * 0.5, length * 0.5 - THICK]:
			points.append_array([frame * Vector3(end * x, 0.0, -span * 0.5), frame * Vector3(end * x, 0.0, span * 0.5), frame * Vector3(end * x, rise, 0.0)])
		wall.points = points
		PaintKit.add_shape(_body, wall)
	for half: float in [-1.0, 1.0]:
		# Z runs down the slope from the ridge, Y out of the roof.
		var turn := frame.basis * Basis(Vector3.UP, 0.0 if half > 0.0 else PI) * Basis(Vector3.RIGHT, lean)
		var ridge := frame * Vector3(0.0, rise, 0.0)
		var sheet := Transform3D(turn, ridge)
		_put(sheet, Vector3(off * half, 0.03, slope * 0.5), Vector3(length + hang * 0.8, 0.06, slope), _beams().lightened(0.05), PaintKit.Surface.PLANKS, 0)
		_put(frame, Vector3(0.0, 0.09, half * (span * 0.5 - THICK * 0.8)), Vector3(length - 0.1, 0.22, THICK * 0.4), _beams(), PaintKit.Surface.WOOD, 0) # Closes the eaves.
		_solid(sheet * Transform3D(Basis(), Vector3(off * half, 0.12, slope * 0.5)), Vector3(length + hang * 0.8, 0.24, slope))
		var rafters := int(length / 1.3)
		for index in rafters:
			_put(sheet, Vector3(((index + 0.5) / rafters - 0.5) * (length - THICK * 2.0), -0.05, slope * 0.5 - 0.1), Vector3(0.12, 0.14, slope - 0.5), _beams(), PaintKit.Surface.WOOD, 2)
		_shingle(sheet * Transform3D(Basis(), Vector3(off * half, 0.0, 0.0)), length + hang * 0.9, slope)
		for end: float in [-1.0, 1.0]: # Boards along the gable's edge.
			if (left if end * half < 0.0 else right) == 0.0:
				continue
			_put(sheet, Vector3(end * (length * 0.5 + over * 0.82), 0.04, slope * 0.5), Vector3(0.08, 0.24, slope), _beams(), PaintKit.Surface.WOOD, 2, false)
	_is_attic = false
	if _parts != null:
		_parts.ridge(frame, off - (length + hang * 0.9) * 0.5, off + (length + hang * 0.9) * 0.5, rise + 0.17)
		return
	_put(frame, Vector3(off, rise + 0.2, 0.0), Vector3(length + hang * 0.95, 0.14, 0.26), roof_color.darkened(0.2), PaintKit.Surface.WOOD, 0, false)


## A wing's roof runs from its own gable to the house. Against a taller wall it simply stops. Where the eaves are equally
## high it runs on up the other roof until the two meet, and each row of shingles ends in the valley between them.
func _build_wing_roof() -> void:
	var level := levels.size() - 1
	var span := size.x
	var length := size.y
	var frame := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.UP * levels[level]) # X runs toward the house.
	var house_top: float = part_of.levels[-1]
	var side := _side_of_house()
	var is_gable_end := (side == Wall.LEFT or side == Wall.RIGHT) == part_of._ridge_along_x(part_of.levels.size() - 1)
	var meets := absf(house_top - levels[level]) < 0.4 and not is_gable_end and part_of.roof == Roof.GABLE
	var steep := pitch
	if not meets and house_top > levels[level] + 0.5: # It must fit under the eaves of the house.
		steep = minf(pitch, (house_top - levels[level] - 0.35) / (span * 0.5))
	var rise := span * 0.5 * steep
	if meets and rise > part_of._span(part_of.levels.size() - 1) * 0.5 * part_of.pitch + 0.05:
		push_error("%s is wider than the roof of its house can take; make it narrower" % name)
	if is_gable_end and absf(house_top - levels[level]) < 0.4 and rise > part_of._span(part_of.levels.size() - 1) * 0.5 * part_of.pitch - 0.2:
		push_error("%s has a roof as high as its house; make it narrower" % name)
	var into := rise / part_of.pitch if meets else 0.0
	var wall_at := length * 0.5 - THICK
	var over := 0.45
	var lean := atan(steep)
	var slope := (span * 0.5 + over) / cos(lean)
	var front := -length * 0.5
	var outer := _outside(maxi(level - 1, 1))
	var inner := _inside()
	_is_attic = true
	_prism(frame, front + THICK * 0.25, THICK * 0.5, span, rise, outer[0], outer[1], false)
	_prism(frame, front + THICK * 0.75, THICK * 0.5, span, rise, inner[0], inner[1], true)
	for half: float in [-1.0, 1.0]:
		var turn := frame.basis * Basis(Vector3.UP, 0.0 if half > 0.0 else PI) * Basis(Vector3.RIGHT, lean)
		var sheet := Transform3D(turn, frame * Vector3(0.0, rise, 0.0))
		var from := front - over * 0.8
		_put(sheet, Vector3((from + wall_at) * 0.5 * half, 0.03, slope * 0.5), Vector3(wall_at - from, 0.06, slope), _beams().lightened(0.05), PaintKit.Surface.PLANKS, 0)
		_solid(sheet * Transform3D(Basis(), Vector3((from + wall_at) * 0.5 * half, 0.12, slope * 0.5)), Vector3(wall_at - from, 0.24, slope))
		_put(frame, Vector3((front + wall_at) * 0.5, 0.09, half * (span * 0.5 - THICK * 0.8)), Vector3(wall_at - front, 0.22, THICK * 0.4), _beams(), PaintKit.Surface.WOOD, 0)
		for strip in (8 if into > 0.0 else 0): # Shorter and shorter toward the point where the ridge meets the other roof.
			var down := slope * (1.0 - strip / 8.0) * (rise / (rise + over * steep))
			_put(sheet, Vector3((wall_at + into * (strip + 0.5) / 8.0) * half, 0.03, down * 0.5), Vector3(into / 8.0 + 0.01, 0.06, down), _beams().lightened(0.05), PaintKit.Surface.PLANKS, 0)
		var to := wall_at + into
		from = front - over * 0.9
		_shingle(sheet * Transform3D(Basis(), Vector3((from + to) * 0.5 * half, 0.0, 0.0)), to - from, slope, (wall_at - (from + to) * 0.5) * half, into * half)
		_put(sheet, Vector3((front - over * 0.82) * half, 0.04, slope * 0.5), Vector3(0.08, 0.24, slope), _beams(), PaintKit.Surface.WOOD, 2, false)
	_is_attic = false
	var end := wall_at + into
	var start := front - over * 0.95
	if _parts != null:
		_parts.ridge(frame, start, end, rise + 0.17)
		return
	_put(frame, Vector3((start + end) * 0.5, rise + 0.2, 0.0), Vector3(end - start, 0.14, 0.26), roof_color.darkened(0.2), PaintKit.Surface.WOOD, 0, false)


## Which wall of the house a wing stands at.
func _side_of_house() -> Wall:
	var out := part_of.transform.basis.inverse() * transform.basis.z
	if absf(out.x) > absf(out.z):
		return Wall.RIGHT if out.x > 0.0 else Wall.LEFT
	return Wall.FRONT if out.z > 0.0 else Wall.BACK


func _build_lean_to(shed: Dictionary) -> void:
	var line := _wall_line(shed.side, 0) * Transform3D(Basis(), Vector3(shed.at, 0.0, THICK * 0.5))
	var wide: float = shed.wide
	var deep: float = shed.deep
	var tall: float = shed.tall
	if tall > levels[-1] - 0.35:
		push_error("%s: a lean-to %.1f m tall does not fit under its eaves" % [name, tall])
	var fall := 0.32
	var lean := atan(fall)
	var land := _map.terrain
	var foot_at := func(x: float, z: float) -> float:
		var there := transform * line * Vector3(x, 0.0, z)
		return land.height_at(there.x, there.z) - position.y
	for index in maxi(roundi(wide / 2.4), 1) + 1:
		var x := lerpf(-wide * 0.5 + 0.08, wide * 0.5 - 0.08, index / float(maxi(roundi(wide / 2.4), 1)))
		var foot: float = foot_at.call(x, deep - 0.1) - 0.3
		var top := tall - fall * deep - 0.12
		_put(line, Vector3(x, (foot + top) * 0.5, deep - 0.1), Vector3(0.14, top - foot, 0.14), _beams(), PaintKit.Surface.WOOD, 1, false)
		_solid(line * Transform3D(Basis(), Vector3(x, (foot + top) * 0.5, deep - 0.1)), Vector3(0.15, top - foot, 0.15))
	_put(line, Vector3(0.0, tall - fall * deep - 0.08, deep - 0.1), Vector3(wide + 0.1, 0.16, 0.14), _beams(), PaintKit.Surface.WOOD, 0, false)
	_put(line, Vector3(0.0, tall - 0.14, 0.06), Vector3(wide + 0.1, 0.16, 0.12), _beams(), PaintKit.Surface.WOOD, 0, false)
	var slope := (deep + 0.35) / cos(lean)
	var sheet := line * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0.0, tall, 0.0))
	_put(sheet, Vector3(0.0, 0.0, slope * 0.5), Vector3(wide + 0.35, 0.05, slope), _beams().lightened(0.05), PaintKit.Surface.PLANKS, 0, false)
	for index in int(wide / 0.9) + 1:
		_put(sheet, Vector3((index / float(int(wide / 0.9)) - 0.5) * (wide - 0.1), -0.08, slope * 0.5), Vector3(0.09, 0.12, slope - 0.1), _beams(), PaintKit.Surface.WOOD, 2, false)
	_shingle(sheet * Transform3D(Basis(), Vector3(0.0, -0.03, 0.0)), wide + 0.45, slope)
	_solid(sheet * Transform3D(Basis(), Vector3(0.0, 0.05, slope * 0.5)), Vector3(wide + 0.35, 0.2, slope))
	if not shed.closed:
		return
	var wood := _wood_like(floor_color, 0.23)
	for end: float in [-1.0, 1.0]: # Upright boards of no very equal width, cut to the slope.
		var z := 0.02
		while z < deep - 0.1:
			var board := minf(_random.randf_range(0.17, 0.27), deep - 0.05 - z)
			var foot: float = foot_at.call(end * wide * 0.5, z) - 0.05
			var top := tall - fall * (z + board) - 0.05
			_put(line, Vector3(end * (wide * 0.5 - 0.02), (foot + top) * 0.5, z + board * 0.5), Vector3(0.035, top - foot, board - 0.012), wood, PaintKit.Surface.WOOD, 1, false)
			z += board
		_solid(line * Transform3D(Basis(), Vector3(end * (wide * 0.5 - 0.02), 0.6, deep * 0.5)), Vector3(0.1, 2.6, deep))
	var x := -wide * 0.5
	while x < -0.05: # Half of the front.
		var board := minf(_random.randf_range(0.17, 0.27), -x)
		var foot: float = foot_at.call(x, deep) - 0.05
		var top := tall - fall * deep - 0.16
		_put(line, Vector3(x + board * 0.5, (foot + top) * 0.5, deep - 0.02), Vector3(board - 0.012, top - foot, 0.035), wood, PaintKit.Surface.WOOD, 1, false)
		x += board
	_solid(line * Transform3D(Basis(), Vector3(-wide * 0.25, 0.6, deep - 0.02)), Vector3(wide * 0.5, 2.6, 0.1))


func _build_landing(landing: Dictionary) -> void:
	var line := _wall_line(landing.side, landing.level) * Transform3D(Basis(), Vector3(landing.at, 0.0, THICK * 0.5))
	var wide: float = landing.wide
	var ground_at := func(out: float) -> float: # Above or below that floor.
		var there := transform * line * Vector3(0.0, 0.0, out)
		return _map.terrain.height_at(there.x, there.z) - (transform * line).origin.y
	var long := 0.8
	while long < 9.0 and float(ground_at.call(long)) < -0.55:
		long += 0.2
	if long >= 9.0:
		push_error("%s: no hill within 9 m behind level %d for a landing" % [name, landing.level])
		return
	var end := long + 1.3
	var rise: float = ground_at.call(end)
	_boards(line, Vector3(0.0, -0.045, long * 0.5), Vector3(wide, 0.07, long), floor_color.lerp(MapPier.WOOD, 0.6), 0, 2, false)
	_solid(line * Transform3D(Basis(), Vector3(0.0, -0.11, long * 0.5)), Vector3(wide, 0.22, long))
	var tilt := line * Transform3D(Basis(Vector3.RIGHT, -atan2(rise, end - long)), Vector3(0.0, rise * 0.5 - 0.02, (long + end) * 0.5))
	var run := Vector2(rise, end - long).length()
	_boards(tilt, Vector3.ZERO, Vector3(wide, 0.07, run), floor_color.lerp(MapPier.WOOD, 0.6), 0, 2, false)
	_solid(tilt * Transform3D(Basis(), Vector3(0.0, -0.08, 0.0)), Vector3(wide, 0.22, run + 0.1))
	for side: float in [-1.0, 1.0]:
		_put(line, Vector3(side * (wide * 0.5 - 0.1), -0.17, long * 0.5), Vector3(0.13, 0.2, long), _beams(), PaintKit.Surface.WOOD, 2, false)
		_rail(line * Vector3(side * (wide * 0.5 - 0.05), 0.0, 0.05), line * Vector3(side * (wide * 0.5 - 0.05), 0.0, long), true, false)
	for step in ceili(end):
		var spot := transform * line * Vector3(0.0, 0.0, step)
		_map.terrain.keep_clear(Vector2(spot.x, spot.z), 3.0, 1.0)
	_map.ways.append(PackedVector3Array([transform * (line * Vector3(0.0, rise + 0.05, end + 0.2)), transform * (line * Vector3(0.0, 0.1, 0.7))]))


## Overlapping rows of shingles, each a little different. Beyond `valley` along the ridge, rows end sooner and sooner over
## `into` metres, where a wing meets another roof.
func _shingle(sheet: Transform3D, length: float, slope: float, valley: float = 0.0, into: float = 0.0) -> void:
	if _parts != null:
		_parts.cover_roof(sheet, length, slope, valley, into, _is_attic)
		return
	var rows := ceili(slope / 0.38)
	for row in rows:
		var down := (row + 0.5) * slope / rows
		var x := -length * 0.5
		var first := true
		while x < length * 0.5 - 0.02:
			var wide := minf(_random.randf_range(0.4, 0.75) * (0.5 if first and row % 2 == 1 else 1.0), length * 0.5 - x)
			first = false
			if into != 0.0 and down / slope > 1.12 - maxf((x + wide * 0.5 - valley) / into, 0.12):
				x += wide
				continue
			var tilt := Basis(Vector3.RIGHT, -0.07 + _random.randf_range(-0.012, 0.012))
			_put(sheet * Transform3D(tilt, Vector3(x + wide * 0.5, 0.1, down)), Vector3.ZERO, Vector3(wide - 0.015, 0.045, slope / rows + 0.12),
					roof_color.lightened(_random.randf_range(0.0, 0.14)).darkened(_random.randf_range(0.0, 0.16)), PaintKit.Surface.WOOD, 2, false)
			x += wide


## A three-cornered slab standing across the ridge at x.
func _prism(frame: Transform3D, x: float, thick: float, span: float, rise: float, color: Color, surface: PaintKit.Surface, dry: bool) -> void:
	var tool := _tool(_look(surface, 1, dry))
	tool.set_color(color.srgb_to_linear())
	if surface == PaintKit.Surface.PLASTER:
		var turn := Basis(Vector3.UP, PI * 0.5 * signf(x))
		var side := _fit.add_side(frame * Transform3D(turn, Vector3(x + thick * 0.5 * signf(x), 0.0, span * 0.5 * signf(x))), Vector2(span, rise))
		if side != null:
			_sides_here.append(side)
	var a: Array[Vector3] = []
	var b: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-span * 0.5, 0.0), Vector2(0.0, rise), Vector2(span * 0.5, 0.0)]:
		a.append(frame * Vector3(x - thick * 0.5, corner.y, corner.x))
		b.append(frame * Vector3(x + thick * 0.5, corner.y, corner.x))
	if _parts != null and not dry and surface == PaintKit.Surface.METAL:
		var way := signf(x)
		_parts.clad_gable(frame * Vector3(x + thick * 0.5 * way, 0.0, 0.0), frame.basis.x * way, span, rise)
	if _strips != null and not dry: # The wall below goes on into the gable, so no edge lies open there.
		_strips.add(frame * Transform3D(Basis(), Vector3(x, 0.1, 0.0)), Vector3(thick, 0.3, span), color, EdgeStrips.COVER)
	_face(tool, [a[0], a[1], a[2]], -frame.basis.x)
	_face(tool, [b[0], b[1], b[2]], frame.basis.x)
	_sides_here.clear()


## One flat face, wound so that it is seen from the side `out` points to.
func _face(tool: SurfaceTool, points: Array, out: Vector3) -> void:
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(out) > 0.0:
		points.reverse()
	tool.set_normal(out)
	for point: Vector3 in points:
		if not _sides_here.is_empty():
			tool.set_uv(_place_on_side(point, out))
		tool.add_vertex(point)


func _place_on_side(point: Vector3, out: Vector3) -> Vector2:
	for side in _sides_here:
		if side.frame.basis.z.dot(out) > 0.9 and absf((side.frame.affine_inverse() * point).z) < 0.02:
			return _fit.uv_of(side, point)
	return _fit.blank()


## A low wall around a terrace, notched on stone buildings.
func _build_parapet() -> void:
	var level := levels.size() - 1
	var outer := _outside(maxi(level - 1, 0))
	for side: Wall in Wall.values():
		var line := _wall_line(side, level)
		var length := _wall_length(side, level)
		_panel(line, -length * 0.5, length * 0.5, 0.0, 0.62 if _has_notches() else 0.95, THICK, outer)
		_solid(line * Transform3D(Basis(), Vector3(0.0, 0.6, 0.0)), Vector3(length, 1.2, THICK))
		if not _has_notches() and _parts != null:
			_parts.cope(line, length + (THICK * 2.0 if side >= Wall.LEFT else 0.0), 0.95)
		if _has_notches():
			var count := maxi(roundi(length / 1.3), 2)
			for index in count:
				var x := ((index + 0.5) / count - 0.5) * length
				_put(line, Vector3(x, 0.88, 0.0), Vector3(length / count * 0.55, 0.52, THICK), wall_color.lightened(_random.randf() * 0.08), masonry, -1, false)
			_put(line, Vector3(0.0, 0.02, THICK * 0.5 + 0.04), Vector3(length + (THICK * 2.0 if side >= Wall.LEFT else 0.1), 0.2, 0.14), wall_color.lightened(0.1), PaintKit.Surface.STONE, -1, false)


func _has_notches() -> bool:
	return style == Style.STONE and (kit == null or kit.battlements)


## How high the roof is above a place on the plan.
func _roof_over(at: Vector2) -> float:
	var level := levels.size() - 1
	if roof == Roof.FLAT:
		return levels[-1]
	var across := absf(at.y if _ridge_along_x(level) else at.x)
	return levels[-1] + maxf(_span(level) * 0.5 - across, 0.0) * pitch


func _build_chimneys() -> void:
	var peak := levels[-1] + (_span(levels.size() - 1) * 0.5 * pitch if roof == Roof.GABLE else 1.0) + 0.9
	for one in _stairs:
		if not one.has("chimney"):
			continue
		var stack: Rect2 = one.chimney
		var middle := stack.get_center()
		var indoors := levels[-1]
		_add(Transform3D(Basis(), Vector3(middle.x, indoors * 0.5, middle.y)), Vector3(stack.size.x, indoors, stack.size.y), chimney_color, chimney, -1, true)
		if _parts != null and kit.iron_stacks:
			var out := _roof_over(middle) + 0.05
			_add(Transform3D(Basis(), Vector3(middle.x, (indoors + out - 0.1) * 0.5, middle.y)), Vector3(stack.size.x, maxf(out - 0.1 - indoors, 0.02), stack.size.y), chimney_color, chimney, -1, true)
			_parts.stack(middle, out, peak)
			_solid(Transform3D(Basis(), Vector3(middle.x, out * 0.5, middle.y)), Vector3(stack.size.x, out, stack.size.y))
			continue
		if _parts != null and kit.chimney_pots:
			_parts.pots(middle, stack.size, peak + 0.08)
		_add(Transform3D(Basis(), Vector3(middle.x, (indoors + peak) * 0.5, middle.y)), Vector3(stack.size.x, peak - indoors, stack.size.y), chimney_color, chimney)
		_add(Transform3D(Basis(), Vector3(middle.x, peak, middle.y)), Vector3(stack.size.x + 0.2, 0.16, stack.size.y + 0.2), stone_color.lightened(0.05), PaintKit.Surface.STONE)
		_solid(Transform3D(Basis(), Vector3(middle.x, peak * 0.5, middle.y)), Vector3(stack.size.x, peak, stack.size.y))


# --- Pieces. Everything in one material is drawn as one mesh ---

func _put(line: Transform3D, at: Vector3, plan: Vector3, color: Color, surface: PaintKit.Surface, grain: int, dry: bool = true) -> void:
	if _parts != null and not dry and surface == PaintKit.Surface.WOOD and grain >= 0 and kit.frame != BuildStyle.Frame.WOOD:
		_parts.beam(line, at, plan, grain)
		return
	_add(line * Transform3D(Basis(), at), plan, color, surface, grain, dry, line)


## `grain` is the axis of `line` that boards and beams run along: 0, 1 or 2, or -1 for none.
## `dry` things are indoors, so rain and snow leave them alone.
func _add(place: Transform3D, plan: Vector3, color: Color, surface: PaintKit.Surface, grain: int = -1, dry: bool = false, line: Transform3D = Transform3D.IDENTITY) -> void:
	if surface != PaintKit.Surface.PLASTER:
		_fit.add_thing(place, plan)
	if _strips != null and not dry:
		_strips.add(place, plan, color, surface)
	if surface == PaintKit.Surface.WOOD:
		var beams := _tool(_look(surface, -1, dry))
		Timber.add(beams, place, plan, color, grain)
		return
	if grain >= 0: # Which of the building's own directions that is.
		var along := line.basis[grain].abs()
		grain = along.max_axis_index()
	if surface == PaintKit.Surface.STONE or surface == PaintKit.Surface.EARTH or surface == PaintKit.Surface.CLOTH:
		grain = -1
	elif surface >= PaintKit.Surface.PLASTER:
		grain = PaintKit.Grain.Y # Rows of brick and stone lie level and turn with the building.
	var tool := _tool(_look(surface, grain, dry))
	tool.set_color(color.srgb_to_linear())
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = 1.0
			var b := Vector3.ZERO
			b[(axis + 2) % 3] = side # Keeps every side facing outward.
			tool.set_normal(place.basis * out)
			for corner: Vector3 in [out - a - b, out + a + b, out + a - b, out - a - b, out - a + b, out + a + b]:
				var point := place * (corner * plan * 0.5)
				if surface == PaintKit.Surface.PLASTER:
					tool.set_uv(_place_on_side(point, place.basis * out))
				tool.add_vertex(point)


## A flat thing made of boards. They run along `grain` and lie side by side along `across`.
func _boards(line: Transform3D, at: Vector3, plan: Vector3, color: Color, grain: int, across: int, dry: bool = true) -> void:
	Timber.add_boards(_tool(_look(PaintKit.Surface.WOOD, -1, dry)), line * Transform3D(Basis(), at), plan, color, grain, across)


## The kind of wood this house was framed with. Painted beams stay painted.
func _beams() -> Color:
	return _wood_like(beam_color, 0.0)


func _wood_like(color: Color, other: float) -> Color:
	return Timber.kind(color, Timber.number_at(Vector3(position.x, 0.0, position.z).round() * 0.13) + other)


func _look(surface: PaintKit.Surface, grain: int, dry: bool) -> Material:
	var shelter := 0.0 if not dry else (2.0 if _is_attic else 1.0)
	var key := "%d %d %d %d" % [surface, grain, shelter, _weave if surface == PaintKit.Surface.CLOTH else 0]
	if not _looks.has(key):
		var look := PaintKit.paint(Color.WHITE, surface, grain as PaintKit.Grain)
		if surface == PaintKit.Surface.PLASTER and crumble > 0.0 and not dry:
			look = PaintKit.old_plaster(Color.WHITE, crumble, PaintKit.Surface.BRICK, bare_color)
		look.set_shader_parameter(&"mortar_color", mortar_color)
		if surface == PaintKit.Surface.PLASTER:
			look.set_shader_parameter(&"plaster_wear", clampf((0.4 if dry else 0.75) * wear, 0.0, 1.0))
		if surface == PaintKit.Surface.CLOTH:
			look = PaintKit.fabric(Color.WHITE, _weave, grain as PaintKit.Grain)
		if surface == PaintKit.Surface.STONE: # Only corner stones, lintels and steps: too small for deep veins.
			look.set_shader_parameter(&"surface_depth", 0.45)
		if WALL_RELIEF.has(surface):
			look.set_shader_parameter(&"relief_scale", WALL_RELIEF[surface])
		if dry:
			look.set_shader_parameter(&"sheltered", shelter)
		_looks[key] = look
	return _looks[key]


func _tool(look: Material) -> SurfaceTool:
	if not _tools.has(look):
		_tools[look] = SurfaceTool.new()
		_tools[look].begin(Mesh.PRIMITIVE_TRIANGLES)
		if (look as ShaderMaterial).get_shader_parameter(&"surface_kind") == PaintKit.Surface.WOOD:
			Timber.prepare(_tools[look])
	return _tools[look]


func _solid(place: Transform3D, plan: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = plan
	PaintKit.add_shape(_body, shape, place)


## A smooth slope from `low` to `high`, so feet glide up steps.
func _solid_ramp(low: Vector3, high: Vector3, wide: float) -> void:
	var up := high - low
	var flat := Vector3(up.x, 0.0, up.z).normalized()
	var turn := Basis(flat.cross(Vector3.UP), Vector3.UP, -flat) * Basis(Vector3.RIGHT, atan2(up.y, Vector2(up.x, up.z).length()))
	_solid(Transform3D(turn, (low + high) * 0.5 - turn.y * 0.1), Vector3(wide, 0.2, up.length()))
