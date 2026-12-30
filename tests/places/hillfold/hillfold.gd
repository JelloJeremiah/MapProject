class_name HillfoldMap
extends GameMap
## The story: Hillfold lives off the toll on its bridge. Two winters ago the hall above it burned with the lord inside, and
## the reeve, who kept the toll for him, has kept it for himself since. The well on the square went foul the same year.
## What shows it: the hall nobody dares to touch, the candles in it, the toll bar, the reeve's big house on the square,
## the carter's broken axle, and two families in one room.

const FRONT := MapBuilding.Wall.FRONT
const BACK := MapBuilding.Wall.BACK
const LEFT := MapBuilding.Wall.LEFT
const RIGHT := MapBuilding.Wall.RIGHT

var _town: Settlement


func _make_land() -> MapLand:
	return HillfoldLand.new(map_seed)


func _build_landmarks() -> void:
	_town = terrain.settlement
	_build_hall()
	_build_reeve()
	_build_inn()
	_build_crafts()
	_build_homes()
	MapLinks.join_up(self, _town, true)
	_dress_square()
	_dress_yards()


func _open(side: MapBuilding.Wall, at: float = 0.0) -> MapBuilding.Opening:
	return MapBuilding.window(side, at)


func _build_hall() -> void:
	var plot := _town.plot("Hall")
	var hall := buildings.settle(plot, MapBuilding.Style.STONE, RuinHouse.new(0.42, true))
	hall.add_story([MapBuilding.door(FRONT, 0.0, 1.8, 2.5), _open(FRONT, -4.2), _open(FRONT, 4.2), _open(LEFT), _open(RIGHT), _open(BACK, -3.0), _open(BACK, 3.0)], 3.8)
	hall.add_story([_open(FRONT, -4.2), _open(FRONT, 0.0), _open(FRONT, 4.2), _open(LEFT), _open(BACK, 0.0)], 3.2)
	hall.add_inner_wall(0, Vector2(2.4, -4.2), Vector2(2.4, 4.2), [MapBuilding.gap(FRONT, 1.0)])
	hall.add_chimney(Vector2(-5.6, 0.0), Vector2(1.2, 2.0))
	MapScenes.indoors(hall, MapScenes.Scene.VIGIL, 0, Vector2(-2.0, -1.6))
	var gate := ArchHouse.over(self, "Lord's gate", _town.lane("Hall way"), 0.8, Vector2(5.6, 1.9), MapBuilding.Style.STONE, 2.8)
	gate.why = "The lord's gate still stands, and still nobody walks through it without need"
	gate.roof = MapBuilding.Roof.FLAT
	gate.add_story([], 3.9)
	for side: float in [-1.0, 1.0]: # What is left of the wall around his land.
		var from := gate.transform * Vector3(side * 2.9, 0.0, 0.0)
		var to := gate.transform * Vector3(side * 10.5, 0.0, side * 1.4)
		MapLinks.stone_wall(self, [Vector2(from.x, from.z), Vector2(to.x, to.z)], 1.5, [], 0.6)


## The largest house on the square: a wing toward it, and the clerk against its wall.
func _build_reeve() -> void:
	var house := buildings.settle(_town.plot("Reeve"), MapBuilding.Style.TIMBER, null, Rect2(-6.0, -4.3, 12.0, 5.6))
	house.wall_color = Color("dfd3b6")
	house.beam_color = Color("43332a")
	house.roof_color = Color("5c4038")
	house.door_color = Color("6b2f2a")
	house.wear = 0.5 # He can pay for lime.
	house.add_story([MapBuilding.door(FRONT, -1.6), _open(FRONT, -4.0), _open(BACK, -3.2), _open(BACK, 3.0)])
	var hall_way := MapBuilding.gap(FRONT, 3.2, 1.5)
	hall_way.is_indoors = true
	house.add_story([_open(FRONT, -4.0), _open(FRONT, -1.4), hall_way, _open(BACK, -3.2), _open(BACK, 3.0)])
	house.add_stairs(0, Vector2(-0.6, -1.9), Vector2.RIGHT)
	house.add_chimney(Vector2(0.0, 0.6), Vector2(0.9, 0.7))
	var wing := house.add_wing(FRONT, 3.2, Vector2(4.6, 3.3))
	wing.add_story([_open(FRONT)])
	wing.add_story([_open(FRONT, -0.9), _open(FRONT, 0.9)])
	house.add_lamp(0, Vector2(-3.0, 0.0))
	house.add_table(0, Vector2(-3.6, 0.0), 90.0, 2.0)
	house.add_bed(1, Vector2(-4.6, -1.0), 0.0, Color("6b2f2a"))
	MapScenes.indoors(wing, MapScenes.Scene.COUNTING, 0, Vector2(0.3, 0.5), 180.0)
	var clerk := buildings.settle(_town.plot("Clerk"), MapBuilding.Style.TIMBER)
	clerk.wall_color = Color("cdbd98")
	clerk.crumble = 0.18
	clerk.add_story([MapBuilding.door(FRONT, 0.6), _open(FRONT, -1.4)], 2.9)
	clerk.add_story([_open(FRONT), _open(BACK)], 2.7)
	clerk.add_lamp(0, Vector2(0.0, 0.0))
	clerk.add_bed(0, Vector2(-1.4, -2.2))


func _build_inn() -> void:
	var plot := _town.plot("The Low Lantern")
	var inn := buildings.settle(plot, MapBuilding.Style.TIMBER)
	inn.wall_color = Color("d3b98a")
	inn.roof_color = Color("6a4a34")
	inn.crumble = 0.1
	var upstairs: Array = [_open(FRONT, -3.2), _open(FRONT, 3.2), _open(LEFT), _open(RIGHT)]
	if _town.hill_behind(plot) > 2.6: # On the hill: a second door from the lane above.
		upstairs.append(MapBuilding.door(BACK, 2.9))
	inn.add_story([MapBuilding.door(FRONT), _open(FRONT, -3.2), _open(FRONT, 3.2), _open(LEFT, 1.0), _open(RIGHT, 1.0)])
	inn.add_story(upstairs)
	inn.add_stairs(0, Vector2(3.2, -2.9), Vector2.LEFT)
	inn.add_balcony(1, FRONT, 0.0, 3.0)
	inn._stories[1].append(MapBuilding.door(FRONT))
	if upstairs.size() > 5:
		inn.add_landing(1, BACK, 2.9)
	inn.add_chimney(Vector2(-4.2, -2.8), Vector2(0.9, 0.9))
	inn.add_lamp(0, Vector2(-1.6, 1.0))
	inn.add_table(0, Vector2(3.0, 1.6), 0.0, 1.8)
	inn.add_bed(1, Vector2(-4.0, 1.0), 0.0, Color("4f5f58"))
	MapScenes.indoors(inn, MapScenes.Scene.TAPROOM, 0, Vector2(-2.9, 0.4), 90.0)


func _build_crafts() -> void:
	var toll := buildings.settle(_town.plot("Toll house"), MapBuilding.Style.STONE)
	toll.add_story([MapBuilding.door(FRONT, 1.4), _open(FRONT, -1.2), _open(LEFT), _open(RIGHT)])
	toll.add_story([_open(FRONT), _open(LEFT), _open(RIGHT)], 2.7)
	toll.add_lamp(0, Vector2.ZERO)
	toll.add_table(0, Vector2(-1.2, 0.6))
	var smith := buildings.settle(_town.plot("Smith"), MapBuilding.Style.STONE, null, Rect2(-3.5, -3.2, 4.6, 6.4))
	smith.roof_color = Color("4d4640")
	smith.add_story([MapBuilding.door(FRONT, -0.4), _open(LEFT), _open(BACK)])
	smith.add_chimney(Vector2(1.7, -2.0), Vector2(0.8, 0.9))
	smith.add_lamp(0, Vector2.ZERO)
	smith.add_bed(0, Vector2(-1.3, -1.8))
	smith.add_lean_to(RIGHT, 0.6, 4.6, 2.5)
	MapScenes.beside(self, MapScenes.Scene.FORGE, smith.spot_beside(RIGHT, 0.6, 1.2))
	var dyer := buildings.settle(_town.plot("Dyer"), MapBuilding.Style.WOOD)
	dyer.wall_color = Color("6f7a72")
	dyer.add_story([MapBuilding.door(FRONT, -1.4), _open(FRONT, 1.4), _open(LEFT)])
	dyer.add_lamp(0, Vector2.ZERO)
	dyer.add_shelves(0, Vector2(1.4, -2.4))
	var baker := buildings.settle(_town.plot("Baker"), MapBuilding.Style.TIMBER)
	baker.wall_color = Color("e2cfa4")
	baker.add_story([MapBuilding.door(FRONT, 1.2), _open(FRONT, -1.2), _open(LEFT)], 2.9)
	baker.add_story([_open(FRONT, -1.0), _open(FRONT, 1.0), _open(BACK)], 2.7)
	baker.add_chimney(Vector2(-1.0, -2.7), Vector2(1.0, 0.9))
	baker.add_lamp(0, Vector2(0.6, 0.6))
	MapScenes.indoors(baker, MapScenes.Scene.OVEN, 0, Vector2(-1.0, -1.7))
	if baker.add_lean_to(BACK, 0.6, 3.4, 1.4): # Not where the hill stands close behind.
		MapScenes.beside(self, MapScenes.Scene.FIREWOOD, baker.spot_beside(BACK, 0.6, 0.5))


func _build_homes() -> void:
	var weaver := buildings.settle(_town.plot("Weaver"), MapBuilding.Style.TIMBER)
	weaver.wall_color = Color("d8c6b4")
	weaver.roof_color = Color("5f5548")
	weaver.add_story([MapBuilding.door(FRONT, -1.8), _open(FRONT, 1.2)], 2.9)
	weaver.add_story([_open(FRONT, -1.2), _open(FRONT, 1.2), _open(BACK)], 2.7)
	weaver.add_lamp(0, Vector2(0.0, 0.4))
	MapScenes.indoors(weaver, MapScenes.Scene.LOOM, 0, Vector2(1.3, -0.4), 0.0)
	var son := buildings.settle(_town.plot("Weaver's son"), MapBuilding.Style.WOOD)
	son.add_story([MapBuilding.door(FRONT, 0.7), _open(FRONT, -1.2)])
	son.add_lamp(0, Vector2.ZERO)
	son.add_bed(0, Vector2(-1.3, -1.2), 0.0, Color("8a4a5a"))
	var widow := buildings.settle(_town.plot("Widow"), MapBuilding.Style.STONE)
	widow.wall_color = Color("a39a8a")
	widow.wear = 1.3
	widow.add_story([MapBuilding.door(FRONT, 1.0), _open(FRONT, -1.2), _open(LEFT)])
	widow.add_lamp(0, Vector2.ZERO)
	MapScenes.indoors(widow, MapScenes.Scene.SUPPER, 0, Vector2(-0.6, -0.8))
	var carter := buildings.settle(_town.plot("Carter"), MapBuilding.Style.WOOD, null, Rect2(-3.2, -2.8, 4.4, 5.6))
	carter.add_story([MapBuilding.door(FRONT, 0.6), _open(FRONT, -1.2), _open(LEFT)])
	carter.add_lamp(0, Vector2.ZERO)
	carter.add_bed(0, Vector2(-1.1, -1.4), 0.0, Color("5b5f58"))
	carter.add_lean_to(RIGHT, 0.0, 4.8, 1.8, true)
	var hands := buildings.settle(_town.plot("Field hands"), MapBuilding.Style.WOOD)
	hands.wear = 1.3
	hands.add_story([MapBuilding.door(FRONT, 1.0), _open(FRONT, -1.0)], 2.9)
	hands.add_lamp(0, Vector2.ZERO)
	MapScenes.indoors(hands, MapScenes.Scene.CROWDED, 0, Vector2(-0.4, -1.2))
	var shepherd := buildings.settle(_town.plot("Shepherd"), MapBuilding.Style.STONE)
	shepherd.add_story([MapBuilding.door(FRONT, 0.0), _open(LEFT), _open(RIGHT)])
	shepherd.add_lamp(0, Vector2.ZERO)
	shepherd.add_bed(0, Vector2(-1.6, -1.0))


## The square around the foul well.
func _dress_square() -> void:
	var heart := _town.heart
	if MapStreets.centerpiece(self, heart):
		terrain.keep_clear(heart, 6.0, 1.8)
		_dress_around(heart)
		return
	PropKit.stand(_solid(), "harbor", "well", Transform3D(Basis(Vector3.UP, 0.4), terrain.ground(heart)), {}, get_child(-1))
	for turn: float in [0.5, -0.9]: # Nailed shut.
		PaintKit.add_mesh(self, Timber.mesh(Vector3(1.9, 0.05, 0.22), 0, Color("8b7355")), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD),
				Transform3D(Basis(Vector3.UP, turn), terrain.ground(heart) + Vector3.UP * 0.9))
	terrain.keep_clear(heart, 6.0, 1.8)
	_dress_around(heart)


func _dress_around(heart: Vector2) -> void:
	MapScenes.play(self, MapScenes.Scene.QUARREL, heart + Vector2(3.6, 2.6), 200.0)
	MapScenes.play(self, MapScenes.Scene.SPILLED_MARKET, heart + Vector2(-3.4, -3.6), 40.0)
	for lantern: Vector2 in [heart + Vector2(4.6, -3.4), _town.plot("Reeve").out(Vector2(-0.6, 5.2)), _town.plot("The Low Lantern").out(Vector2(2.4, 5.0)), _town.plot("Toll house").out(Vector2(-2.0, 3.8))]:
		add_light(MapLights.Kind.LANTERN, lantern, 30.0)
	var road := _town.lane("Toll road")
	var toll := _town.plot("Toll house")
	var beside := toll.out(Vector2(-toll.size.x * 0.5 - 2.4, toll.size.y * 0.5 + 1.5)) # Beside the house, never before its door.
	var at := 1
	for index in range(1, road.points.size() - 1):
		var is_dry := terrain.from_water(road.points[index].x, road.points[index].y) > 8.0 # Nor at the end of the bridge.
		if is_dry and road.points[index].distance_to(beside) < road.points[at].distance_to(beside):
			at = index
	var bar := road.points[at]
	var way := road.points[at + 1] - road.points[at - 1]
	MapScenes.play(self, MapScenes.Scene.TOLL, bar + way.normalized().orthogonal() * -1.0, rad_to_deg(atan2(-way.x, -way.y)))


## Every yard says something about its household.
func _dress_yards() -> void:
	var kinds: Dictionary[String, int] = {"Reeve": -1, "Widow": -1, "Shepherd": MapLinks.Fence.RAILS, "Weaver": MapLinks.Fence.PALES, "Baker": MapLinks.Fence.PALES,
		"The Low Lantern": -1, "Carter": MapLinks.Fence.RAILS, "Field hands": MapLinks.Fence.WATTLE, "Toll house": MapLinks.Fence.WATTLE}
	var crops: Dictionary[String, MapLinks.Crop] = {"Widow": MapLinks.Crop.BARE, "Field hands": MapLinks.Crop.CABBAGE, "Toll house": MapLinks.Crop.BEANS, "Reeve": MapLinks.Crop.HERBS}
	for title in kinds:
		var plot := _town.plot(title)
		if title == "The Low Lantern" and _town.hill_behind(plot) > 2.6:
			continue # Its back door opens onto the hill there.
		if plot.yard.has_area():
			MapLinks.enclose(self, plot, kinds[title])
			if crops.has(title):
				var bed := plot.yard.grow_individual(-0.8, -0.8, -0.8, -1.4)
				MapLinks.garden(self, plot.out(bed.get_center()), bed.size, plot.turn, crops[title])
	var weaver := _town.plot("Weaver")
	if weaver.yard.has_area():
		var line := weaver.yard.grow(-0.9)
		var from := terrain.ground(weaver.out(Vector2(line.position.x, line.get_center().y))) + Vector3.UP * 1.9
		var to := terrain.ground(weaver.out(Vector2(line.end.x, line.get_center().y))) + Vector3.UP * 1.9
		MapLinks.washing_line(self, from, to, true, [Color("8a4a5a"), Color("d9b768"), Color("4f6f7a"), Color("d8cdb6")])
	var dyer := _town.plot("Dyer")
	MapScenes.play(self, MapScenes.Scene.DYE_VATS, dyer.out(Vector2(1.0, dyer.size.y * 0.5 + 2.6)), dyer.turn)
	var shepherd := _town.plot("Shepherd")
	if shepherd.yard.has_area():
		MapScenes.play(self, MapScenes.Scene.WOODCUTTING, shepherd.out(shepherd.yard.get_center()), shepherd.turn + 180.0)
	var carter := _town.plot("Carter")
	MapScenes.play(self, MapScenes.Scene.BROKEN_CART, carter.out(Vector2(-0.6, carter.size.y * 0.5 + 3.2)), carter.turn + 30.0)
	var hands := _town.plot("Field hands")
	MapScenes.play(self, MapScenes.Scene.FIRESIDE, hands.out(Vector2(-0.8, hands.size.y * 0.5 + 6.2)), hands.turn)
	var widow := _town.plot("Widow")
	MapScenes.play(self, MapScenes.Scene.GRAVES, widow.out(Vector2(-widow.size.x * 0.5 - 4.4, 0.0)), widow.turn)


func _solid() -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	return body
