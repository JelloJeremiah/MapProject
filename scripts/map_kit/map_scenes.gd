class_name MapScenes
extends Node3D
## Small scenes that each tell one thing: who lives here, what they were just doing, what went wrong. Put them where the
## story of a map needs them: `MapScenes.play(self, MapScenes.Scene.GRAVES, Vector2(12, 4), 90.0)` on the ground, or
## `MapScenes.indoors(house, MapScenes.Scene.LOOM, 0, Vector2(1, -1))` on a floor. `turn` 0 faces south, as for buildings.
## Each takes the space named beside it, in metres across and deep.

enum Scene {
	WOODCUTTING, ## 3 x 2.5. Somebody splits logs; the stack shows how far winter is.
	BROKEN_CART, ## 3.5 x 3. A wheel off, the load on the ground, and a man on his knees beside it.
	MENDING_NETS, ## 3 x 2.5
	BOAT_REPAIR, ## 3 x 4. A hull on trestles, half painted.
	SPILLED_MARKET, ## 4 x 3. A stall somebody left in a hurry.
	GRAVES, ## 4 x 3. Old stones, and one fresh mound with flowers.
	VIGIL, ## 2 x 2. Candles, flowers and one person who still comes.
	TOLL, ## 5 x 2. A barrier over a road, half raised, and the man who takes the money.
	FIRESIDE, ## 4 x 4. Two talk over a pot.
	QUARREL, ## 2 x 2. Two people, one with folded arms.
	DYE_VATS, ## 4 x 3. Vats of color, stained ground.
	FORGE, ## 2.6 x 2. Coals, anvil, water. Fits a lean-to 2.2 m deep.
	SOWING, ## 1 x 1. Somebody at work between garden beds.
	FIREWOOD, ## 2.4 x 0.8. For a lean-to or a wall.
	LOOM, ## 2 x 2. Half a cloth still on it.
	SUPPER, ## 2.4 x 2. A table laid for more people than are left.
	COUNTING, ## 2 x 1.6. A desk with stacks of coins, a scale and a locked chest.
	SICKBED, ## 2.4 x 2.4. A stool drawn up beside a bed.
	CROWDED, ## 3 x 2.6. Straw beds side by side on the floor.
	OVEN, ## 2.4 x 2. Baked loaves on a board.
	TAPROOM, ## 3.4 x 2.4. A bar with barrels, and somebody leaning on it.
}

## Scenes that suit any time and place. Where houses are whole models, all others give way to something of that street.
const ANYWHERE: Array[Scene] = [Scene.QUARREL, Scene.GRAVES, Scene.VIGIL, Scene.MENDING_NETS, Scene.BOAT_REPAIR]

const OAK := Color("7d5f42")
const PINE := Color("a98a62")
const IRON := Color("4a4b50")
const FLOWERS: Array[Color] = [Color("d8c25a"), Color("b9566a"), Color("e6e0d0"), Color("8a78b8")]

var kind: Scene

var _map: GameMap
var _house: MapBuilding
var _random := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _tools: Dictionary[String, SurfaceTool] = {}
var _looks: Dictionary[String, Material] = {}


## A scene in the open. Things stand on the ground, however it lies.
static func play(map: GameMap, scene: Scene, spot: Vector2, turn: float = 0.0) -> MapScenes:
	var made := MapScenes.new()
	made._map = map
	made.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), map.terrain.ground(spot))
	for x in range(-1, 2):
		for z in range(-1, 2):
			var there := made.transform * Vector3(x * 1.3, 0.0, z * 1.1)
			map.terrain.keep_clear(Vector2(there.x, there.z), 3.6, 0.9)
	if map.terrain.settlement != null:
		map.terrain.settlement.told.append(spot)
	map.add_child(made)
	if scene not in ANYWHERE and map.buildings != null and map.buildings.has_town(spot):
		MapStreets.something(map, spot, turn)
		return made
	made._arrange(scene)
	return made


## A scene on a floor of a building, in the building's own metres.
static func indoors(house: MapBuilding, scene: Scene, level: int, at: Vector2, turn: float = 0.0) -> MapScenes:
	var made := MapScenes.new()
	made._map = house._map
	made._house = house
	made.transform = house.spot_on(level, at, turn)
	house._map.add_child(made)
	if house is ModelHouse: # It has its own furniture.
		return made
	made._arrange(scene)
	return made


## Puts one at a place given by `spot_beside`, such as under a lean-to.
static func beside(map: GameMap, scene: Scene, place: Transform3D) -> MapScenes:
	return play(map, scene, Vector2(place.origin.x, place.origin.z), rad_to_deg(place.basis.get_euler().y))


func _arrange(scene: Scene) -> void:
	kind = scene
	name = "%s%d" % [(Scene.keys()[scene] as String).to_pascal_case(), get_index()]
	add_to_group(&"map_scenes")
	_random.seed = _map.map_seed + scene * 101 + roundi(position.x * 7.0 + position.z * 13.0)
	_body.set_meta(&"footing", "wood")
	call("_" + (Scene.keys()[scene] as String).to_lower())
	for key in _tools:
		PaintKit.add_mesh(self, _tools[key].commit(), _looks[key])
	_tools.clear()
	add_child(_body)


# --- What scenes are made of. Places are in the scene's own metres, z toward its front ---

func _at(x: float, z: float, turn: float = 0.0, up: float = 0.0) -> Transform3D:
	var y := 0.0
	if _house == null:
		var there := transform * Vector3(x, 0.0, z)
		y = _map.terrain.height_at(there.x, there.z) - position.y
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, y + up, z))


func _prop(model: String, place: Transform3D, tints: Dictionary[String, Color] = {}) -> void:
	PropKit.stand(self, "harbor", model, place, tints, _body)


func _tool(key: String, look: Callable) -> SurfaceTool:
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
		_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		_looks[key] = look.call()
		if key == "wood":
			Timber.prepare(_tools[key])
	return _tools[key]


func _wood() -> SurfaceTool:
	return _tool("wood", func() -> Material: return PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))


func _beam(place: Transform3D, size: Vector3, color: Color = OAK) -> void:
	Timber.add(_wood(), place, size, color)


func _pole(from: Vector3, to: Vector3, thick: float, color: Color = OAK, sides: int = 8) -> void:
	Timber.add_pole(_wood(), from, to, thick, color, sides)


func _block(place: Transform3D, size: Vector3, color: Color, surface: PaintKit.Surface = PaintKit.Surface.STONE) -> void:
	MapLinks._block(_tool("s%d" % surface, func() -> Material: return PaintKit.paint(Color.WHITE, surface)), place, size, color)


func _iron(place: Transform3D, size: Vector3, color: Color = IRON) -> void:
	MapLinks._block(_tool("iron" + color.to_html(), func() -> Material: return PaintKit.metal(color, 0.25)), place, size, Color.WHITE)


func _fabric(place: Transform3D, size: Vector3, color: Color, weave := PaintKit.Fabric.WOOL) -> void:
	MapLinks._block(_tool("f%d" % weave, func() -> Material: return PaintKit.fabric(Color.WHITE, weave)), place, size, color)


## A smooth round thing: a loaf, a mound, a pot.
func _round(place: Transform3D, size: Vector3, look: Material) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 8
	PaintKit.add_mesh(self, ball, look, place * Transform3D(Basis.from_scale(size), Vector3.ZERO))


func _solid(place: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	PaintKit.add_shape(_body, shape, place)


func _person(doing: StringName, place: Transform3D, outfit: CharacterModel.Outfit = CharacterModel.Outfit.BROWN, holds: Node3D = null) -> void:
	var somebody := Bystander.new()
	somebody.doing = doing
	somebody.outfit = outfit
	somebody.tool_held = holds
	somebody.transform = place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) # Characters face -Z, scenes +Z.
	add_child(somebody)


func _table(place: Transform3D, long: float, deep: float = 0.8, high: float = 0.76) -> void:
	Timber.add_boards(_wood(), place * Transform3D(Basis(), Vector3.UP * high), Vector3(long, 0.06, deep), PINE, 0, 2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_beam(place * Transform3D(Basis(), Vector3(x * (long * 0.5 - 0.1), high * 0.5, z * (deep * 0.5 - 0.09))), Vector3(0.08, high, 0.08))
	_solid(place * Transform3D(Basis(), Vector3.UP * high * 0.5), Vector3(long, high, deep))


## Candles are for looks: they glow, but light nothing, because a map may have only so many lights.
func _candle(place: Transform3D, tall: float = 0.14) -> void:
	var wax := CylinderMesh.new()
	wax.top_radius = 0.022
	wax.bottom_radius = 0.028
	wax.height = tall
	PaintKit.add_mesh(self, wax, PaintKit.paint(Color("e8dcc0")), place * Transform3D(Basis(), Vector3.UP * tall * 0.5))
	var flame := PaintKit.glowing(Color("ffc36a"), 2.2)
	flame.set_shader_parameter(&"glow_up_close", 0.6)
	_round(place * Transform3D(Basis(), Vector3.UP * (tall + 0.035)), Vector3(0.022, 0.06, 0.022), flame)


func _flowers(place: Transform3D, count: int, reach: float) -> void:
	for index in count:
		var plant := GraphicPlants.Plant.DAISY if index % 3 > 0 else GraphicPlants.Plant.BELLS
		var spot := place * Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.5, 0.8)),
				Vector3(_random.randf_range(-reach, reach), 0.0, _random.randf_range(-reach, reach)))
		PaintKit.add_mesh(self, GraphicPlants.shape(plant, _map.map_seed + index % 4), GraphicPlants.look(plant, Color("6d9a4c"), FLOWERS[index % FLOWERS.size()]), spot)


func _bowl(place: Transform3D, wide: float = 0.18, color: Color = Color("8f6a4a")) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = wide * 0.5
	mesh.bottom_radius = wide * 0.28
	mesh.height = 0.065
	PaintKit.add_mesh(self, mesh, PaintKit.paint(color, PaintKit.Surface.STONE), place * Transform3D(Basis(), Vector3.UP * 0.033))


## A handle with an iron head, to hold: an axe or a hammer.
func _held(long: float, head: Vector3) -> Node3D:
	var made := Node3D.new()
	var handle := PaintKit.paint(PINE, PaintKit.Surface.WOOD)
	PaintKit.add_mesh(made, Timber.pole(0.017, 0.02, long, 7), handle, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.08, long * 0.3)))
	var box := BoxMesh.new()
	box.size = head
	PaintKit.add_mesh(made, box, PaintKit.metal(Color("74767c"), 0.15), Transform3D(Basis(), Vector3(0.0, 0.08, long * 0.76)))
	return made


# --- Outdoors ---

func _woodcutting() -> void:
	_pole(_at(0.0, 0.5).origin + Vector3.DOWN * 0.1, _at(0.0, 0.5, 0.0, 0.48).origin, 0.29, OAK, 12)
	_solid(_at(0.0, 0.5, 0.0, 0.24), Vector3(0.5, 0.5, 0.5))
	_stack(_at(0.0, -1.0), 2.6, 5)
	for index in 9:
		var place := _at(_random.randf_range(-1.2, 1.2), _random.randf_range(0.2, 1.4), _random.randf() * 360.0, 0.06)
		_beam(place, Vector3(_random.randf_range(0.3, 0.42), 0.1, 0.12), PINE)
	_person(&"TreeChopping", _at(0.85, 0.55, -90.0), CharacterModel.Outfit.GREEN, _held(0.75, Vector3(0.035, 0.19, 0.1)))


## Split logs, laid with their ends to the front.
func _stack(place: Transform3D, long: float, rows: int) -> void:
	for row in rows:
		var count := int(long / 0.2)
		for index in count:
			var x := (index + 0.5) / count * long - long * 0.5 + (0.1 if row % 2 == 1 else 0.0)
			if x > long * 0.5 or (row == rows - 1 and _random.randf() < 0.4):
				continue
			var from := place * Vector3(x, 0.1 + row * 0.165, -0.24 + _random.randf_range(-0.03, 0.03))
			_pole(from, from + place.basis.z * 0.48, _random.randf_range(0.078, 0.1), OAK if _random.randf() < 0.6 else PINE, 6)
	for end: float in [-1.0, 1.0]:
		_pole(place * Vector3(end * (long * 0.5 + 0.06), -0.2, 0.0), place * Vector3(end * (long * 0.5 + 0.08), rows * 0.17 + 0.2, 0.0), 0.05)
	_solid(place * Transform3D(Basis(), Vector3.UP * rows * 0.085), Vector3(long, rows * 0.17, 0.5))


func _firewood() -> void:
	_stack(_at(0.0, 0.0), 2.2, 7)
	_prop("basket", _at(1.45, 0.25))


func _broken_cart() -> void:
	var tilt := _at(0.0, 0.0, 14.0) * Transform3D(Basis(Vector3.BACK, 0.27), Vector3(0.0, -0.1, 0.0))
	_prop("handcart", tilt)
	_prop("crate", _at(1.25, 0.9, 32.0))
	_prop("barrel", _at(-1.2, 1.0) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.6), Vector3(0.0, 0.3, 0.0)))
	_prop("basket", _at(0.75, 1.5, 0.0, 0.1) * Transform3D(Basis(Vector3.BACK, 1.3), Vector3.ZERO))
	for index in 7: # What was in the basket.
		_round(_at(1.0 + _random.randf_range(0.0, 0.7), 1.5 + _random.randf_range(-0.4, 0.5), 0.0, 0.05), Vector3.ONE * 0.11, PaintKit.paint(Color("a8643a").lightened(_random.randf() * 0.2)))
	_person(&"Fixing_Kneeling", _at(-1.35, 0.1, 80.0), CharacterModel.Outfit.BROWN)


func _mending_nets() -> void:
	_prop("net_rack", _at(0.0, -0.7))
	_prop("stool", _at(0.2, 0.6))
	_prop("net_pile", _at(-0.9, 0.7, 40.0))
	_prop("basket", _at(1.0, 0.7))
	_person(&"Sitting_Idle", _at(0.2, 0.6, 170.0), CharacterModel.Outfit.DARK)


func _boat_repair() -> void:
	for z: float in [-1.1, 1.1]:
		_prop("bench", _at(0.0, z))
	_prop("rowboat", _at(0.0, 0.0, 0.0, 0.5), {"PAINT": Color("b99a4a")})
	_prop("oar", _at(1.2, 0.2, 8.0, 0.04))
	_bowl(_at(-1.1, 0.9), 0.3, Color("b99a4a"))
	for index in 3:
		_beam(_at(-1.4 + index * 0.03, -0.6, 4.0 * index, 0.03 + index * 0.05), Vector3(0.18, 0.04, 2.2), PINE)
	_person(&"Fixing_Kneeling", _at(1.15, -0.4, -90.0), CharacterModel.Outfit.GREEN)


func _spilled_market() -> void:
	_prop("stall", _at(0.0, -0.6))
	_prop("stool", _at(1.6, 0.2, 0.0, 0.16) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	_prop("crate", _at(-1.7, 0.3, 25.0))
	_prop("basket", _at(-0.6, 0.9, 0.0, 0.12) * Transform3D(Basis(Vector3.RIGHT, 1.35), Vector3.ZERO))
	for index in 14:
		_round(_at(-0.6 + _random.randfn() * 0.5, 1.2 + absf(_random.randfn()) * 0.4, 0.0, 0.05), Vector3.ONE * _random.randf_range(0.09, 0.13), PaintKit.paint([Color("a83c30"), Color("c98a3a"), Color("8a9a48")][index % 3]))


func _graves() -> void:
	for index in 5:
		var place := _at(-1.7 + (index % 3) * 1.15 + _random.randf_range(-0.12, 0.12), -1.0 + index / 3 * 1.7, _random.randf_range(-8.0, 8.0))
		var tall := _random.randf_range(0.6, 0.95)
		place = place * Transform3D(Basis.from_euler(Vector3(_random.randf_range(-0.14, 0.1), 0.0, _random.randf_range(-0.12, 0.12))), Vector3.ZERO)
		_block(place * Transform3D(Basis(), Vector3.UP * (tall * 0.5 - 0.12)), Vector3(0.5, tall, 0.13), Color("8d8a82").lightened(_random.randf() * 0.12))
		_block(place * Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3.UP * (tall - 0.13)), Vector3(0.352, 0.352, 0.128), Color("8d8a82").lightened(_random.randf() * 0.12))
		_solid(place * Transform3D(Basis(), Vector3.UP * tall * 0.5), Vector3(0.5, tall, 0.16))
	# The new one has only a wooden cross yet.
	_round(_at(1.5, 0.2, 0.0, 0.02), Vector3(0.95, 0.46, 2.0), PaintKit.paint(Color("5a4331"), PaintKit.Surface.EARTH))
	_beam(_at(1.5, -0.95, 0.0, 0.5), Vector3(0.09, 1.1, 0.06), PINE)
	_beam(_at(1.5, -0.93, 0.0, 0.72), Vector3(0.52, 0.09, 0.05), PINE)
	_flowers(_at(1.5, 0.3, 0.0, 0.18), 7, 0.3)


func _vigil() -> void:
	_block(_at(0.0, -0.5, 6.0, 0.18), Vector3(1.3, 0.42, 0.55), Color("8d8a82"))
	_solid(_at(0.0, -0.5, 6.0, 0.18), Vector3(1.3, 0.42, 0.55))
	for x: float in [-0.45, -0.3, 0.05, 0.38, 0.5]:
		_candle(_at(x, -0.5 + sin(x * 9.0) * 0.12, 0.0, 0.39), _random.randf_range(0.07, 0.17))
	_flowers(_at(0.0, 0.0), 8, 0.5)
	_person(&"Idle", _at(0.1, 0.95, 180.0), CharacterModel.Outfit.DARK)


func _toll() -> void:
	_beam(_at(-2.0, 0.0, 0.0, 0.55), Vector3(0.2, 1.3, 0.2))
	_solid(_at(-2.0, 0.0, 0.0, 0.55), Vector3(0.2, 1.3, 0.2))
	var hinge := _at(-2.0, 0.14, 0.0, 1.0)
	var way := Vector3(cos(0.95), sin(0.95), 0.0)
	for piece in 6: # Red and white, so carters see it in time.
		_pole(hinge.origin + way * (piece * 0.7 - 0.6), hinge.origin + way * ((piece + 1) * 0.7 - 0.6), 0.05, Color("a03c30") if piece % 2 == 0 else Color("ddd3bd"))
	_block(Transform3D(Basis(), hinge.origin - way * 0.7), Vector3(0.36, 0.34, 0.3), Color("8d8a82"))
	_table(_at(-3.3, 0.2, 90.0), 1.0, 0.6)
	_chest(_at(-3.3, 0.0, 90.0, 0.79), 0.42)
	_person(&"Idle_FoldArms", _at(-2.55, 0.9, 40.0), CharacterModel.Outfit.DARK)


func _fireside() -> void:
	_map.add_light(MapLights.Kind.CAMPFIRE, Vector2(position.x, position.z))
	_prop("cauldron", _at(0.0, 0.0))
	_prop("bench", _at(0.0, -1.5))
	_prop("stool", _at(1.45, 0.3))
	_person(&"Sitting_Talking", _at(-0.35, -1.5), CharacterModel.Outfit.BROWN)
	_person(&"Sitting_Idle", _at(1.45, 0.3, -90.0), CharacterModel.Outfit.GREEN)


func _quarrel() -> void:
	_person(&"Idle_Talking", _at(-0.6, 0.0, 90.0), CharacterModel.Outfit.GREEN)
	_person(&"Idle_FoldArms", _at(0.65, 0.05, -80.0), CharacterModel.Outfit.DARK)


func _dye_vats() -> void:
	var dyes: Array[Color] = [Color("3c5a86"), Color("9a3f36"), Color("c4963c")]
	for index in 3:
		var place := _at(-1.4 + index * 1.35, -0.3 + absf(index - 1.0) * 0.35)
		for stave in 16:
			var angle := stave * TAU / 16.0
			_beam(place * Transform3D(Basis(Vector3.UP, -angle + PI * 0.5), Vector3(cos(angle) * 0.5, 0.42, sin(angle) * 0.5)), Vector3(0.205, 0.9, 0.05), OAK)
		var dye := CylinderMesh.new()
		dye.top_radius = 0.48
		dye.bottom_radius = 0.48
		dye.height = 0.04
		PaintKit.add_mesh(self, dye, PaintKit.paint(dyes[index].darkened(0.15)), place * Transform3D(Basis(), Vector3.UP * 0.74))
		_pole(place * Vector3(0.1, 0.2, 0.1), place * Vector3(0.42, 1.45, 0.3), 0.022, PINE)
		_solid(place * Transform3D(Basis(), Vector3.UP * 0.43), Vector3(0.95, 0.9, 0.95))
		_map.terrain.keep_bare(Vector2((transform * place).origin.x, (transform * place).origin.z), 1.1)
	_fabric(_at(1.4, 1.1, 20.0, 0.12), Vector3(0.7, 0.2, 0.45), dyes[1], PaintKit.Fabric.LINEN)
	_person(&"Farm_Watering", _at(-0.75, 0.95, 160.0), CharacterModel.Outfit.BROWN)


func _forge() -> void:
	var stone := Color("7c766c")
	_block(_at(-0.6, -0.45, 0.0, 0.36), Vector3(1.15, 0.84, 0.85), stone, PaintKit.Surface.FIELDSTONE)
	_solid(_at(-0.6, -0.45, 0.0, 0.36), Vector3(1.15, 0.84, 0.85))
	var coals := PaintKit.glowing(Color("ff7a2c"), 1.8)
	coals.set_shader_parameter(&"glow_up_close", 0.5)
	_map.add_glow(_at(-0.6, -0.45, 0.0, 1.1).origin, Color("ff7a2c"), 6.0, 1.5)
	for index in 9:
		_round(_at(-0.6 + _random.randf_range(-0.36, 0.36), -0.45 + _random.randf_range(-0.24, 0.24), 0.0, 0.79), Vector3(0.17, 0.1, 0.15), coals if index % 2 == 0 else PaintKit.paint(Color("2a2625")))
	_pole(_at(0.6, 0.3).origin + Vector3.DOWN * 0.1, _at(0.6, 0.3, 0.0, 0.5).origin, 0.21, OAK, 10)
	_iron(_at(0.6, 0.3, 0.0, 0.56), Vector3(0.24, 0.12, 0.18))
	_iron(_at(0.6, 0.3, 0.0, 0.7), Vector3(0.58, 0.17, 0.17))
	_solid(_at(0.6, 0.3, 0.0, 0.4), Vector3(0.5, 0.8, 0.4))
	_prop("barrel", _at(1.3, -0.4))
	_person(&"Interact", _at(0.6, 0.98, 180.0), CharacterModel.Outfit.BROWN, _held(0.36, Vector3(0.075, 0.07, 0.15)))


func _sowing() -> void:
	_prop("basket", _at(0.6, 0.2))
	_person([&"Farm_PlantSeed", &"Farm_Harvest", &"Farm_Watering"][_random.randi() % 3], _at(0.0, 0.0), _random.randi() % 3)


# --- Indoors ---

func _loom() -> void:
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.35, 0.35]:
			_beam(_at(x, z, 0.0, 0.8), Vector3(0.09, 1.6, 0.09))
		for up: float in [0.3, 1.0, 1.55]:
			_beam(_at(x, 0.0, 0.0, up), Vector3(0.07, 0.08, 0.72))
	for z: float in [-0.35, 0.35]:
		_pole(_at(-0.78, z, 0.0, 0.95).origin, _at(0.78, z, 0.0, 0.95).origin, 0.05, PINE)
	_beam(_at(0.0, 0.0, 0.0, 1.52), Vector3(1.5, 0.09, 0.07))
	_beam(_at(0.0, 0.08, 0.0, 1.0), Vector3(1.4, 0.16, 0.03), PINE)
	_fabric(_at(0.0, 0.24, 0.0, 1.0), Vector3(1.2, 0.012, 0.28), Color("8a4a5a"))
	for index in 6: # Stripes already woven.
		_fabric(_at(0.0, 0.13 + index * 0.045, 0.0, 1.004), Vector3(1.2, 0.013, 0.016), Color("d9b768"))
	for thread in 40:
		_fabric(_at(-0.59 + thread * 0.03, -0.12, 0.0, 1.0), Vector3(0.006, 0.006, 0.45), Color("d8cdb6"), PaintKit.Fabric.LINEN)
	_prop("stool", _at(0.0, 0.85))
	for index in 5:
		_round(_at(1.1 + _random.randf_range(-0.15, 0.15), 0.3 + index * 0.13, 0.0, 0.09), Vector3.ONE * 0.18, PaintKit.fabric([Color("8a4a5a"), Color("d9b768"), Color("4f6f7a")][index % 3], PaintKit.Fabric.WOOL))
	_solid(_at(0.0, 0.0, 0.0, 0.8), Vector3(1.6, 1.6, 0.8))


func _supper() -> void:
	_table(_at(0.0, 0.0), 1.7)
	for index in 4:
		var x := -0.45 if index % 2 == 0 else 0.45
		var z := -0.24 if index < 2 else 0.24
		_bowl(_at(x, z, 0.0, 0.79))
		if index != 2:
			_prop("stool", _at(x, z * 3.0))
	_prop("stool", _at(-0.65, 0.95, 0.0, 0.16) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)) # Somebody rose in a hurry.
	_round(_at(0.05, 0.0, 0.0, 0.85), Vector3(0.3, 0.14, 0.19), PaintKit.paint(Color("a8743f")))
	_candle(_at(0.25, -0.05, 0.0, 0.79))


func _chest(place: Transform3D, long: float = 0.8) -> void:
	_beam(place * Transform3D(Basis(), Vector3.UP * long * 0.28), Vector3(long, long * 0.55, long * 0.56), OAK)
	for x: float in [-0.32, 0.32]:
		_iron(place * Transform3D(Basis(), Vector3(x * long, long * 0.285, 0.0)), Vector3(long * 0.08, long * 0.59, long * 0.59))
	_iron(place * Transform3D(Basis(), Vector3(0.0, long * 0.36, long * 0.29)), Vector3(long * 0.14, long * 0.17, 0.03), Color("a58a4c"))


func _counting() -> void:
	_table(_at(0.0, 0.0), 1.5, 0.7)
	for index in 9:
		var tall := _random.randi_range(2, 9) * 0.011
		var coins := CylinderMesh.new()
		coins.top_radius = 0.024
		coins.bottom_radius = 0.024
		coins.height = tall
		PaintKit.add_mesh(self, coins, PaintKit.metal(Color("c9a24c"), 0.0), _at(-0.45 + (index % 5) * 0.075, -0.08 + index / 5 * 0.08, 0.0, 0.79 + tall * 0.5))
	_fabric(_at(0.3, 0.05, 8.0, 0.8), Vector3(0.36, 0.02, 0.26), Color("e4d9bd"), PaintKit.Fabric.LINEN) # The book.
	_candle(_at(0.62, -0.15, 0.0, 0.79), 0.12)
	_prop("stool", _at(0.1, -0.7))
	_person(&"Sitting_Idle", _at(0.1, -0.7), CharacterModel.Outfit.DARK)
	_chest(_at(-0.95, -0.6, 20.0))
	_solid(_at(-0.95, -0.6, 20.0, 0.22), Vector3(0.8, 0.45, 0.45))


func _sickbed() -> void:
	_beam(_at(-0.4, 0.0, 0.0, 0.25), Vector3(1.0, 0.2, 2.0))
	_fabric(_at(-0.4, 0.0, 0.0, 0.42), Vector3(0.94, 0.16, 1.92), Color("d6cbb4"), PaintKit.Fabric.LINEN)
	_fabric(_at(-0.4, 0.25, 0.0, 0.5), Vector3(1.02, 0.1, 1.35), Color("5b5f58"))
	_fabric(_at(-0.4, -0.72, 0.0, 0.55), Vector3(0.6, 0.12, 0.34), Color("e6dfcd"), PaintKit.Fabric.LINEN)
	_solid(_at(-0.4, 0.0, 0.0, 0.3), Vector3(1.0, 0.6, 2.0))
	_prop("stool", _at(0.65, -0.35))
	_person(&"Sitting_Idle", _at(0.65, -0.35, -90.0), CharacterModel.Outfit.BROWN)
	_bowl(_at(0.35, 0.6), 0.28, Color("9a9a92"))


func _crowded() -> void:
	for index in 3:
		var place := _at(-1.0 + index * 1.0, _random.randf_range(-0.1, 0.1), _random.randf_range(-5.0, 5.0))
		_fabric(place * Transform3D(Basis(), Vector3.UP * 0.07), Vector3(0.8, 0.14, 1.8), Color("b59a5c"), PaintKit.Fabric.CANVAS)
		_fabric(place * Transform3D(Basis(Vector3.UP, 0.08), Vector3(0.02, 0.16, 0.3)), Vector3(0.82, 0.06, 1.1), [Color("6a4a3c"), Color("5a6350"), Color("76685a")][index])
		_fabric(place * Transform3D(Basis(), Vector3(0.0, 0.18, -0.7)), Vector3(0.45, 0.1, 0.26), Color("cfc3a6"), PaintKit.Fabric.LINEN)
	_prop("basket", _at(1.75, -0.6))


func _oven() -> void:
	_block(_at(0.0, -0.5, 0.0, 0.42), Vector3(1.6, 0.86, 1.0), Color("7c766c"), PaintKit.Surface.FIELDSTONE)
	_round(_at(0.0, -0.5, 0.0, 0.85), Vector3(1.45, 1.15, 0.98), PaintKit.paint(Color("b08a66"), PaintKit.Surface.CLAY))
	_solid(_at(0.0, -0.5, 0.0, 0.7), Vector3(1.6, 1.4, 1.0))
	var glow := PaintKit.glowing(Color("ff8a3c"), 1.4)
	glow.set_shader_parameter(&"glow_up_close", 0.5)
	_map.add_glow(_at(0.0, 0.45, 0.0, 0.9).origin, Color("ff8a3c"), 4.5, 1.2)
	_round(_at(0.0, -0.06, 0.0, 1.0), Vector3(0.44, 0.34, 0.14), glow)
	_table(_at(1.35, 0.35, 90.0), 1.3, 0.6)
	for index in 6:
		_round(_at(1.25 + (index % 2) * 0.24, -0.1 + index / 2 * 0.38, 0.0, 0.85), Vector3(0.21, 0.14, 0.3), PaintKit.paint(Color("a8743f").lightened(_random.randf() * 0.15)))
	_person(&"Interact", _at(0.0, 0.75, 180.0), CharacterModel.Outfit.BROWN)


func _taproom() -> void:
	_table(_at(0.0, 0.0), 2.6, 0.55, 1.02)
	Timber.add_boards(_wood(), _at(0.0, 0.22, 0.0, 0.52), Vector3(2.5, 0.95, 0.04), OAK, 1, 0)
	for x: float in [-0.9, 0.0, 0.9]:
		_prop("barrel", _at(x, -1.0))
	for x: float in [-0.8, -0.55, 0.35, 0.9]:
		_bowl(_at(x, _random.randf_range(-0.1, 0.12), 0.0, 1.05), 0.11)
	_candle(_at(0.1, 0.0, 0.0, 1.05))
	_person(&"Idle", _at(0.3, -0.52), CharacterModel.Outfit.BROWN)
	_person(&"Idle_Talking", _at(-0.6, 0.72, 160.0), CharacterModel.Outfit.GREEN)
