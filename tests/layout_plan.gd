extends SceneTree
## Draws the plan of a map's buildings and lanes and says what makes it dull, before any detail is built.
## Takes a second or two for a land with a `settlement`; any other map must first be built.
## Usage: <godot> --headless --path . -s res://tests/layout_plan.gd -- hillfold
## Saves test_output/small/plan_<name>.png: north up, darker is lower, lines every metre of height.
## Houses are colored from old (red) to young (yellow), and their front is a pale line.

const Places := preload("res://tests/places.gd")
const DOTS: int = 6 # To a metre.


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var title: String = OS.get_cmdline_user_args()[0]
	var scene: String = Places.ROOMS.get(title.capitalize(), "res://maps/%s/%s.tscn" % [title, title])
	if not ResourceLoader.exists(scene):
		print("There is no map called ", title)
		quit(1)
		return
	var map := (load(scene) as PackedScene).instantiate() as GameMap
	var land := map._make_land()
	var houses: Array[LayoutCheck.House]
	if land.settlement == null:
		root.add_child(map)
		await process_frame
		land = map.terrain
		houses = LayoutCheck.from_map(map)
	else:
		houses = LayoutCheck.from_plan(land.settlement)
	for one in houses:
		print("%-18s at %4.0f, %4.0f  turned %4.0f  level %5.1f  %s" % [one.title, one.spot.x, one.spot.y, one.turn, one.level, one.why])
	var said := LayoutCheck.problems(houses, land.settlement)
	for line in said:
		print("LOOK  ", line)
	if said.is_empty():
		print("LOOK  nothing dull about this plan")
	_draw(land, houses, title)
	map.free()
	quit()


func _draw(land: MapLand, houses: Array[LayoutCheck.House], title: String) -> void:
	var area := Rect2(houses[0].spot if not houses.is_empty() else Vector2.ZERO, Vector2.ZERO)
	for one in houses:
		if houses.size() < 3 or one.spot.length() < 130.0:
			area = area.expand(one.spot)
	area = area.grow(18.0).intersection(Rect2(-land.size_x * 0.5, -land.size_z * 0.5, land.size_x, land.size_z))
	var dots := DOTS if area.size.x < 170.0 else 4
	var picture := Image.create_empty(int(area.size.x) * dots, int(area.size.y) * dots, false, Image.FORMAT_RGB8)
	var town := land.settlement
	for y in range(0, picture.get_height(), 2):
		for x in range(0, picture.get_width(), 2):
			var spot := area.position + Vector2(x, y) / dots
			var height := land.height_at(spot.x, spot.y)
			var color := Color(0.42, 0.52, 0.34).lerp(Color(0.8, 0.82, 0.66), clampf(height / 14.0, 0.0, 1.0))
			if land.has_water(spot.y) and land.from_water(spot.x, spot.y) < 3.0:
				color = Color(0.32, 0.52, 0.62)
			elif land.edge_distance(spot.x, spot.y) > 0.9 or land.from_drop(spot.x, spot.y) < 2.5:
				color = Color(0.35, 0.34, 0.36)
			elif land.is_bare(spot):
				color = Color(0.72, 0.6, 0.44)
			if floorf(height) != floorf(land.height_at(spot.x + 0.4, spot.y)) or floorf(height) != floorf(land.height_at(spot.x, spot.y + 0.4)):
				color = color.darkened(0.18)
			picture.fill_rect(Rect2i(x, y, 2, 2), color)
	for index in houses.size():
		var one := houses[index]
		var half := one.size * 0.5
		if town != null and town.plots[index].yard.has_area():
			_box(picture, area, dots, one, town.plots[index].yard, Color(0.5, 0.68, 0.36))
		_box(picture, area, dots, one, Rect2(-half, one.size), Color(0.7, 0.2, 0.16).lerp(Color(0.95, 0.8, 0.3), index / float(houses.size())))
		_box(picture, area, dots, one, Rect2(-half.x, half.y - 0.5, one.size.x, 0.5), Color(0.98, 0.96, 0.9))
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	picture.save_png("res://test_output/small/plan_%s.png" % title)
	print("Saved test_output/small/plan_%s.png" % title)


func _box(picture: Image, area: Rect2, dots: int, one: LayoutCheck.House, box: Rect2, color: Color) -> void:
	for x in ceili(box.size.x * dots * 1.5):
		for y in ceili(box.size.y * dots * 1.5):
			var at := box.position + Vector2(x, y) / (dots * 1.5)
			var dot := Vector2i(((one.spot + at.rotated(-deg_to_rad(one.turn))) - area.position) * dots)
			if Rect2i(Vector2i.ZERO, picture.get_size()).has_point(dot):
				picture.set_pixelv(dot, color)
