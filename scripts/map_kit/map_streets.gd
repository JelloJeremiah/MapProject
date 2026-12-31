class_name MapStreets
extends Node3D
## Makes streets out of a settlement's lanes, for styles that name a `town`: curbs along both sides, lamps, and between them
## what people of that style leave in a street. The paving itself is painted by the ground (`GameMap._build_ground`).
## `MapLinks.join_up` calls it, so a map need not.

const LAMPS_APART: float = 15.0
const CURB: float = 1.0
## What stands between the lamps, by `BuildStyle.town`. All are models in props/towns/street.
const THINGS: Dictionary[String, Array] = {
	"steam": ["steam_crates", "steam_standpipe", "steam_pump", "steam_crates", "steam_stall"],
	"brass": ["brass_planter", "brass_bench", "brass_clock", "brass_planter", "brass_bench"],
	"future": ["future_planter", "future_bench", "future_post", "future_planter"]}
## What stands in the middle of a square.
const HEARTS: Dictionary[String, String] = {"steam": "steam_pump", "brass": "brass_fountain", "future": "future_planter"}

var _map: GameMap
var _town: Settlement
var _style: BuildStyle
var _models: TownModels
var _random := RandomNumberGenerator.new()
var _curbs: Array[Transform3D] = []


static func lay(map: GameMap, town: Settlement) -> void:
	var style := map.buildings.style_at(town.heart)
	if style == null or style.town == "":
		return
	var made := MapStreets.new()
	made.name = "Streets"
	made._map = map
	made._town = town
	made._style = style
	made._models = map.buildings.town_models()
	made._random.seed = map.map_seed + 77
	map.add_child(made)
	for lane in town.lanes:
		made._edge(lane)
		made._furnish(lane)
	made._edge_square()
	made._models.scatter("street", style.town + "_kerb", made._curbs, style, 120.0)


## Something in place of a well or a statue. False without such a style.
static func centerpiece(map: GameMap, spot: Vector2) -> bool:
	var style := map.buildings.style_at(spot)
	if style == null or style.town == "":
		return false
	map.buildings.town_models().stand(HEARTS[style.town], spot, 0.0, style)
	return true


## One thing of the street at a place, for scenes that would not suit the style.
static func something(map: GameMap, spot: Vector2, turn: float) -> void:
	var style := map.buildings.style_at(spot)
	var things: Array = THINGS[style.town]
	map.buildings.town_models().stand(things[absi(hash(spot.round())) % things.size()], spot, turn, style)


# --- Curbs ---

func _edge(lane: Settlement.Lane) -> void:
	for side: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		for index in lane.points.size():
			var way := (lane.points[mini(index + 1, lane.points.size() - 1)] - lane.points[maxi(index - 1, 0)]).normalized()
			line.append(lane.points[index] + way.orthogonal() * side * (lane.wide * 0.5 + 0.12))
		_run(line, lane)


func _edge_square() -> void:
	var line := PackedVector2Array()
	for step in 65:
		line.append(_town.heart + Vector2.from_angle(step * TAU / 64.0) * _town.square)
	if _town.square > 0.0:
		_run(line, null)


## Stones of one metre along a line, left out where it crosses another lane, water or the square.
func _run(line: PackedVector2Array, own: Settlement.Lane) -> void:
	var land := _map.terrain
	var even := _town._even(line, CURB)
	var run: Array[Transform3D] = []
	for index in even.size() - 1:
		var a := even[index]
		var b := even[index + 1]
		var middle := a.lerp(b, 0.5)
		if _town.is_wet(middle) or (own != null and middle.distance_to(_town.heart) < _town.square + 0.2) or _town._in_a_house(middle, 0.2):
			_keep(run)
			continue
		var crossed := false
		for lane in _town.lanes:
			if lane != own and _town.from_lane(lane, middle) < 0.05:
				crossed = true
		if crossed or a.distance_to(b) < 0.3:
			_keep(run)
			continue
		var from := land.ground(a)
		var to := land.ground(b)
		if absf(from.y - to.y) > 0.5: # Steps have edges of their own.
			continue
		var x := (to - from)
		var z := x.cross(Vector3.UP).normalized()
		run.append(Transform3D(Basis(x, z.cross(x.normalized()), z), (from + to) * 0.5))
	_keep(run)


## One or two stones on their own look forgotten.
func _keep(run: Array[Transform3D]) -> void:
	if run.size() > 3:
		_curbs.append_array(run)
	run.clear()


# --- What stands along them ---

func _furnish(lane: Settlement.Lane) -> void:
	var things: Array = THINGS[_style.town]
	var side := 1.0 if _random.randf() < 0.5 else -1.0
	var gone := LAMPS_APART * 0.5
	var next := _random.randi() % things.size()
	var last := Vector3.INF
	var lamps := true
	for index in range(1, lane.points.size() - 1):
		gone += lane.points[index].distance_to(lane.points[index - 1])
		if gone < LAMPS_APART * 0.5:
			continue
		var way := (lane.points[index + 1] - lane.points[index - 1]).normalized()
		var title: String = _style.town + "_lamp" if lamps else things[next % things.size()]
		var reach := TownModels.box_of("street", title).size.y * 0.5
		for flip: float in [1.0, -1.0]:
			var out := way.orthogonal() * side * flip
			var spot := lane.points[index] + out * (lane.wide * 0.5 + 0.35 + (0.2 if lamps else reach))
			if not _is_free(spot, 0.3 if lamps else reach + 0.5):
				continue
			var turn := rad_to_deg(atan2(-out.x, -out.y)) # Its front faces the street.
			if not lamps:
				_models.stand(title, spot, turn, _style)
			elif not _models.stand_lamp(spot, turn, _style, LAMPS_APART * 0.7):
				continue
			if lamps and _style.town == "steam":
				var top := _map.terrain.ground(spot) + Vector3.UP * 3.9
				if last != Vector3.INF and last.distance_to(top) < 30.0:
					_hang_cable(last, top)
				last = top
			if not lamps:
				next += 1
			lamps = not lamps
			side = -side * flip
			gone = 0.0
			break


func _is_free(spot: Vector2, reach: float) -> bool:
	var land := _map.terrain
	if _town.is_wet(spot) or _town._in_a_house(spot, reach) or _town.from_lanes(spot) < 0.1 or land.from_drop(spot.x, spot.y) < 3.0:
		return false
	if spot.distance_to(_town.heart) < _town.square * 0.6:
		return false
	for plot in _town.plots: # The way to a door stays open.
		if spot.distance_to(plot.out(Vector2(0.0, plot.size.y * 0.5 + 1.2))) < reach + 1.5:
			return false
	for one in _map.buildings.all: # Nothing stands in a gateway.
		if one is ArchHouse and spot.distance_to(Vector2(one.position.x, one.position.z)) < reach + one.size.x * 0.5 + 0.6:
			return false
	for told in _town.told:
		if spot.distance_to(told) < reach + 2.4:
			return false
	var level := land.height_at(spot.x, spot.y)
	for way: Vector2 in [Vector2(reach, 0.0), Vector2(-reach, 0.0), Vector2(0.0, reach), Vector2(0.0, -reach)]:
		if absf(land.height_at(spot.x + way.x, spot.y + way.y) - level) > 0.12 + reach * 0.16:
			return false
	_town.told.append(spot)
	return true


## A sagging wire from lamp to lamp.
func _hang_cable(from: Vector3, to: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (to - from).cross(Vector3.UP).normalized() * 0.018
	var before := from
	for step in range(1, 13):
		var share := step / 12.0
		var here := from.lerp(to, share) + Vector3.DOWN * sin(share * PI) * from.distance_to(to) * 0.045
		var ring := [side, Vector3.UP * 0.026, -side, Vector3.DOWN * 0.026]
		for face in 4:
			var a: Vector3 = ring[face]
			var b: Vector3 = ring[(face + 1) % 4]
			for corner: Vector3 in [before + a, here + a, here + b, before + a, here + b, before + b]:
				tool.set_normal((a + b).normalized())
				tool.add_vertex(corner)
		before = here
	PaintKit.add_mesh(self, tool.commit(), PaintKit.paint(Color("2e2b29"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
