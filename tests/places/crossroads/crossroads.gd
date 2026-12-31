class_name CrossroadsMap
extends GameMap
## An inn, a watchtower, a cabin and a clay house where two roads meet.
## It shows how to make buildings with several floors: copy one and change it.


func _make_land() -> MapLand:
	return CrossroadsLand.new(map_seed)


func _build_landmarks() -> void:
	_build_inn()
	_build_tower()
	_build_cabin()
	_build_clay_house()
	add_light(MapLights.Kind.LANTERN, Vector2(-3.2, -1.2), 180.0)
	add_light(MapLights.Kind.CAMPFIRE, Vector2(8.0, 11.0))
	add_light(MapLights.Kind.TORCH, Vector2(14.0, -8.0))


## Four floors: a common room, three bedrooms with a balcony, a dormitory and an attic.
func _build_inn() -> void:
	var inn := buildings.add("Inn", Vector2(0.0, -8.0), 0.0, Vector2(13.0, 9.0), MapBuilding.Style.TIMBER)
	inn.add_story([
		MapBuilding.door(MapBuilding.Wall.FRONT, 0.0, 1.4, 2.3, true),
		MapBuilding.window(MapBuilding.Wall.FRONT, -3.9, 1.7), MapBuilding.window(MapBuilding.Wall.FRONT, 3.9, 1.7),
		MapBuilding.window(MapBuilding.Wall.LEFT, 0.8, 1.4), MapBuilding.window(MapBuilding.Wall.RIGHT, -2.4),
		MapBuilding.door(MapBuilding.Wall.BACK, -3.6)])
	inn.add_story([
		MapBuilding.door(MapBuilding.Wall.FRONT, 0.0),
		MapBuilding.window(MapBuilding.Wall.FRONT, -4.3, 1.4), MapBuilding.window(MapBuilding.Wall.FRONT, 4.3, 1.4),
		MapBuilding.window(MapBuilding.Wall.LEFT, 1.8), MapBuilding.window(MapBuilding.Wall.LEFT, -2.4), MapBuilding.window(MapBuilding.Wall.RIGHT, -2.4),
		MapBuilding.window(MapBuilding.Wall.BACK, 0.6)])
	inn.add_story([
		MapBuilding.window(MapBuilding.Wall.FRONT, -4.0), MapBuilding.window(MapBuilding.Wall.FRONT, 0.0, 1.6), MapBuilding.window(MapBuilding.Wall.FRONT, 4.0),
		MapBuilding.window(MapBuilding.Wall.LEFT, 0.0, 1.4), MapBuilding.window(MapBuilding.Wall.RIGHT, -2.4),
		MapBuilding.window(MapBuilding.Wall.BACK, -3.0), MapBuilding.window(MapBuilding.Wall.BACK, 3.0)], 3.0)
	inn.add_stairs(0, Vector2(-5.35, -3.6), Vector2.RIGHT)
	inn.add_stairs(1, Vector2(0.0, -3.6), Vector2.RIGHT)
	inn.add_stairs(2, Vector2(2.5, 0.2), Vector2.LEFT)
	inn.add_balcony(1, MapBuilding.Wall.FRONT, 0.0, 3.6)
	inn.add_chimney(Vector2(5.8, 0.4), Vector2(0.75, 1.5))
	# The common room.
	inn.add_table(0, Vector2(-3.9, 2.4))
	inn.add_table(0, Vector2(3.6, 2.4))
	inn.add_table(0, Vector2(-3.9, -0.6), 0.0, 2.2)
	inn.add_shelves(0, Vector2(1.5, -3.95), 0.0, 2.0)
	inn.add_lamp(0, Vector2(-3.2, 0.9))
	inn.add_lamp(0, Vector2(3.2, 0.9))
	# Three bedrooms along the front.
	inn.add_inner_wall(1, Vector2(-6.4, -1.0), Vector2(6.4, -1.0), [
		MapBuilding.door(MapBuilding.Wall.FRONT, -3.4, 1.05, 2.1), MapBuilding.door(MapBuilding.Wall.FRONT, 0.0, 1.05, 2.1),
		MapBuilding.door(MapBuilding.Wall.FRONT, 3.4, 1.05, 2.1)])
	for x: float in [-2.2, 2.2]:
		inn.add_inner_wall(1, Vector2(x, -0.92), Vector2(x, 4.18))
	inn.add_bed(1, Vector2(-5.7, 0.4))
	inn.add_bed(1, Vector2(1.5, 0.3), 0.0, Color("3f5a66"))
	inn.add_bed(1, Vector2(4.9, 3.0), 90.0, Color("5a6a3f"))
	inn.add_lamp(1, Vector2(-4.4, 1.8))
	inn.add_lamp(1, Vector2(-1.0, -2.0))
	inn.add_lamp(1, Vector2(4.2, 1.6))
	for x: float in [-5.4, -3.2, 3.4, 5.2]:
		inn.add_bed(2, Vector2(x, 3.1), 180.0, Color("6a5a4a"))
	inn.add_lamp(2, Vector2(-3.6, 0.0))
	inn.add_shelves(3, Vector2(-5.9, 0.0), 90.0)
	inn.add_lamp(3, Vector2(-3.4, 0.0))


## Three rooms, one above another, and a terrace to look out from.
func _build_tower() -> void:
	var tower := buildings.add("Tower", Vector2(20.0, -14.0), -30.0, Vector2(7.5, 7.5), MapBuilding.Style.STONE)
	tower.roof = MapBuilding.Roof.FLAT
	tower.add_story([MapBuilding.door(MapBuilding.Wall.FRONT), MapBuilding.window(MapBuilding.Wall.LEFT, 1.2, 0.6, 1.3)])
	tower.add_story([MapBuilding.window(MapBuilding.Wall.FRONT, 0.0, 0.6, 1.3), MapBuilding.window(MapBuilding.Wall.LEFT, 0.0, 0.6, 1.3)])
	tower.add_story([MapBuilding.window(MapBuilding.Wall.BACK, 0.0, 0.6, 1.3), MapBuilding.window(MapBuilding.Wall.LEFT, 0.0, 0.6, 1.3),
		MapBuilding.window(MapBuilding.Wall.RIGHT, 0.0, 0.6, 1.3)])
	tower.add_stairs(0, Vector2(-2.6, -2.87), Vector2.RIGHT)
	tower.add_stairs(1, Vector2(2.87, -1.9), Vector2.DOWN)
	tower.add_stairs(2, Vector2(1.8, 2.87), Vector2.LEFT)
	tower.add_table(0, Vector2(-1.2, 0.6), 90.0)
	tower.add_shelves(1, Vector2(-3.25, 1.8), 90.0)
	tower.add_bed(2, Vector2(-0.4, -2.3), 90.0, Color("6a3540"))
	for level in 3:
		tower.add_lamp(level, Vector2(-0.4, 0.0))


func _build_cabin() -> void:
	var cabin := buildings.add("Cabin", Vector2(-19.0, 2.0), 70.0, Vector2(6.5, 5.0), MapBuilding.Style.WOOD)
	cabin.wear = 2.0
	cabin.add_story([MapBuilding.door(MapBuilding.Wall.FRONT, -1.2), MapBuilding.window(MapBuilding.Wall.FRONT, 1.2),
		MapBuilding.window(MapBuilding.Wall.RIGHT), MapBuilding.window(MapBuilding.Wall.BACK, -1.0)], 2.9)
	cabin.add_chimney(Vector2(-2.6, -0.6), Vector2(0.7, 1.2))
	cabin.add_bed(0, Vector2(2.3, -1.0))
	cabin.add_table(0, Vector2(-0.4, -0.9), 0.0, 1.3)
	cabin.add_lamp(0, Vector2(0.2, 0.4))


func _build_clay_house() -> void:
	var house := buildings.add("ClayHouse", Vector2(18.0, 7.0), -90.0, Vector2(7.4, 6.6), MapBuilding.Style.ADOBE)
	house.add_story([MapBuilding.door(MapBuilding.Wall.FRONT, 0.6), MapBuilding.window(MapBuilding.Wall.FRONT, -1.5, 0.8, 0.9, 1.1),
		MapBuilding.window(MapBuilding.Wall.LEFT, 0.6, 0.8, 0.9, 1.1)])
	house.add_stairs(0, Vector2(-2.4, -2.38), Vector2.RIGHT)
	house.add_table(0, Vector2(-1.4, 1.2), 0.0, 1.4)
	house.add_shelves(0, Vector2(3.15, 1.4), -90.0)
	house.add_lamp(0, Vector2(0.4, 0.6))
