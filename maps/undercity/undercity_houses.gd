class_name UndercityHouses
extends UndercityBuildings
## Three houses with every floor open to visitors: a noodle bar with the cook's home upstairs, the
## Stacks (a tenement grown out of an old brick house) and a pawnshop with a lookout in its attic.
## Plans are the building kit's: x runs right and y toward the front, from the middle of the house.

const FRONT := MapBuilding.Wall.FRONT
const BACK := MapBuilding.Wall.BACK
const LEFT := MapBuilding.Wall.LEFT
const RIGHT := MapBuilding.Wall.RIGHT


func build(map: UndercityMap, scrap: ScrapBuilder) -> void:
	_map = map
	_scrap = scrap
	_random.seed = map.map_seed + 900
	_bring_props()
	_build_noodle_bar()
	_build_stacks()
	_build_pawnshop()


## Pieces of Quaternius' village pack, painted as scrap or old brick.
func _bring_props() -> void:
	var folder := "res://assets/quaternius/village/"
	var brick: Dictionary[String, Array] = {"Rock": [1.0, ScrapBuilder.DULL], "Brick": [0.85, ScrapBuilder.DULL]}
	var wood: Dictionary[String, Array] = {"Wear": [0.85, WOOD], "Wood": [1.0, WOOD]}
	var iron: Dictionary[String, Array] = {"Metal": [1.0, METAL]}
	_scrap.add_look("brick", PaintKit.paint(Color.WHITE, PaintKit.Surface.STONE))
	_scrap.model_prop("quoin", folder + "Corner_Exterior_Brick.gltf", 60.0, brick, "brick")
	_scrap.model_prop("brick_frame", folder + "DoorFrame_Flat_Brick.gltf", 60.0, brick, "brick")
	_scrap.model_prop("chimney", folder + "Prop_Chimney.gltf", 90.0, brick, "brick")
	_scrap.model_prop("rubble_1", folder + "Prop_Brick1.gltf", 36.0, brick, "brick")
	_scrap.model_prop("rubble_2", folder + "Prop_Brick3.gltf", 36.0, brick, "brick")
	_scrap.model_prop("fence", folder + "Prop_MetalFence_Ornament.gltf", 40.0, iron)
	_scrap.model_prop("grate", folder + "Prop_MetalFence_Simple.gltf", 40.0, iron)
	_scrap.model_prop("old_crate", folder + "Prop_Crate.gltf", 60.0, wood)
	_scrap.model_prop("wagon", folder + "Prop_Wagon.gltf", 90.0, wood)
	_scrap.model_prop("wood_awning", folder + "Roof_Wooden_2x1.gltf", 60.0, wood)
	_scrap.model_prop("shutters", folder + "WindowShutters_Wide_Flat_Open.gltf", 60.0, wood)


func _house(title: String, plot: String, style: MapBuilding.Style) -> ScrapHouse:
	var land: Rect2 = UndercityLand.PLOTS[plot]
	var turn := 90.0 if land.get_center().x < 0.0 else -90.0
	return _map.buildings.add(title, land.get_center(), turn, Vector2(land.size.y, land.size.x), style, ScrapHouse.new()) as ScrapHouse


## A bulb on the ceiling of one of the floors.
func _bulb_in(house: ScrapHouse, level: int, at: Vector2, energy: float = 1.4, drop: float = 0.45) -> void:
	var ceiling := house.levels[level + 1] - house.levels[level] - 0.34 if level < house.levels.size() - 1 else 2.6
	_bulb(house.spot_on(level, at), Vector3(0.0, ceiling, 0.0), drop, energy, 7.0)


# --- The noodle bar ---

func _build_noodle_bar() -> void:
	var bar := _house("NoodleBar", "noodles", MapBuilding.Style.WOOD)
	bar.roof = MapBuilding.Roof.FLAT
	bar.add_story([
		MapBuilding.gap(FRONT, -2.2, 3.6, 2.45), MapBuilding.door(FRONT, 2.6, 1.15, 2.2, true),
		MapBuilding.window(LEFT, 0.6, 1.4), MapBuilding.window(RIGHT, -0.8, 1.4)], 3.3)
	bar.add_story([
		MapBuilding.door(FRONT, -2.2), MapBuilding.window(FRONT, 2.8, 1.6), MapBuilding.window(RIGHT, -1.5, 1.2),
		MapBuilding.window(BACK, 2.6, 1.2)], 3.0)
	bar.add_stairs(0, Vector2(-0.6, -3.0), Vector2.RIGHT)
	bar.add_stairs(1, Vector2(-4.25, 2.6), Vector2.UP)
	bar.add_balcony(1, FRONT, -2.2, 4.2, 1.3)
	bar.add_graft(1, RIGHT, 2.0)
	bar.add_graft(1, LEFT, -1.0, Vector3(2.2, 1.9, 0.8))
	_board(bar.spot_on(0, Vector2.ZERO), "NOODLES", Vector3(-2.2, 2.98, 5.42))

	# Downstairs: a counter across the open front, stools before it and the kitchen behind.
	var counter := bar.spot_on(0, Vector2(-2.5, 1.3))
	_scrap.planks(counter * Transform3D(Basis(), Vector3(0.0, 0.52, 0.32)), 4.2, 1.0, Color("6a4a3c"), _random)
	_scrap.stuff = WOOD
	_scrap.box(counter * Transform3D(Basis(), Vector3(0.0, 1.05, 0.0)), Vector3(4.4, 0.08, 0.8), Color("8a6a48"))
	_scrap.stuff = METAL
	_scrap.wall(counter * Transform3D(Basis(), Vector3(0.0, 0.55, 0.0)), Vector3(4.3, 1.1, 0.75))
	for seat in 4:
		var stool := Vector3(-1.65 + seat * 1.1, 0.0, 0.98 + _random.randf_range(-0.06, 0.1))
		_scrap.pipe(counter * stool, counter * (stool + Vector3.UP * 0.66), 0.035, UndercityMap.DARK, 6)
		_scrap.pipe(counter * stool, counter * (stool + Vector3.UP * 0.03), 0.17, UndercityMap.DARK, 10)
		_scrap.pipe(counter * (stool + Vector3.UP * 0.66), counter * (stool + Vector3.UP * 0.73), 0.19, Color("8c3f34"), 12)
		_bowl(counter * Transform3D(Basis(), Vector3(stool.x, 1.09, 0.18)), seat != 2)
	for bottle in 5:
		var at := Vector3(1.72 + bottle % 3 * 0.12, 1.09, -0.2 + floorf(bottle / 3.0) * 0.13)
		_scrap.pipe(counter * at, counter * (at + Vector3.UP * 0.2), 0.035, [Color("7a3a30"), Color("5c6f4a"), Color("8c7c5c")][bottle % 3], 7)
	var stove := bar.spot_on(0, Vector2(-3.2, -3.05))
	_scrap.box(stove * Transform3D(Basis(), Vector3(0.0, 0.45, 0.0)), Vector3(2.4, 0.9, 0.85), UndercityMap.STEEL)
	_scrap.box(stove * Transform3D(Basis(), Vector3(0.0, 0.92, 0.0)), Vector3(2.5, 0.05, 0.92), UndercityMap.STEEL.lightened(0.25))
	_scrap.wall(stove * Transform3D(Basis(), Vector3(0.0, 0.47, 0.0)), Vector3(2.5, 0.95, 0.9))
	for pot in 3:
		var foot := Vector3(-0.8 + pot * 0.8, 0.95, 0.0)
		var size := [0.33, 0.27, 0.3][pot] as float
		_scrap.box(stove * Transform3D(Basis(), Vector3(foot.x, 0.55, 0.43)), Vector3(0.42, 0.12, 0.02), Color.WHITE, "bulb")
		_scrap.pipe(stove * foot, stove * (foot + Vector3.UP * 0.42), size, [UndercityMap.STEEL, UndercityMap.BRASS, UndercityMap.STEEL][pot], 14)
		_scrap.pipe(stove * (foot + Vector3.UP * 0.4), stove * (foot + Vector3.UP * 0.43), size + 0.03, UndercityMap.STEEL.lightened(0.3), 14)
	_map._steam(stove * Vector3(-0.8, 1.45, 0.0), 0.13)
	_map._steam(stove * Vector3(0.8, 1.45, 0.0), 0.13)
	_light(stove * Vector3(0.0, 0.7, 0.9), MapLights.FIRELIGHT, 1.2, 4.0, 0.1)
	# A hood over the pots, with a flue out through the back wall and up past the roof.
	_scrap.pipe(stove * Vector3(0.0, 2.05, 0.0), stove * Vector3(0.0, 2.6, 0.0), 0.95, UndercityMap.STEEL.darkened(0.1), 4, "paint", 0.2)
	_scrap.pipe(stove * Vector3(0.0, 2.55, 0.0), stove * Vector3(0.0, 2.55, -1.35), 0.16, UndercityMap.STEEL, 10)
	_scrap.pipe(stove * Vector3(0.0, 2.5, -1.3), stove * Vector3(0.0, 8.4, -1.3), 0.17, UndercityMap.PIPE_COLORS[0], 10)
	_scrap.pipe(stove * Vector3(0.0, 8.5, -1.3), stove * Vector3(0.0, 8.7, -1.3), 0.34, UndercityMap.DARK, 10, "paint", 0.03)
	_pots(bar.spot_on(0, Vector2(-2.6, 0.55)) * Transform3D(Basis(), Vector3(0.0, 2.5, 0.0)))
	_table(bar.spot_on(0, Vector2(3.6, 0.4), 20.0), 3)
	_scrap.put("old_crate", bar.spot_on(0, Vector2(-4.4, -1.2), 8.0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.75), Vector3.ZERO), _any(UndercityMap.BOARDS))
	_scrap.wall(bar.spot_on(0, Vector2(-4.4, -1.2)) * Transform3D(Basis(), Vector3.UP * 0.4), Vector3.ONE * 0.8)
	_bulb_in(bar, 0, Vector2(-2.3, 1.9), 1.7, 0.6)
	_bulb_in(bar, 0, Vector2(3.4, 0.6), 1.2)
	# Short curtains over the open front, as noodle bars have, and paper lanterns by the balcony.
	for strip in 4:
		var top := bar.spot_on(0, Vector2(-3.85 + strip * 0.84, 4.02)) * Transform3D(Basis(), Vector3.UP * 2.42)
		_scrap.cloth([top * Vector3.ZERO, top * Vector3(0.78, 0.0, 0.0), top * Vector3(0.76, -0.55, 0.05), top * Vector3(0.02, -0.58, 0.05)], 0.02, Color("7a3f38"))
	for side: float in [-1.0, 1.0]:
		var hook := bar.spot_on(0, Vector2(-2.2 + side * 1.95, 5.1)) * Transform3D(Basis(), Vector3.UP * 3.05)
		_scrap.pipe(hook * Vector3.ZERO, hook * Vector3(0.0, -0.4, 0.0), 0.01, UndercityMap.DARK, 4)
		for ring in 6: # Round, with dark caps.
			var a := ring * PI / 6.0
			var b := (ring + 1) * PI / 6.0
			_scrap.pipe(hook * Vector3(0.0, -0.57 + cos(a) * 0.17, 0.0), hook * Vector3(0.0, -0.57 + cos(b) * 0.17, 0.0), maxf(sin(a), 0.4) * 0.19, Color.WHITE, 16, "window", maxf(sin(b), 0.4) * 0.19)
		for cap: float in [-0.39, -0.77]:
			_scrap.pipe(hook * Vector3(0.0, cap, 0.0), hook * Vector3(0.0, cap + 0.03, 0.0), 0.085, UndercityMap.DARK, 12)
		_map._halo(hook * Vector3(0.0, -0.57, 0.0), UndercityMap.LAMP, 1.0, 0.07)

	# Upstairs: the cook's kitchen table and shelves, and a bedroom behind a wall.
	bar.add_inner_wall(1, Vector2(0.7, 3.68), Vector2(0.7, -0.9))
	bar.add_inner_wall(1, Vector2(0.62, -0.9), Vector2(4.93, -0.9), [MapBuilding.gap(FRONT, -1.2, 1.1, 2.1)])
	_table(bar.spot_on(1, Vector2(-1.2, 0.6), 35.0), 3)
	_shelves(bar.spot_on(1, Vector2(-1.6, -3.35)), 1.9)
	_rug(bar.spot_on(1, Vector2(-1.4, 2.4), 6.0) * Transform3D(Basis(), Vector3.UP * 0.02), Vector2(2.0, 1.3), Color("7a463c"))
	_bed(bar.spot_on(1, Vector2(4.1, 2.4), 180.0), UndercityMap.CLOTHS[1])
	_rug(bar.spot_on(1, Vector2(2.4, 1.3), -8.0) * Transform3D(Basis(), Vector3.UP * 0.02), Vector2(1.4, 1.9), Color("4f6070"))
	_scrap.put("old_crate", bar.spot_on(1, Vector2(1.4, 3.0), 12.0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.7), Vector3.ZERO), _any(UndercityMap.BOARDS))
	_bulb_in(bar, 1, Vector2(-1.4, 1.2))
	_bulb_in(bar, 1, Vector2(2.8, 1.2), 1.1)

	# The roof: washing, seedlings in crates and somewhere to sit.
	_washing(bar, 2, Vector2(-2.6, -3.2), Vector2(4.5, -3.0))
	for box in 3:
		_seedlings(bar.spot_on(2, Vector2(4.25, -1.2 + box * 1.25), 90.0))
	_table(bar.spot_on(2, Vector2(1.0, 1.9)), 3)
	_aerial(bar.spot_on(2, Vector2(-1.2, 3.4)))
	_string_of_bulbs(bar.spot_on(2, Vector2(-4.7, 3.7)) * Vector3(0.0, 2.6, 0.0), bar.spot_on(2, Vector2(4.7, 3.7)) * Vector3(0.0, 2.6, 0.0))
	for corner: Vector2 in [Vector2(-4.7, 3.7), Vector2(4.7, 3.7)]:
		_map._pole(bar.spot_on(2, corner) * Vector3.ZERO, bar.spot_on(2, corner) * Vector3(0.0, 2.7, 0.0))


func _bowl(place: Transform3D, full: bool) -> void:
	_scrap.pipe(place.origin, place * Vector3(0.0, 0.08, 0.0), 0.05, Color("b8b0a0"), 10, "paint", 0.11)
	if full:
		_scrap.pipe(place * Vector3(0.0, 0.078, 0.0), place * Vector3(0.0, 0.084, 0.0), 0.095, Color("c09a58"), 10)
	for stick: float in [0.0, 0.03]:
		_scrap.pipe(place * Vector3(0.05 + stick, 0.09, 0.14), place * Vector3(0.0 + stick, 0.1, -0.12), 0.006, Color("5c4838"), 4)


# --- The Stacks ---

func _build_stacks() -> void:
	var home := _house("Stacks", "stacks", MapBuilding.Style.TIMBER)
	home.roof = MapBuilding.Roof.FLAT
	home.boards = 0.25
	home.add_story([
		MapBuilding.door(FRONT, 0.0, 1.2, 2.2, true), MapBuilding.window(FRONT, -3.4, 1.4), MapBuilding.window(FRONT, 3.2, 1.4),
		MapBuilding.window(LEFT, 0.8, 1.2), MapBuilding.door(RIGHT, -1.6), MapBuilding.window(BACK, -2.6, 1.2)], 3.3)
	home.add_story([
		MapBuilding.window(FRONT, -3.2, 1.4), MapBuilding.window(FRONT, 1.4, 1.2), MapBuilding.window(LEFT, 1.4, 1.2),
		MapBuilding.window(BACK, -2.8, 1.0)], 3.0)
	home.add_story([
		MapBuilding.window(FRONT, -4.0, 1.1), MapBuilding.door(FRONT, 0.4), MapBuilding.window(FRONT, 3.6, 1.2),
		MapBuilding.window(LEFT, 1.0, 1.4), MapBuilding.window(BACK, 3.4, 1.0)], 3.0)
	home.add_stairs(0, Vector2(-4.2, -3.5), Vector2.RIGHT)
	home.add_stairs(1, Vector2(4.6, -1.8), Vector2.DOWN)
	home.add_stairs(2, Vector2(3.4, -3.9), Vector2.LEFT)
	home.add_balcony(2, FRONT, 0.4, 3.8, 1.2)
	home.add_graft(1, FRONT, 4.2, Vector3(1.7, 2.1, 0.9))
	home.add_graft(2, LEFT, -2.2, Vector3(2.0, 2.0, 1.1))
	home.add_graft(1, LEFT, -1.6, Vector3(1.5, 1.8, 0.8))
	home.add_graft(2, RIGHT, 1.4)
	home.add_graft(1, RIGHT, -1.2, Vector3(2.2, 2.0, 0.9))
	_board(home.spot_on(0, Vector2.ZERO), "STACKS", Vector3(0.0, 2.92, 4.95))

	# The ground floor belongs to everybody: a stove, washtubs and a long table.
	var stove := home.spot_on(0, Vector2(-4.5, 1.6))
	_drum_stove(stove, 11.6)
	_table(home.spot_on(0, Vector2(-2.6, 2.2), 15.0), 4)
	_rug(home.spot_on(0, Vector2(0.0, 2.6)) * Transform3D(Basis(), Vector3.UP * 0.02), Vector2(1.5, 2.2), Color("6e6a66"))
	for tub in 2:
		var place := home.spot_on(0, Vector2(2.2 + tub * 1.25, -3.6))
		_scrap.pipe(place * Vector3(0.0, 0.0, 0.0), place * Vector3(0.0, 0.62, 0.0), 0.46, UndercityMap.STEEL.lightened(0.15), 14, "paint", 0.54)
		_scrap.pipe(place * Vector3(0.0, 0.55, 0.0), place * Vector3(0.0, 0.625, 0.0), 0.49, Color("6f8088"), 14)
		_scrap.pipe(place * Vector3(0.0, 1.05, -0.55), place * Vector3(0.0, 1.05, -0.12), 0.03, UndercityMap.BRASS, 6)
		_scrap.wall(place * Transform3D(Basis(), Vector3.UP * 0.35), Vector3(1.0, 0.7, 1.0))
	_shelves(home.spot_on(0, Vector2(4.8, -0.7), -90.0), 1.7)
	_washing(home, 0, Vector2(1.4, -1.6), Vector2(4.9, -1.4), 2.35)
	_bulb_in(home, 0, Vector2(-1.8, 1.4), 1.6)
	_bulb_in(home, 0, Vector2(2.6, -2.2), 1.2)

	# Two one-room flats off a passage.
	home.add_inner_wall(1, Vector2(-5.4, -1.5), Vector2(3.7, -1.5), [MapBuilding.door(FRONT, -2.2, 1.0, 2.1, true), MapBuilding.door(FRONT, 2.4, 1.0, 2.1)])
	home.add_inner_wall(1, Vector2(-0.8, 4.4), Vector2(-0.8, -1.42))
	home.add_inner_wall(1, Vector2(3.7, 4.4), Vector2(3.7, -1.58))
	_bed(home.spot_on(1, Vector2(-4.7, 0.0)), UndercityMap.CLOTHS[0])
	_bed(home.spot_on(1, Vector2(-1.55, 3.2), 180.0), UndercityMap.CLOTHS[2])
	_table(home.spot_on(1, Vector2(-3.9, 3.0), 40.0), 2)
	_bed(home.spot_on(1, Vector2(0.0, 3.2), 180.0), UndercityMap.CLOTHS[3])
	_bench(home.spot_on(1, Vector2(3.1, 1.6), -90.0), 2.4, false)
	_rug(home.spot_on(1, Vector2(1.6, 1.2), 5.0) * Transform3D(Basis(), Vector3.UP * 0.02), Vector2(1.3, 1.9), Color("5f6a58"))
	_bulb_in(home, 1, Vector2(-2.8, 1.4), 1.3)
	_bulb_in(home, 1, Vector2(1.5, 1.2), 1.1)
	_bulb_in(home, 1, Vector2(2.4, -2.6), 0.9)

	# The top floor: one big family, with cloth hung between the beds.
	home.add_inner_wall(2, Vector2(-2.2, 4.6), Vector2(-2.2, -4.6), [MapBuilding.gap(FRONT, 0.6, 1.3, 2.2)])
	for bunk in 3:
		_bed(home.spot_on(2, Vector2(-4.9 + bunk * 0.0, -3.2 + bunk * 2.9), 90.0), UndercityMap.CLOTHS[bunk + 1])
	for curtain in 2:
		var top := home.spot_on(2, Vector2(-5.5, -1.75 + curtain * 2.9)) * Transform3D(Basis(), Vector3.UP * 2.1)
		_scrap.cable(top * Vector3.ZERO, top * Vector3(2.2, 0.0, 0.0), 0.02, UndercityMap.DARK, 0.01)
		_scrap.cloth([top * Vector3.ZERO, top * Vector3(1.9, -0.03, 0.0), top * Vector3(1.8, -1.7, 0.1), top * Vector3(0.05, -1.75, -0.05)], 0.02, UndercityMap.CLOTHS[curtain * 2])
	_table(home.spot_on(2, Vector2(1.2, 0.6)), 4)
	_shelves(home.spot_on(2, Vector2(-1.85, 3.2), 90.0), 1.8)
	_bench(home.spot_on(2, Vector2(3.4, 0.4), -90.0), 1.6, false)
	_bulb_in(home, 2, Vector2(1.2, 0.8), 1.5)
	_bulb_in(home, 2, Vector2(-3.8, 0.4), 1.0)

	# The roof: a water tank on legs, a pigeon loft and a view over the whole settlement.
	_water_tank(home.spot_on(3, Vector2(-3.9, -2.2)))
	_pigeon_loft(home.spot_on(3, Vector2(-4.4, 2.9), 90.0))
	_washing(home, 3, Vector2(0.4, 1.8), Vector2(5.1, 2.2))
	_seedlings(home.spot_on(3, Vector2(5.0, -0.4), 90.0))
	_seedlings(home.spot_on(3, Vector2(5.0, -1.9), 90.0))
	_aerial(home.spot_on(3, Vector2(4.8, 4.0)))
	_scrap.put("old_crate", home.spot_on(3, Vector2(-0.6, 3.6), 20.0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.6), Vector3.ZERO), _any(UndercityMap.BOARDS))
	_lamp_post(home.spot_on(3, Vector2(-1.6, 4.2)))
	# Pipes climbing the outside, and rubble the old house has shed.
	for pipe in 3:
		var foot := home.spot_on(0, Vector2(5.05 - pipe * 0.24, 5.12))
		_scrap.pipe(foot * Vector3(0.0, -0.6, 0.0), foot * Vector3(0.0, 8.9 - pipe * 2.6, 0.0), 0.1 - pipe * 0.02, UndercityMap.PIPE_COLORS[pipe], 9)
	for brick in 26:
		var spot := home.spot_on(0, Vector2(_random.randf_range(-5.4, 5.4), 4.9 + absf(_random.randfn(0.0, 0.5))))
		if absf((home.transform.affine_inverse() * spot.origin).x) > 1.3:
			var ground := _map.terrain.ground(Vector2(spot.origin.x, spot.origin.z))
			_scrap.put("rubble_%d" % (brick % 2 + 1), Transform3D(Basis(Vector3.UP, _random.randf() * TAU), ground + Vector3.UP * 0.07), home.brick_color)


# --- The pawnshop ---

func _build_pawnshop() -> void:
	var shop := _house("Pawnshop", "pawnshop", MapBuilding.Style.TIMBER)
	shop.boards = 0.6
	shop.brick_color = Color("6e6058")
	shop.stone_color = shop.brick_color
	shop.add_story([
		MapBuilding.window(FRONT, -1.6, 2.0, 1.4, 0.8), MapBuilding.door(FRONT, 1.9, 1.15, 2.2, true), MapBuilding.window(LEFT, 1.4, 1.0)], 3.3)
	shop.add_story([
		MapBuilding.window(FRONT, 1.5, 1.3), MapBuilding.window(LEFT, 0.2, 1.2), MapBuilding.window(BACK, 0.4, 1.0)], 3.0)
	shop.add_stairs(0, Vector2(2.8, 1.6), Vector2.UP)
	shop.add_stairs(1, Vector2(0.2, 2.6), Vector2.UP)
	shop.add_graft(1, RIGHT, -1.0, Vector3(2.0, 2.0, 0.9))
	shop.add_graft(1, LEFT, -2.6, Vector3(1.6, 1.9, 0.8))
	_board(shop.spot_on(0, Vector2.ZERO), "PAWN", Vector3(1.9, 2.86, 4.98))

	# The shop: goods behind old iron railings, and the buyer's counter.
	for piece in 3:
		var fence := shop.spot_on(0, Vector2(-2.55 + piece * 1.83, -1.1))
		_scrap.put("fence", fence * Transform3D(Basis.from_scale(Vector3(0.935, 0.93, 1.0)), Vector3.ZERO), Color("35353a"))
	_scrap.wall(shop.spot_on(0, Vector2(-0.75, -1.1)) * Transform3D(Basis(), Vector3.UP * 1.4), Vector3(5.5, 2.8, 0.12))
	_shelves(shop.spot_on(0, Vector2(-2.0, -3.85)), 2.8)
	_shelves(shop.spot_on(0, Vector2(-3.2, 2.0), 90.0), 2.2)
	_scrap.put("old_crate", shop.spot_on(0, Vector2(0.9, -3.4), 10.0), _any(UndercityMap.BOARDS))
	_scrap.put("old_crate", shop.spot_on(0, Vector2(0.95, -3.45), 30.0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.6), Vector3.UP * 1.06), _any(UndercityMap.BOARDS))
	_scrap.put("tire", shop.spot_on(0, Vector2(0.7, -2.3)), Color("38373c"))
	_bench(shop.spot_on(0, Vector2(-1.2, -0.3)), 2.6, false)
	_old_radio(shop.spot_on(0, Vector2(-1.9, -0.3), 12.0) * Transform3D(Basis(), Vector3.UP * 0.95))
	_clockwork(shop.spot_on(0, Vector2(-1.6, 3.75)))
	_bulb_in(shop, 0, Vector2(-1.2, 1.2), 1.5)
	_bulb_in(shop, 0, Vector2(-1.4, -2.4), 1.0)

	# Above it, where the owner lives among the best of the goods.
	_bed(shop.spot_on(1, Vector2(-2.8, -2.9)), UndercityMap.CLOTHS[4])
	_shelves(shop.spot_on(1, Vector2(-3.35, 2.6), 90.0), 2.2)
	_table(shop.spot_on(1, Vector2(2.4, 2.4), 10.0), 2)
	_rug(shop.spot_on(1, Vector2(-1.9, 0.4), 4.0) * Transform3D(Basis(), Vector3.UP * 0.02), Vector2(1.7, 2.4), Color("7a463c"))
	_drum_stove(shop.spot_on(1, Vector2(-3.1, -0.9)), 6.6)
	_bulb_in(shop, 1, Vector2(-1.8, 1.0), 1.3)

	# The attic, where somebody keeps watch on the street.
	_scrap.stuff = CLOTH
	_scrap.box(shop.spot_on(2, Vector2(1.5, 2.4), 6.0) * Transform3D(Basis(), Vector3.UP * 0.1), Vector3(0.95, 0.18, 1.95), Color("a89c84"))
	_scrap.stuff = METAL
	_scrap.put("old_crate", shop.spot_on(2, Vector2(-1.4, 3.4), 14.0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.7), Vector3.ZERO), _any(UndercityMap.BOARDS))
	_scrap.put("old_crate", shop.spot_on(2, Vector2(-1.5, -3.6), -8.0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.85), Vector3.ZERO), _any(UndercityMap.BOARDS))
	_scrap.put("drum", shop.spot_on(2, Vector2(1.6, -3.5)), _any(UndercityMap.RUST))
	_bulb_in(shop, 2, Vector2(0.0, 2.2), 1.2, 0.5)

	# A pushcart left at the corner, loaded with what nobody bought.
	var spot := Vector2(-7.4, 3.9)
	_map.terrain.keep_clear(spot, 3.0, 2.0)
	var cart := Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.12), _map.terrain.ground(spot))
	_scrap.put("wagon", cart, UndercityMap.BOARDS[0])
	_scrap.put("old_crate", cart * Transform3D(Basis(Vector3.UP, 0.2).scaled(Vector3.ONE * 0.55), Vector3(0.2, 0.85, 0.1)), UndercityMap.BOARDS[2])
	_scrap.put("tire", cart * Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(-0.3, 0.92, -0.55)), Color("38373c"))
	_scrap.wall(cart * Transform3D(Basis(), Vector3(0.0, 0.7, -0.3)), Vector3(1.9, 1.4, 2.4))


# --- Things found in several of them ---

func _any(colors: Array[Color]) -> Color:
	return colors[_random.randi() % colors.size()]


## Clothes on a line between two spots of one floor.
func _washing(house: ScrapHouse, level: int, from: Vector2, to: Vector2, high: float = 1.95) -> void:
	var one := house.spot_on(level, from) * Vector3(0.0, high, 0.0)
	var two := house.spot_on(level, to) * Vector3(0.0, high, 0.0)
	if level == house.levels.size() - 1:
		for end: Vector3 in [one, two]:
			_map._pole(end - Vector3.UP * high, end + Vector3.UP * 0.1)
	_scrap.cable(one, two, 0.1, UndercityMap.DARK, 0.012)
	var count := int(one.distance_to(two) / 0.85)
	for piece in count:
		var a := _map._along(one, two, 0.1, (piece + 0.18) / count)
		var b := _map._along(one, two, 0.1, (piece + 0.82) / count)
		var drop := Vector3.DOWN * _random.randf_range(0.5, 0.95)
		_scrap.cloth([a, b, b + drop, a + drop * _random.randf_range(0.9, 1.0)], 0.02, _any(UndercityMap.CLOTHS).lightened(_random.randf() * 0.2))


## A long crate of soil with green shoots, turned toward what light there is.
func _seedlings(place: Transform3D) -> void:
	_scrap.stuff = WOOD
	_scrap.box(place * Transform3D(Basis(), Vector3.UP * 0.17), Vector3(1.1, 0.34, 0.45), _any(UndercityMap.BOARDS))
	_scrap.stuff = ScrapBuilder.DULL
	_scrap.box(place * Transform3D(Basis(), Vector3.UP * 0.33), Vector3(1.0, 0.04, 0.36), Color("3a2c24"))
	for shoot in 16:
		var foot := Vector3(_random.randf_range(-0.45, 0.45), 0.34, _random.randf_range(-0.14, 0.14))
		var tip := foot + Vector3(_random.randf_range(-0.1, 0.1), _random.randf_range(0.1, 0.3), _random.randf_range(-0.08, 0.08))
		_scrap.pipe(place * foot, place * tip, 0.022, Color("5f7a44").lightened(_random.randf() * 0.15), 4, "paint", 0.004)
	_scrap.stuff = METAL
	_scrap.wall(place * Transform3D(Basis(), Vector3.UP * 0.2), Vector3(1.1, 0.4, 0.45))


func _aerial(place: Transform3D) -> void:
	_scrap.pipe(place * Vector3.ZERO, place * Vector3(0.05, 3.2, 0.0), 0.025, UndercityMap.DARK, 5)
	for bar in 4:
		_scrap.pipe(place * Vector3(-0.5 + bar * 0.07, 2.2 + bar * 0.25, 0.0), place * Vector3(0.6 - bar * 0.07, 2.25 + bar * 0.24, 0.0), 0.012, UndercityMap.DARK, 4)


func _string_of_bulbs(from: Vector3, to: Vector3) -> void:
	_scrap.cable(from, to, 0.3, UndercityMap.DARK, 0.014)
	for bulb in range(1, 8):
		var at := _map._along(from, to, 0.3, bulb / 8.0)
		_scrap.pipe(at, at - Vector3.UP * 0.06, 0.028, UndercityMap.DARK, 6)
		_scrap.pipe(at - Vector3.UP * 0.06, at - Vector3.UP * 0.16, 0.045, Color.WHITE, 7, "bulb", 0.03)
	_map._lamp_light(from.lerp(to, 0.5) - Vector3.UP * 0.5, 1.2, 7.0)


func _lamp_post(place: Transform3D) -> void:
	_map._pole(place * Vector3.ZERO, place * Vector3(0.0, 2.4, 0.0))
	_scrap.pipe(place * Vector3(0.0, 2.3, 0.0), place * Vector3(0.5, 2.35, 0.0), 0.02, UndercityMap.DARK, 5)
	_bulb(place, Vector3(0.5, 2.35, 0.0), 0.12, 1.3, 7.0)


## A stove cut from a drum. Its flue goes `high` metres up, through every floor above.
func _drum_stove(place: Transform3D, high: float) -> void:
	_scrap.pipe(place * Vector3(0.0, 0.2, 0.0), place * Vector3(0.0, 1.05, 0.0), 0.33, UndercityMap.DARK, 14)
	_scrap.pipe(place * Vector3(0.0, 1.05, 0.0), place * Vector3(0.0, high, 0.0), 0.085, UndercityMap.DARK, 8)
	_scrap.pipe(place * Vector3(0.0, high + 0.06, 0.0), place * Vector3(0.0, high + 0.22, 0.0), 0.2, UndercityMap.DARK, 8, "paint", 0.02)
	for leg in 3:
		var out := Vector3(cos(leg * TAU / 3.0), 0.0, sin(leg * TAU / 3.0)) * 0.24
		_scrap.pipe(place * out, place * (out + Vector3.UP * 0.22), 0.03, UndercityMap.DARK, 5)
	_scrap.box(place * Transform3D(Basis(), Vector3(0.31, 0.6, 0.0)), Vector3(0.06, 0.22, 0.28), Color.WHITE, "bulb")
	_light(place * Vector3(0.9, 0.8, 0.0), MapLights.FIRELIGHT, 1.3, 4.5, 0.12)
	_scrap.wall(place * Transform3D(Basis(), Vector3.UP * 0.55), Vector3(0.75, 1.1, 0.75))


func _water_tank(place: Transform3D) -> void:
	_scrap.stuff = WOOD
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_scrap.box(place * Transform3D(Basis(), Vector3(corner.x * 0.75, 0.9, corner.y * 0.75)), Vector3(0.14, 1.8, 0.14), UndercityMap.BOARDS[3])
	_scrap.stuff = METAL
	_scrap.box(place * Transform3D(Basis(), Vector3.UP * 1.82), Vector3(1.8, 0.1, 1.8), UndercityMap.STEEL)
	_scrap.pipe(place * Vector3(0.0, 1.87, 0.0), place * Vector3(0.0, 3.5, 0.0), 0.88, Color("56696a"), 18)
	for hoop: float in [1.95, 2.65, 3.4]:
		_scrap.pipe(place * Vector3(0.0, hoop, 0.0), place * Vector3(0.0, hoop + 0.07, 0.0), 0.91, UndercityMap.RUST[1], 18)
	_scrap.pipe(place * Vector3(0.0, 3.5, 0.0), place * Vector3(0.0, 3.95, 0.0), 0.95, UndercityMap.RUST[0], 18, "paint", 0.08)
	_scrap.pipe(place * Vector3(0.6, 1.9, 0.6), place * Vector3(0.6, 0.0, 0.6), 0.05, UndercityMap.BRASS, 7)
	_map._ladder(place * Vector3(1.35, 0.0, 0.0), place * Vector3(0.92, 3.4, 0.0), place.basis.z)
	_map._drips(place * Vector3(0.3, 1.75, 0.3))
	_scrap.wall(place * Transform3D(Basis(), Vector3.UP * 1.8), Vector3(1.8, 3.6, 1.8))


func _pigeon_loft(place: Transform3D) -> void:
	_scrap.planks(place * Transform3D(Basis(), Vector3(0.0, 1.0, -0.4)), 2.2, 1.6, UndercityMap.BOARDS[0], _random)
	for side: float in [-1.0, 1.0]:
		_scrap.planks(place * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(side * 1.1, 1.0, 0.0)), 0.8, 1.6, UndercityMap.BOARDS[1], _random)
	_scrap.stuff = WOOD
	for shelf in 3:
		_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.25 + shelf * 0.5, 0.0)), Vector3(2.2, 0.05, 0.8), UndercityMap.BOARDS[3])
	for post in 5:
		_scrap.box(place * Transform3D(Basis(), Vector3(-1.1 + post * 0.55, 0.85, 0.36)), Vector3(0.05, 1.7, 0.05), UndercityMap.BOARDS[2])
	_scrap.stuff = METAL
	_scrap.sheet(place * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.12), Vector3(0.0, 1.88, 0.05)), 2.6, 1.2, UndercityMap.RUST[2])
	for bird in 5: # Asleep, heads tucked in.
		var at := Vector3(-0.85 + bird * 0.42, 0.28 + (bird % 2 + 0.0) * 0.5, 0.15)
		_scrap.pipe(place * (at + Vector3(-0.09, 0.05, 0.0)), place * (at + Vector3(0.05, 0.09, 0.0)), 0.035, Color("8a8f98"), 7, "paint", 0.07)
		_scrap.pipe(place * (at + Vector3(0.05, 0.09, 0.0)), place * (at + Vector3(0.1, 0.16, 0.0)), 0.065, Color("70757f"), 7, "paint", 0.025)
	_scrap.wall(place * Transform3D(Basis(), Vector3.UP * 0.95), Vector3(2.3, 1.9, 0.9))


func _old_radio(place: Transform3D) -> void:
	_scrap.stuff = WOOD
	_scrap.box(place * Transform3D(Basis(), Vector3.UP * 0.17), Vector3(0.5, 0.34, 0.24), Color("6a4a3c"))
	_scrap.stuff = CLOTH
	_scrap.box(place * Transform3D(Basis(), Vector3(-0.09, 0.18, 0.12)), Vector3(0.24, 0.24, 0.01), Color("8c7c5c"))
	_scrap.stuff = METAL
	_scrap.box(place * Transform3D(Basis(), Vector3(0.14, 0.23, 0.122)), Vector3(0.14, 0.07, 0.01), Color.WHITE, "window")
	for knob: float in [0.1, 0.18]:
		_scrap.pipe(place * Vector3(knob, 0.1, 0.12), place * Vector3(knob, 0.1, 0.15), 0.022, UndercityMap.BRASS, 8)


## Clocks and gears in the shop's window, on a low bench.
func _clockwork(place: Transform3D) -> void:
	_scrap.stuff = WOOD
	_scrap.box(place * Transform3D(Basis(), Vector3.UP * 0.66), Vector3(2.0, 0.06, 0.5), UndercityMap.BOARDS[0])
	for leg: float in [-0.9, 0.9]:
		_scrap.box(place * Transform3D(Basis(), Vector3(leg, 0.32, 0.0)), Vector3(0.08, 0.64, 0.4), UndercityMap.BOARDS[3])
	_scrap.stuff = METAL
	for clock in 4:
		var at := Vector3(-0.72 + clock * 0.48, 0.69 + 0.17, _random.randf_range(-0.08, 0.08))
		var size := _random.randf_range(0.11, 0.17)
		_scrap.pipe(place * (at + Vector3(0.0, size - 0.17, -0.05)), place * (at + Vector3(0.0, size - 0.17, 0.05)), size, UndercityMap.BRASS, 14)
		_scrap.pipe(place * (at + Vector3(0.0, size - 0.17, 0.05)), place * (at + Vector3(0.0, size - 0.17, 0.056)), size * 0.82, Color("c8bfa8"), 14)
		_scrap.box(place * Transform3D(Basis(Vector3.BACK, clock * 1.3), at + Vector3(0.0, size - 0.17, 0.06)), Vector3(0.012, size * 1.1, 0.004), UndercityMap.DARK)
	_scrap.wall(place * Transform3D(Basis(), Vector3.UP * 0.35), Vector3(2.0, 0.7, 0.5))
