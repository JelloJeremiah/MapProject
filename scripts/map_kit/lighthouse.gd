class_name Lighthouse
extends MapBuilding
## A lighthouse people can climb: whitewashed stone with painted bands, a gallery on top and a turning light after dark.
## Add it with `buildings.add("Lighthouse", spot, turn, Vector2(6.4, 6.4), MapBuilding.Style.STONE, Lighthouse.new())` and
## then `raise()`.

const TALL: float = 2.8 # Each story. Its stairs just fit a tower 6.4 metres wide.

var band_color := Color("9c4433")
var white_color := Color("d9d4c6")


func raise(stories: int = 5) -> void:
	roof = Roof.FLAT
	wall_color = white_color
	stone_color = Color("aaa396")
	door_color = band_color
	for level in stories:
		var side := Wall.LEFT if level % 2 == 1 else Wall.RIGHT # The free wall, across from the stairs.
		var openings := [MapBuilding.window(side, 0.0, 0.7, 1.1), MapBuilding.window(Wall.FRONT if level % 2 == 1 else Wall.BACK, 0.0, 0.7, 1.1)]
		if level == 0:
			openings.append(MapBuilding.door(Wall.FRONT))
		add_story(openings, TALL)
	for level in stories:
		var way := -1.0 if level % 2 == 0 else 1.0
		add_stairs(level, Vector2(way * 2.2, way * -1.95), Vector2(0.0, way))
	for level in range(0, stories, 2):
		add_lamp(level, Vector2(0.0, 0.4))


func finish() -> void:
	var lamp := LighthouseLamp.new()
	lamp.position = Vector3.UP * (levels[-1] + 2.5)
	add_child(lamp)
	PropKit.stand(self, "harbor", "lamp_house", Transform3D(Basis(), Vector3.UP * (levels[-1] + 0.9)), {}, _body)
	_add(Transform3D(Basis(), Vector3.UP * (levels[-1] + 0.45)), Vector3(2.5, 0.92, 2.5), white_color, masonry)
	_solid(Transform3D(Basis(), Vector3.UP * (levels[-1] + 0.45)), Vector3(2.5, 0.92, 2.5))
	super()


func _outside(level: int) -> Array:
	return [band_color if level % 2 == 1 and level < _stories.size() else white_color, masonry]


## A plain gallery with an iron railing instead of battlements.
func _build_parapet() -> void:
	var level := levels.size() - 1
	for side: Wall in Wall.values():
		var line := _wall_line(side, level)
		var length := size.x if side <= Wall.BACK else size.y
		_put(line, Vector3(0.0, 0.03, 0.12), Vector3(length + 0.44, 0.24, THICK + 0.26), white_color, PaintKit.Surface.STONE, -1, false)
		_put(line, Vector3(0.0, -0.2, 0.08), Vector3(length + 0.26, 0.22, THICK + 0.14), band_color, PaintKit.Surface.STONE, -1, false)
		for up: float in [0.6, 1.1]:
			_put(line, Vector3(0.0, up, 0.1), Vector3(length + 0.1, 0.045, 0.045), Color("3b4446"), PaintKit.Surface.METAL, 0, false)
		var posts := roundi(length / 0.9)
		for index in posts:
			_put(line, Vector3(((index + 0.5) / posts - 0.5) * length, 0.6, 0.1), Vector3(0.045, 1.05, 0.045), Color("3b4446"), PaintKit.Surface.METAL, 1, false)
		_solid(line * Transform3D(Basis(), Vector3(0.0, 0.6, 0.1)), Vector3(length + 0.2, 1.2, 0.14))
