class_name TarnholmMap
extends GameMap
## Tarnholm: a fishing village on a long mountain lake. Boats lie at the piers for anyone who wants to row or sail out to
## the shrine island, the hermit's islet and the lighthouse on its headland. Its story is told in tarnholm_land.gd.

const BOATS: Array[PackedScene] = [preload("res://vehicles/boats/rowboat.tscn"), preload("res://vehicles/boats/sailboat.tscn")]

## How much of a plot is left beside the house for what was built onto it later.
const BESIDE: Dictionary[String, float] = {"Elder": 3.6, "Red house": 2.0, "Green cottage": 2.4, "White cottage": 1.8, "Old captain": 1.8, "Chandler": 2.0}
## How far a lamp on a lane shines, against other lanterns. Small pools of light with dark between them, and they cost little.
const STREET_LAMP: float = 0.65
const WHY: Dictionary[String, String] = {
	"Net loft": "Nets dry upstairs where the wind goes through, and boats land below",
	"Boat shed": "Boats are hauled in from the water behind it",
	"Smokehouse": "Downwind of everybody, at the end of the shore",
	"Hermit": "He was the keeper that night",
	"Lighthouse": "It marks the skerries",
	"Keeper": "The new keeper. His bench faces the lamp, not the lake"}

var _random := RandomNumberGenerator.new()
var _town: Settlement


func _make_land() -> MapLand:
	return TarnholmLand.new(map_seed)


## The land runs on into the hills and the lake, so the map ends at an unseen barrier, marked on the water by buoys.
func _lay_cliffs(_cliffs: MapCliffs) -> void:
	add_fence(terrain.trace(terrain.edge_distance, 0.965, 6.0)[0])


func _build_landmarks() -> void:
	_random.seed = map_seed + 5
	_town = terrain.settlement
	_build_waterfront()
	_build_streets()
	MapLinks.join_up(self, _town, true)
	_dress_village()
	_remember_the_night()
	_build_piers()
	_build_square()
	_build_lighthouse()
	_build_islands()
	_build_marsh()
	_build_lookout()
	_moor_boats()
	_mark_water()


# --- Small helpers ---

func _on_ground(spot: Vector2, turn: float = 0.0, up: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), terrain.ground(spot) + Vector3.UP * up)


## Something from the harbor's props, standing on the ground.
func _put(model: String, spot: Vector2, turn: float = 0.0, up: float = 0.0, tints: Dictionary[String, Color] = {}) -> void:
	_stand(model, _on_ground(spot, turn, up), tints)
	terrain.keep_clear(spot, 2.5, 1.0)


func _stand(model: String, place: Transform3D, tints: Dictionary[String, Color] = {}) -> void:
	var body := StaticBody3D.new()
	body.set_meta(&"footing", "wood")
	add_child(body)
	PropKit.stand(body, "harbor", model, place, tints, body)


func _house(title: String, made: HarborHouse) -> HarborHouse:
	if title not in TarnholmLand.HOUSES:
		var plot := _town.plot(title)
		var beside: float = BESIDE.get(title, 0.0)
		return buildings.settle(plot, MapBuilding.Style.WOOD, made, Rect2(plot.size * -0.5, plot.size - Vector2(beside, 0.0))) as HarborHouse
	var plan: Array = TarnholmLand.HOUSES[title]
	buildings.add(title, plan[0], plan[1], plan[2], MapBuilding.Style.WOOD, made).why = WHY.get(title, "")
	return made


static func _front(at: float) -> MapBuilding.Opening:
	return MapBuilding.window(MapBuilding.Wall.FRONT, at)


static func _left(at: float) -> MapBuilding.Opening:
	return MapBuilding.window(MapBuilding.Wall.LEFT, at)


static func _right(at: float) -> MapBuilding.Opening:
	return MapBuilding.window(MapBuilding.Wall.RIGHT, at)


static func _back(at: float) -> MapBuilding.Opening:
	return MapBuilding.window(MapBuilding.Wall.BACK, at)


static func _door(at: float = 0.0, side := MapBuilding.Wall.FRONT) -> MapBuilding.Opening:
	return MapBuilding.door(side, at)


# --- On posts over the water ---

func _build_waterfront() -> void:
	var loft := _house("Net loft", HarborHouse.new(Color("8c3f30"), Color("4f4a44"), 0.0, 1.75))
	loft.cladding = HarborHouse.Cladding.BATTENS
	loft.add_story([_door(1.6), _front(-1.7), _left(-2.0), _left(1.6), _right(2.4), _door(0.0, MapBuilding.Wall.BACK)], 3.1)
	loft.add_story([_front(-1.6), _front(1.6), _left(0.0), _right(0.0), _back(-1.6), _back(1.6)], 2.9)
	loft.add_stairs(0, Vector2(-3.05, 2.2), Vector2.UP)
	loft.add_lamp(0, Vector2(0.6, 0.0))
	loft.add_lamp(1, Vector2(0.8, 0.0))
	loft.put_prop("net_rack", 0, Vector2(1.7, -1.4), 90.0)
	loft.put_prop("net_pile", 0, Vector2(2.7, 2.6), 20.0)
	loft.put_prop("crab_pot", 0, Vector2(3.2, -3.4), 10.0)
	loft.put_prop("crab_pot", 0, Vector2(2.4, -3.5), -8.0)
	loft.add_table(1, Vector2(1.6, -1.2), 0.0, 2.2)
	loft.put_prop("stool", 1, Vector2(1.0, 0.0))
	loft.put_prop("stool", 1, Vector2(2.3, 0.1))
	loft.put_prop("net_pile", 1, Vector2(1.9, 2.8))
	loft.add_shelves(1, Vector2(1.4, -4.0), 0.0, 1.8)

	var shed := _house("Boat shed", HarborHouse.new(Color("6f7f78"), Color("5c4a3c"), 0.0, 1.55))
	shed.cladding = HarborHouse.Cladding.BATTENS
	shed.deck_rails = [MapBuilding.Wall.RIGHT]
	shed.door_color = Color("8c3f30")
	shed.add_story([_door(-2.6), _front(1.8), _left(-2.6), _left(2.4), _right(-2.6), _right(2.4),
		MapBuilding.gap(MapBuilding.Wall.BACK, 0.0, 3.4, 2.7)], 3.5)
	shed.add_lamp(0, Vector2(0.0, 0.0))
	shed.furnish(0, HarborHouse.Room.WORKSHOP)
	for z: float in [-1.6, 1.2]: # A boat on trestles, half painted.
		shed.put_prop("bench", 0, Vector2(0.9, z), 0.0, -0.02)
	shed.put_prop("rowboat", 0, Vector2(0.9, -0.2), 180.0, 0.82, {"PAINT": Color("b99a4a")})
	shed.put_prop("oar", 0, Vector2(3.9, -1.0), 90.0, 1.7)
	shed.put_prop("oar", 0, Vector2(3.9, -1.1), 90.0, 1.4)

	var smoke := _house("Smokehouse", HarborHouse.new(Color("4b443d"), Color("3f3a36")))
	smoke.cladding = HarborHouse.Cladding.BATTENS
	smoke.trim_color = Color("6d6254")
	smoke.pitch = 1.15
	smoke.add_story([_door(0.0), _left(0.0)], 3.0)
	smoke.add_chimney(Vector2(0.0, -2.0), Vector2(1.2, 0.8))
	smoke.add_lamp(0, Vector2(0.0, 0.6))
	smoke.put_prop("fish_crate", 0, Vector2(1.9, 1.8), 90.0)
	smoke.put_prop("barrel", 0, Vector2(-1.9, -1.8))


# --- Along the two streets ---

func _build_streets() -> void:
	var inn := buildings.settle(_town.plot("The Silver Pike"), MapBuilding.Style.TIMBER)
	inn.wall_color = Color("dccfae")
	inn.beam_color = Color("4c3a2e")
	inn.roof_color = Color("63463a")
	inn.door_color = Color("37585c")
	inn.add_story([_door(0.0), _front(-4.4), _front(-2.4), _front(2.4), _front(4.4), _left(-1.6), _left(1.8), _right(1.6), _back(3.0)])
	inn.add_story([_door(0.0), _front(-4.6), _front(-2.6), _front(2.6), _front(4.6), _left(0.0), _right(0.0), _back(-4.4), _back(4.4)])
	inn.add_balcony(1, MapBuilding.Wall.FRONT, 0.0, 3.6, 1.4)
	inn.add_stairs(0, Vector2(5.0, -3.7), Vector2.LEFT)
	inn.add_inner_wall(1, Vector2(-1.9, 4.6), Vector2(-1.9, -4.6), [MapBuilding.door(MapBuilding.Wall.FRONT, 2.0)])
	inn.add_chimney(Vector2(-6.0, 0.6), Vector2(0.8, 1.6))
	inn.add_lamp(0, Vector2(-3.4, 1.6))
	inn.add_lamp(0, Vector2(3.4, 1.4))
	inn.add_lamp(1, Vector2(-4.4, 1.4))
	inn.add_table(0, Vector2(-3.4, 1.8), 0.0, 2.2)
	inn.add_table(0, Vector2(3.2, 1.8), 0.0, 2.0)
	inn.add_table(0, Vector2(-3.6, -1.6), 0.0, 2.2)
	inn.add_shelves(0, Vector2(-4.6, -4.2), 0.0, 2.0)
	inn.add_bed(1, Vector2(-5.9, -3.2), 0.0, Color("4f5f78"))
	inn.add_bed(1, Vector2(-4.2, -3.2), 0.0, Color("7a4a3c"))
	inn.add_shelves(1, Vector2(5.4, 4.2), 180.0, 1.4)
	for barrel: Vector2 in [Vector2(-6.2, -3.9), Vector2(-6.2, -3.2)]:
		PropKit.stand(self, "harbor", "barrel", inn.spot_on(0, barrel))
	_stand("fish_sign", inn.spot_on(0, Vector2(1.5, 5.05), 180.0).translated(Vector3.UP * 2.55))

	var monger := _house("Fishmonger", HarborHouse.new(Color("557682"), Color("5a5148"), 1.9))
	monger.door_color = Color("b98a3c")
	monger.add_story([_door(0.0), _front(-2.5), _front(2.5), _left(1.0), _right(0.0)])
	monger.add_story([_front(-2.2), _front(2.2), _left(0.0), _right(0.0), _back(0.0)], 2.9)
	monger.add_chimney(Vector2(3.2, -2.7), Vector2(0.8, 0.7))
	monger.furnish(0, HarborHouse.Room.SHOP)

	var red := _house("Red house", HarborHouse.new(Color("933a2b"), Color("4d4b4a"), 1.8))
	red.door_color = Color("31504a")
	red.add_story([_door(0.0), _front(-2.3), _front(2.3), _left(0.0), _back(-1.6)])
	red.add_chimney(Vector2(2.5, -2.4), Vector2(0.8, 0.7))
	red.furnish(0, HarborHouse.Room.HOME, Color("3f5a6a"))

	var chandler := _house("Chandler", HarborHouse.new(Color("c0913f"), Color("6a4b3c"), 1.9))
	chandler.door_color = Color("5a3128")
	chandler.add_story([_door(0.8), _front(-2.6), _left(0.0), _back(0.0)])
	chandler.furnish(0, HarborHouse.Room.SHOP)

	var white := _house("White cottage", HarborHouse.new(Color("d9d3c4"), Color("4f5a52"), 1.7))
	white.trim_color = Color("4d6a72")
	white.door_color = Color("4d6a72")
	white.add_story([_door(0.0), _front(-2.5), _front(2.5), _left(0.0), _back(-0.4)])
	white.add_chimney(Vector2(2.7, -2.3), Vector2(0.8, 0.7))
	white.furnish(0, HarborHouse.Room.HOME)

	var blue := _house("Blue cottage", HarborHouse.new(Color("49657c"), Color("5f4538"), 1.7))
	blue.door_color = Color("a8492f")
	blue.add_story([_door(-0.6), _front(2.1), _left(0.6), _right(0.8), _back(0.8)])
	blue.add_chimney(Vector2(2.5, -2.4), Vector2(0.8, 0.7))
	blue.wear = 1.6
	blue.add_lamp(0, Vector2(-0.6, 0.8))
	blue.add_bed(0, Vector2(-2.6, -2.6), 0.0, Color("7a6a3a"))
	MapScenes.indoors(blue, MapScenes.Scene.SUPPER, 0, Vector2(-0.6, 0.9))

	var weaver := _house("Weaver", HarborHouse.new(Color("7f8a5e"), Color("5a4a40"), 1.8))
	weaver.door_color = Color("6a3a44")
	weaver.add_story([_door(0.0), _front(-2.7), _front(2.7), _left(0.4), _right(0.4), _back(0.6)])
	weaver.add_chimney(Vector2(3.1, -2.4), Vector2(0.8, 0.7))
	weaver.add_lamp(0, Vector2(-0.6, 0.6))
	weaver.add_bed(0, Vector2(-3.2, -2.2), 0.0, Color("7c4a63"))
	MapScenes.indoors(weaver, MapScenes.Scene.LOOM, 0, Vector2(2.2, 0.9))

	var captain := _house("Old captain", HarborHouse.new(Color("c9c4b4"), Color("53504e"), 1.8))
	captain.door_color = Color("2f4a5a")
	captain.cladding = HarborHouse.Cladding.BATTENS
	captain.add_story([_door(0.0), _front(-2.2), _front(2.2), _left(0.0)])
	captain.add_chimney(Vector2(2.5, -2.6), Vector2(0.8, 0.7))
	captain.furnish(0, HarborHouse.Room.HOME, Color("2f4a5a"))
	PropKit.stand(captain, "harbor", "weathervane", Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.0, 3.2 + 7.2 * 0.5 * captain.pitch + 0.3, 2.6)))

	var elder := _house("Elder", HarborHouse.new(Color("8f4a34"), Color("4a4d50"), 2.1))
	elder.door_color = Color("3c4f40")
	elder.add_story([_door(0.0), _front(-3.4), _front(3.4), _left(-1.4), _left(1.6)])
	elder.add_story([_front(-3.2), _front(0.0), _front(3.2), _left(0.0), _right(0.0), _back(-2.0)], 3.0)
	elder.add_stairs(0, Vector2(3.6, -3.1), Vector2.LEFT)
	elder.add_chimney(Vector2(-4.4, -0.2), Vector2(0.8, 1.2))
	elder.add_lamp(0, Vector2(0.0, 0.8))
	elder.add_lamp(1, Vector2(1.6, 0.4))
	elder.add_rug(0, Vector2(-1.8, 1.0), Vector2(2.8, 2.0), Color("6a3438"))
	elder.add_table(0, Vector2(-1.8, 1.0), 0.0, 2.0)
	elder.add_bed(1, Vector2(4.2, -2.4), 0.0, Color("3f5a4c"))
	elder.add_bed(1, Vector2(2.8, -2.4), 0.0, Color("6a3438"))
	elder.add_shelves(1, Vector2(3.4, 3.45), 180.0, 1.6)

	var scales := elder.add_wing(MapBuilding.Wall.RIGHT, 1.2, Vector2(4.2, 3.6)) # Where every catch is weighed.
	scales.add_story([_front(0.0)])
	MapScenes.indoors(scales, MapScenes.Scene.COUNTING, 0, Vector2(0.0, 0.3), 180.0)
	red.add_lean_to(MapBuilding.Wall.RIGHT, 0.0, 5.6, 2.0)
	white.add_lean_to(MapBuilding.Wall.RIGHT, -0.6, 4.4, 1.8)
	captain.add_lean_to(MapBuilding.Wall.RIGHT, 0.0, 4.6, 1.8, true)
	chandler.add_lean_to(MapBuilding.Wall.RIGHT, 0.0, 5.4, 2.0, true)

	var green := _house("Green cottage", HarborHouse.new(Color("4f6b56"), Color("6a4b3c"), 1.7))
	green.door_color = Color("c08a3a")
	green.add_story([_door(0.4), _front(-2.3), _left(0.0), _back(-0.6)])
	green.add_lean_to(MapBuilding.Wall.RIGHT, 0.0, 5.0, 2.4) # For the horse.
	green.add_chimney(Vector2(2.6, -2.3), Vector2(0.8, 0.7))
	green.furnish(0, HarborHouse.Room.HOME, Color("7f5a30"))

	var ochre := _house("Ochre cottage", HarborHouse.new(Color("b27a34"), Color("504842"), 1.7))
	ochre.door_color = Color("3a5560")
	ochre.cladding = HarborHouse.Cladding.BATTENS
	ochre.add_story([_door(0.0), _front(-2.3), _front(2.3), _left(0.4), _right(0.8)])
	ochre.furnish(0, HarborHouse.Room.FAMILY, Color("5a4668"))


## Things lie where they are used: nets by the shore, crates by the shops, wood under the eaves.
func _dress_village() -> void:
	for thing: Array in [["net_rack", Vector2(-60.0, 45.5), 20.0], ["fish_rack", Vector2(-61.0, 34.0), 80.0], ["fish_rack", Vector2(-64.5, 28.5), 95.0],
			["crate", Vector2(-44.8, 34.6), -20.0], ["fish_crate", Vector2(-45.6, 35.4), 30.0], ["crab_pot", Vector2(-24.9, 33.4), 15.0],
			["crab_pot", Vector2(-24.8, 34.5), 4.0], ["crab_pot", Vector2(23.0, 33.8), 80.0], ["net_pile", Vector2(-26.0, 36.6), 70.0],
			["rope_coil", Vector2(23.6, 35.4), 0.0]]:
		_put(thing[0], thing[1], thing[2])
	for thing: Array in [ # House, what, how far to its side, and from its front wall.
			["The Silver Pike", "bench", -3.4, 0.7, 180.0], ["The Silver Pike", "barrel", 6.4, 0.6, 0.0], ["Fishmonger", "fish_crate", 3.2, 0.8, 12.0],
			["Fishmonger", "handcart", -5.6, 0.4, 70.0], ["Chandler", "barrel", -3.6, 0.7, 0.0], ["Chandler", "crate", 3.6, 0.7, 12.0], ["Chandler", "rope_coil", 2.7, 0.8, 0.0],
			["White cottage", "net_rack", 5.6, 0.2, 90.0], ["Green cottage", "handcart", -5.0, 0.6, 20.0], ["Ochre cottage", "basket", 2.6, 0.7, 0.0],
			["Elder", "bench", -3.4, 0.7, 180.0], ["Red house", "net_pile", 2.8, 0.8, 30.0]]:
		var plot := _town.plot(thing[0])
		var spot := plot.out(Vector2(thing[2], plot.size.y * 0.5 + thing[3]))
		if _town.from_lanes(spot) > 0.7:
			_put(thing[1], spot, plot.turn + thing[4])
	for title: String in ["Green cottage", "Red house", "Ochre cottage"]:
		var plot := _town.plot(title)
		MapScenes.play(self, MapScenes.Scene.FIREWOOD, plot.out(Vector2(0.0, -plot.size.y * 0.5 - 0.6)), plot.turn + 180.0)
	for plot in _town.plots:
		if not plot.yard.has_area():
			continue
		MapLinks.enclose(self, plot, MapLinks.Fence.PALES if plot.title in ["Elder", "White cottage"] else MapLinks.Fence.RAILS)
		var middle := plot.yard.get_center()
		if plot.title not in ["Old captain", "The Silver Pike"] and minf(plot.yard.size.x, plot.yard.size.y) > 3.2:
			MapLinks.garden(self, plot.out(middle), Vector2(minf(plot.yard.size.x - 1.6, 4.5), minf(plot.yard.size.y - 1.6, 3.4)), plot.turn, plot.title.length() % 3 as MapLinks.Crop)
	MapScenes.play(self, MapScenes.Scene.MENDING_NETS, Vector2(-17.0, 34.4), 180.0)
	MapScenes.play(self, MapScenes.Scene.QUARREL, Vector2(5.2, 45.0), 200.0) # About the weight.
	var road := _town.lane("Pass road").points
	var bar := int(road.size() * 0.72)
	var along := (road[bar + 1] - road[bar]).normalized()
	MapScenes.play(self, MapScenes.Scene.TOLL, road[bar], rad_to_deg(atan2(along.x, along.y))) # The Elder takes her share of the road too.
	var upper := _town.lane("Upper lane").points
	MapScenes.play(self, MapScenes.Scene.WOODCUTTING, upper[int(upper.size() * 0.6)] + Vector2(0.0, 3.6), 180.0)
	_put("rowboat", Vector2(47.0, 32.4), 32.0, 0.2, {"PAINT": Color("4f7078")}) # Pulled up on the beach.
	_stand("rowboat", _on_ground(Vector2(54.0, 34.6), -16.0, 0.58) * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO), {"PAINT": Color("9a4a35")}) # Keel up.
	for lane in _town.lanes: # Lamps every fifty steps, always on the side away from the lake.
		var since := 12.0
		for index in range(1, lane.points.size()):
			since += lane.points[index].distance_to(lane.points[index - 1])
			if since < 42.0:
				continue
			var across := (lane.points[index] - lane.points[index - 1]).normalized().orthogonal()
			across *= signf(across.y) if absf(across.y) > 0.2 else 1.0
			var spot := lane.points[index] + across * (lane.wide * 0.5 + 0.5)
			if not _town._in_a_house(spot, 0.8) and _town.from_lanes(spot) > 0.3:
				var lamp := add_light(MapLights.Kind.LANTERN, spot, rad_to_deg(atan2(-across.x, -across.y)))
				for light: OmniLight3D in lamp.find_children("*", "OmniLight3D", true, false):
					light.omni_range *= STREET_LAMP
				since = 0.0
	for lantern: Array in [[Vector2(3.6, 37.2), 0.0], [Vector2(121.5, -30.0), 90.0], [Vector2(104.0, 23.0), 45.0]]:
		add_light(MapLights.Kind.LANTERN, lantern[0], lantern[1])


## What eight years have not put away.
func _remember_the_night() -> void:
	var stones := TarnholmLand.WEST_END + Vector2(-9.0, -7.0) # Above the shore, their faces to the skerries.
	MapScenes.play(self, MapScenes.Scene.GRAVES, stones, 160.0)
	MapScenes.play(self, MapScenes.Scene.GRAVES, stones + Vector2(-4.6, 1.8), 168.0)
	MapScenes.play(self, MapScenes.Scene.VIGIL, Vector2(4.4, 35.2), 200.0) # By the pier. Somebody still waits.
	var rock := TarnholmLand.SKERRIES[0]
	for wreck: Array in [[Vector2(rock.x - 4.6, rock.y + 4.4), 40.0, 62.0, 0.2, Color("5f6a66")], [Vector2(rock.x + 9.4, rock.y - 3.0), 200.0, 148.0, 0.3, Color("6a5148")],
			[Vector2(97.5, -116.8), 120.0, 80.0, 0.1, Color("66705a")]]:
		var spot: Vector2 = wreck[0]
		var level := maxf(terrain.height_at(spot.x, spot.y), TarnholmLand.LEVEL - 0.35)
		_stand("rowboat", Transform3D(Basis(Vector3.UP, deg_to_rad(wreck[1])) * Basis(Vector3.BACK, deg_to_rad(wreck[2])) * Basis(Vector3.RIGHT, 0.14), Vector3(spot.x, level + wreck[3], spot.y)), {"PAINT": wreck[4]})
	_put("net_pile", Vector2(rock.x + 1.5, rock.y + 1.0), 30.0)


# --- Piers ---

func _build_piers() -> void:
	var main := MapPier.lay(self, Vector2(0.0, 37.0), Vector2(0.0, -24.0), 3.4)
	MapPier.lay(self, Vector2(0.0, -22.2), Vector2(-17.0, -22.2), 2.6)
	MapPier.lay(self, Vector2(0.0, -22.2), Vector2(17.0, -22.2), 2.6)
	MapPier.lay(self, Vector2(1.6, 4.0), Vector2(12.0, 4.0), 1.8)
	MapPier.lay(self, Vector2(-31.0, 19.7), Vector2(-31.0, -4.0), 2.2, TarnholmLand.LEVEL + 1.6)
	MapPier.lay(self, Vector2(31.0, 18.7), Vector2(31.0, -8.0), 2.6, TarnholmLand.LEVEL + 1.4)
	for thing: Array in [["crate", 40.0, 1.2, 5.0, 0.0], ["fish_crate", 40.0, 1.2, 9.0, 0.58], ["crate", 41.0, 1.15, 80.0, 0.0], ["barrel", 47.5, -1.3, 0.0, 0.0],
			["barrel", 48.2, -1.25, 0.0, 0.0], ["rope_coil", 53.0, 1.1, 0.0, 0.0], ["basket", 22.0, -1.25, 0.0, 0.0], ["fish_crate", 23.0, -1.2, 84.0, 0.0],
			["net_pile", 60.0, 0.4, 90.0, 0.0], ["crab_pot", 30.0, 1.2, 4.0, 0.0], ["crab_pot", 31.0, 1.25, -6.0, 0.0], ["crab_pot", 30.5, 1.2, 0.0, 0.45]]:
		_stand(thing[0], main.on_deck(thing[1], thing[2], thing[3], thing[4]))
	for ladder: Array in [[36.0, -1.84, 90.0], [50.0, 1.84, -90.0]]:
		_stand("ladder", main.on_deck(ladder[0], ladder[1], ladder[2]))
	for spot: Vector2 in [Vector2(44.0, 1.76), Vector2(33.0, -1.76)]:
		PropKit.stand(self, "harbor", "gull", main.on_deck(spot.x, spot.y, 60.0 * spot.y, 0.78))
	_stand("basket", main.on_deck(25.0, 1.35)) # At the empty berth: flowers are brought in it.
	add_sound("sea", Vector3(0.0, -0.5, -8.0), 0.35, 26.0)


func _build_square() -> void:
	_put("well", Vector2(-7.4, 39.4), 20.0)
	_put("stall", Vector2(8.6, 37.6), 190.0)
	_put("stall", Vector2(13.6, 38.2), 176.0)
	_put("anchor", Vector2(-4.6, 36.4), 200.0, -0.1)
	_put("basket", Vector2(10.9, 36.4))
	_put("fish_crate", Vector2(11.2, 39.2), 20.0)
	add_light(MapLights.Kind.CAMPFIRE, Vector2(-13.0, 36.4))
	_put("bench", Vector2(-13.0, 33.6), 180.0)
	_put("bench", Vector2(-16.0, 36.6), -90.0)


# --- Farther out ---

func _build_lighthouse() -> void:
	var plan: Array = TarnholmLand.HOUSES["Lighthouse"]
	var tower := buildings.add("Lighthouse", plan[0], plan[1], plan[2], MapBuilding.Style.STONE, Lighthouse.new()) as Lighthouse
	tower.why = WHY["Lighthouse"]
	tower.raise()
	tower.add_table(4, Vector2(0.0, 1.9), 0.0, 1.5)
	tower.add_shelves(2, Vector2(0.6, 2.7), 180.0, 1.2)

	var keeper := _house("Keeper", HarborHouse.new(Color("d5cfbf"), Color("7c3f32"), 1.6))
	keeper.door_color = Color("8c3f30")
	keeper.add_story([_door(0.0), _front(-2.3), _front(2.3), _left(0.0), _right(0.0)])
	keeper.add_chimney(Vector2(2.4, -2.1), Vector2(0.8, 0.7))
	keeper.furnish(0, HarborHouse.Room.HOME, Color("44606e"))
	_put("bench", TarnholmLand.LIGHTHOUSE + Vector2(-8.6, 6.0), 100.0)


func _build_islands() -> void:
	# The shrine: a ring of standing stones, some fallen, with old runes that still glow, around a great oak.
	var middle := TarnholmLand.SHRINE
	var stone := PaintKit.paint(colors.stone_color, PaintKit.Surface.STONE)
	for index in 11:
		var angle := index * TAU / 11.0 + 0.2
		var spot := middle + Vector2.from_angle(angle) * 10.5
		var tall := _random.randf_range(2.3, 3.6)
		var fallen := index in [3, 8]
		var turn := Basis(Vector3.UP, -angle + PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.46 if fallen else _random.randf_range(-0.09, 0.09)) * Basis(Vector3.BACK, _random.randf_range(-0.07, 0.07))
		var place := Transform3D(turn, terrain.ground(spot) + Vector3.UP * (0.25 if fallen else tall * 0.42))
		PaintKit.add_block(self, Vector3(_random.randf_range(0.9, 1.3), tall, 0.55), place, stone, _random)
		terrain.keep_clear(spot, 4.0, 1.0)
	for angle: float in [0.9, 3.1, 5.2]:
		add_light(MapLights.Kind.CRYSTAL, middle + Vector2.from_angle(angle) * 6.8)
	PaintKit.add_block(self, Vector3(1.7, 0.75, 1.0), Transform3D(Basis(Vector3.UP, 0.4), terrain.ground(middle + Vector2(2.4, 5.0)) + Vector3.UP * 0.3), stone, _random)
	MapPier.lay(self, middle + Vector2(4.0, 28.0), middle + Vector2(5.0, 46.0), 2.0)
	# The hermit's islet.
	var spot := TarnholmLand.HERMIT
	var hut := _house("Hermit", HarborHouse.new(Color("7c6a54"), Color("4c4f42")))
	hut.cladding = HarborHouse.Cladding.BATTENS
	hut.trim_color = Color("8f8068")
	hut.add_story([_door(0.0), _left(0.2), _right(0.6)], 3.0)
	hut.furnish(0, HarborHouse.Room.CABIN, Color("5a5f3a"))
	MapPier.lay(self, spot + Vector2(-4.0, 16.0), spot + Vector2(-5.0, 33.0), 1.8)
	add_light(MapLights.Kind.CAMPFIRE, spot + Vector2(-6.5, 5.0))
	_put("cauldron", spot + Vector2(-6.5, 5.0))
	_put("stool", spot + Vector2(-5.0, 6.2))
	_put("fish_rack", spot + Vector2(9.0, 4.0), 30.0)


## A boardwalk winds out through the reeds to a small platform for anglers.
func _build_marsh() -> void:
	var stops: Array[Vector2] = [Vector2(-123.0, 28.0), Vector2(-134.0, 12.0), Vector2(-129.0, -8.0), Vector2(-142.0, -24.0)]
	for index in stops.size() - 1:
		var way := (stops[index + 1] - stops[index]).normalized() * 0.7
		MapPier.lay(self, stops[index] - way, stops[index + 1] + way, 1.7, TarnholmLand.LEVEL + 0.75, 1 if index % 2 == 0 else 0)
	var end := MapPier.lay(self, stops[3] + Vector2(2.4, 1.6), stops[3] + Vector2(-2.6, -2.6), 4.6, TarnholmLand.LEVEL + 0.75)
	_stand("stool", end.on_deck(4.4, 0.8))
	_stand("basket", end.on_deck(4.2, -0.6))
	_stand("bench", end.on_deck(2.6, -1.8, 90.0))


func _build_lookout() -> void:
	var top := TarnholmLand.LOOKOUT
	_put("bench", top + Vector2(-1.0, 1.4), 205.0)
	add_light(MapLights.Kind.LANTERN, top + Vector2(2.6, 1.2), 20.0)


# --- On the water ---

func _moor_boats() -> void:
	var paints: Array[Color] = [Color("4f7078"), Color("9a4a35"), Color("6d7d52"), Color("b48a3e"), Color("c9c2ae")]
	var moored: Array[Array] = [ # Kind, place, turn and paint.
		# The first berth on the east side stays empty, and everybody knows why.
		[0, Vector2(-3.0, 5.0), 180.0], [0, Vector2(9.0, 6.2), 90.0], [0, Vector2(-3.0, -10.0), 4.0],
		[1, Vector2(-11.0, -25.2), 90.0], [1, Vector2(11.0, -25.2), -90.0], [0, Vector2(33.0, 2.0), 2.0], [0, Vector2(-32.9, 4.0), 0.0],
		[0, TarnholmLand.SHRINE + Vector2(7.0, 42.0), 0.0], [0, TarnholmLand.HERMIT + Vector2(-2.6, 29.0), 0.0], [0, Vector2(-145.0, -29.8), 60.0]]
	for index in moored.size():
		var boat := BOATS[moored[index][0]].instantiate() as Boat
		boat.position = Vector3(moored[index][1].x, TarnholmLand.LEVEL, moored[index][1].y)
		boat.rotation.y = deg_to_rad(moored[index][2])
		boat.paint = paints[index % paints.size()]
		if moored[index][0] == 1:
			boat.sail_color = Color("b06a4a") if index % 2 == 0 else Color("d8ccb0")
		add_child(boat)


## Red buoys along the end of the map, and small floats where nets lie.
func _mark_water() -> void:
	var line := terrain.trace(terrain.edge_distance, 0.95, 34.0)[0]
	for spot in line:
		if terrain.lake.from_shore(spot.x, spot.y) < -14.0:
			_float("marker_buoy", spot)
	for net: Array in [[Vector2(-48.0, -40.0), Vector2(-12.0, -62.0)], [Vector2(48.0, -52.0), Vector2(74.0, -84.0)]]:
		for index in 9:
			_float("float_buoy", (net[0] as Vector2).lerp(net[1], index / 8.0) + Vector2(sin(index * 1.3), cos(index * 2.1)) * 0.8)


func _float(model: String, spot: Vector2) -> void:
	PropKit.stand(self, "harbor", model, Transform3D(Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, _random.randf_range(-0.1, 0.1)),
		Vector3(spot.x, TarnholmLand.LEVEL, spot.y)))


## The old oak on the shrine island stands taller than any other tree.
func _plant_extras() -> void:
	var oak := GraphicTree.new()
	oak.position = terrain.ground(TarnholmLand.SHRINE) + Vector3.DOWN * 0.1
	oak.grow(map_seed + 900, 2.1, GraphicTree.Species.OAK, GraphicTree.tones_for(colors.leaf_colors[0], GraphicTree.Species.OAK), {})
	add_child(oak)
