class_name ArchHouse
extends MapBuilding
## A gateway: an arch of stone over a lane, with rooms above it if it has more than one story. The ground story is the
## passage, so its openings are ignored. Nobody can get upstairs unless a joined neighbor lets them.
## `buildings.add("Gate", spot, turn, Vector2(6.4, 4.0), MapBuilding.Style.TIMBER, ArchHouse.new(3.0))`. The lane runs from
## its FRONT to its BACK. Stand it over a lane from a Settlement with `ArchHouse.over`.

var way_wide: float
var way_tall: float


func _init(wide: float = 3.0, tall: float = 3.0) -> void:
	way_wide = wide
	way_tall = tall


## Raises one across a lane, `share` of the way along it.
static func over(map: GameMap, title: String, lane: Settlement.Lane, share: float, size: Vector2, kind: Style = Style.TIMBER, wide: float = 3.0) -> ArchHouse:
	var at := clampi(roundi(share * (lane.points.size() - 1)), 1, lane.points.size() - 2)
	var way := (lane.points[at + 1] - lane.points[at - 1]).normalized()
	return map.buildings.add(title, lane.points[at], rad_to_deg(atan2(way.x, way.y)), size, kind, ArchHouse.new(wide)) as ArchHouse


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, kind: Style) -> void:
	super(map, spot, turn, plan, kind)
	var lowest := position.y + _bottom
	position.y = map.terrain.height_at(spot.x, spot.y)
	_bottom = lowest - position.y
	for end: float in [-1.0, 1.0]:
		for step in 5:
			var out := transform * Vector3(0.0, 0.0, end * (plan.y * 0.5 + step * 0.5))
			map.terrain.keep_clear(Vector2(out.x, out.z), 3.0, way_wide * 0.5)
	map.ways.append(PackedVector3Array([_foot(plan.y * 0.5 + 1.2), _foot(-plan.y * 0.5 - 1.2)]))


func _foot(z: float) -> Vector3:
	var there := transform * Vector3(0.0, 0.0, z)
	there.y = _map.terrain.height_at(there.x, there.z)
	return there


func is_plain() -> bool:
	return false


func _lay_foundation() -> void:
	pass


## Where houses are whole models and there is an arch among them, the lane runs under that instead.
func finish() -> void:
	if kit == null or kit.town == "" or not _map.buildings.town_models().has_piece(kit.town + "_arch"):
		super()
		return
	var arch := kit.town + "_arch"
	var wide := (way_wide + 1.6) / TownModels.box_of("street", arch).size.x
	add_child(_body)
	_map.buildings.town_models().raise("street", arch, Transform3D(Basis.from_scale(Vector3.ONE * maxf(wide, 0.8)), Vector3.ZERO), kit, self, _body, transform)


func _raise_story(level: int) -> void:
	if level > 0:
		super(level)
		return
	var tall := levels[1]
	var stone := [stone_color, masonry if style != Style.ADOBE else PaintKit.Surface.CLAY]
	var pier := (size.x - way_wide) * 0.5
	var radius := way_wide * 0.5
	var spring := way_tall - radius
	if pier < 0.5 or way_tall > tall - SLAB - 0.1:
		push_error("%s: the arch needs piers of 0.5 m and a story taller than %.1f m" % [name, way_tall + SLAB])
	for end: float in [-1.0, 1.0]:
		var middle := Vector3(end * (way_wide + pier) * 0.5, (tall + _bottom) * 0.5, 0.0)
		_add(Transform3D(Basis(), middle), Vector3(pier, tall - _bottom, size.y), stone[0], stone[1], -1)
		_solid(Transform3D(Basis(), middle), Vector3(pier, tall - _bottom, size.y))
		_put(Transform3D.IDENTITY, Vector3(end * (radius + 0.02), spring, 0.0), Vector3(0.3, 0.16, size.y + 0.12), stone_color.lightened(0.14), PaintKit.Surface.STONE, -1, false)
	for index in 14: # What fills the space between the arch and the floor above.
		var x := (index + 0.5) / 14.0 * way_wide - radius
		var low := spring + sqrt(maxf(radius * radius - x * x, 0.0))
		_add(Transform3D(Basis(), Vector3(x, (low + tall) * 0.5, 0.0)), Vector3(way_wide / 14.0 + 0.005, tall - low, size.y), stone[0], stone[1], -1)
	_solid(Transform3D(Basis(), Vector3(0.0, (way_tall + tall) * 0.5, 0.0)), Vector3(way_wide, tall - way_tall, size.y))
	for index in 13: # Cut stones around it, the keystone a little longer.
		var angle := PI * (index + 0.5) / 13.0
		var long := 0.52 if index == 6 else 0.4
		var out := Vector3(cos(angle), sin(angle), 0.0)
		for side: float in [-1.0, 1.0]:
			var place := Transform3D(Basis(Vector3.BACK, angle - PI * 0.5), out * (radius + long * 0.5 - 0.05) + Vector3(0.0, spring, side * size.y * 0.5))
			_put(place, Vector3.ZERO, Vector3(PI * radius / 13.0 * 1.12, long, 0.16), stone_color.lightened(_random.randf_range(0.06, 0.18)), PaintKit.Surface.STONE, -1, false)
