class_name MapBuildings
extends Node3D
## Every building on a map that people can walk into. Maps add them in `_build_landmarks`:
## see maps/tarnholm/tarnholm.gd for an inn with two floors, wooden houses and a lighthouse with five.

var all: Array[MapBuilding] = []

var _map: GameMap
var _models: TownModels
var _edge_look: ShaderMaterial
var _quarters: Array[Array] = [] # Middle and reach, and the style there.


func build(map: GameMap) -> void:
	_map = map


## Gives everything within `reach` metres of a place another style than the rest of the map: a rich quarter, or a foreign one.
## Call it before adding the houses there.
func add_quarter(middle: Vector2, reach: float, style: BuildStyle) -> void:
	_quarters.append([Vector3(middle.x, middle.y, reach), style])


## How people build at a place, or null on a map that has no style.
func style_at(spot: Vector2) -> BuildStyle:
	for one in _quarters:
		if spot.distance_to(Vector2(one[0].x, one[0].y)) < one[0].z:
			return one[1]
	return _map.building_style


## The whole models of styles that name a `town`.
func town_models() -> TownModels:
	if _models == null:
		_models = TownModels.new()
		_models.build(_map)
	return _models


## The material of worn edges on houses made from boxes (EdgeStrips).
func edge_look() -> ShaderMaterial:
	if _edge_look == null:
		_edge_look = TownModels.edges_like(TownModels.plain_look(), _map.edge_wear)
		_edge_look.set_shader_parameter(&"soot", 0.0)
	return _edge_look


## Whether houses at a place are whole models, which bring their own rooms, sheds and furniture.
func has_town(spot: Vector2) -> bool:
	var style := style_at(spot)
	return style != null and style.town != ""


## A building with its middle at x and z on the map, and `size` metres wide and deep.
## Its FRONT faces south, or is turned by `turn` degrees: 90 east, 180 north, -90 west.
## It stands level on uneven ground, with a foundation and steps to its doors.
## A map with a look of its own can pass its own kind of MapBuilding as `made` (see maps/granvale/granvale_shop.gd).
func add(title: String, spot: Vector2, turn: float, size: Vector2, style: MapBuilding.Style = MapBuilding.Style.LOCAL, made: MapBuilding = null) -> MapBuilding:
	if has_town(spot) and (made == null or made is RuinHouse):
		made = ModelHouse.new()
	elif made == null:
		made = MapBuilding.new()
	made.name = title
	made.set_up(_map, spot, deg_to_rad(turn), size, style)
	add_child(made)
	all.append(made)
	return made


## A building on its plot in a Settlement: right place, right size, and grown together with the neighbor it leans on.
## `part` is the piece of the plot it fills, in the plot's own metres from its middle (y toward the front), if a wing or
## a lean-to is to have the rest.
func settle(plot: Settlement.Plot, style: MapBuilding.Style = MapBuilding.Style.LOCAL, made: MapBuilding = null, part: Rect2 = Rect2()) -> MapBuilding:
	var whole := has_town(plot.spot) and (made == null or made is RuinHouse)
	if whole or not part.has_area():
		part = Rect2(plot.size * -0.5, plot.size)
	if whole:
		made = ModelHouse.new()
		(made as ModelHouse).model = plot.model
	elif made == null:
		made = MapBuilding.new()
	made.wealth = plot.wealth
	made.purpose = plot.purpose
	var house := add(plot.title, plot.out(part.get_center()), plot.turn, part.size, style, made)
	house.why = plot.why
	for side in plot.joined:
		house.joined.append(side as MapBuilding.Wall)
	if not plot.joined.is_empty():
		house._jetty = 0.0 # Its upper floors would grow into the neighbor.
	return house


## Called by GameMap once the landmarks are described. False if the map has no buildings.
func finish() -> bool:
	for one in all:
		one.finish()
	if _models != null:
		_models.finish()
		_map.add_child(_models)
	if all.is_empty():
		return false
	add_to_group(&"roofs")
	return true


## The insides nearest to a place, for keeping rain and snow out. See MapBuilding.dry_space.
func nearest_dry(place: Vector3, count: int) -> Array[Transform3D]:
	var near := all.duplicate()
	near.sort_custom(func(a: MapBuilding, b: MapBuilding) -> bool:
		return a.position.distance_squared_to(place) < b.position.distance_squared_to(place))
	var spaces: Array[Transform3D] = []
	for one: MapBuilding in near.slice(0, count):
		spaces.append(one.dry_space())
	return spaces
