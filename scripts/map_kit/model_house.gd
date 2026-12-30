class_name ModelHouse
extends MapBuilding
## A house that was modeled whole (see TownModels). It answers everything a MapBuilding answers, but what a map says about
## stories, stairs, wings and furniture is not needed: the model brings its own. So a map written for the building kit works
## with it unchanged. `buildings.settle` and `buildings.add` return one by themselves where the style names a `town`.

var model: String = ""
var tall: float = 6.0

var _shift := Transform3D() # From the model's own metres to the middle of its plan.


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, kind: Style) -> void:
	var town := map.buildings.style_at(spot).town
	var models := map.buildings.town_models()
	if model == "":
		model = TownModels.choose(town, purpose, wealth, plan * 1.12, models.used, absi(hash(spot.round())) % 100 / 100.0)
	models.used[model] = models.used.get(model, 0) + 1
	var box := TownModels.box_of(town, model)
	_shift.origin = Vector3(-box.get_center().x, 0.0, -box.get_center().y)
	tall = TownModels.notes(town)[model].tall
	super(map, spot, turn, box.size, kind)
	stone_color = kit.paving_color.darkened(0.08) # Of the steps at its door.
	_jetty = 0.0


func finish() -> void:
	var list: Dictionary = TownModels.notes(kit.town)[model]
	_stories = [[]]
	levels = [0.0]
	for one: Dictionary in list.get("doors", []):
		_hang(one)
	if doors.is_empty(): # A gate wide open.
		_stories[0].append(gap(Wall.FRONT, _shift.origin.x, 2.6))
	_body.set_meta(&"footing", "rock")
	_map.buildings.town_models().raise(kit.town, model, _shift, kit, self, _body, transform)
	add_child(_body)
	_lay_foundation()
	for look in _tools:
		PaintKit.add_mesh(self, _tools[look].commit(), look)
	_tools.clear()


func _hang(one: Dictionary) -> void:
	var place := _shift * TownModels.place_of(one.at)
	var leaf := MapDoor.new()
	leaf.transform = place
	leaf.skin = kit.door
	leaf.rust = kit.rust * 0.7
	leaf.build(Vector2(one.size[0], one.size[1]), door_color if leaf.skin != "" else _wood_like(door_color, 0.37), one.open, _random)
	add_child(leaf)
	doors.append(leaf)
	var side := Wall.FRONT
	for other: Wall in [Wall.BACK, Wall.LEFT, Wall.RIGHT]:
		if _wall_line(other, 0).basis.z.dot(place.basis.z) > 0.8:
			side = other
	var middle := _wall_line(side, 0).affine_inverse() * (place * Vector3(float(one.size[0]) * 0.5, 0.0, 0.0))
	_stories[0].append(door(side, middle.x, float(one.size[0]) + 0.3))


## The model stands on a low base of the same paving as the street, with steps where the ground falls away.
func _lay_foundation() -> void:
	var paving := kit.paving if kit.paving >= 0 else PaintKit.Surface.FLAGSTONES
	_add(Transform3D(Basis(), Vector3(0.0, _bottom * 0.5, 0.0)), Vector3(size.x + 0.3, -_bottom, size.y + 0.3), kit.paving_color.lightened(0.06), paving)
	_solid(Transform3D(Basis(), Vector3(0.0, _bottom * 0.5, 0.0)), Vector3(size.x + 0.3, -_bottom, size.y + 0.3))
	for opening: Opening in _stories[0]:
		_build_doorstep(opening)


func is_plain() -> bool:
	return false


func dry_space() -> Transform3D:
	return transform * Transform3D(Basis.from_scale(Vector3(size.x, tall, size.y)), Vector3.UP * tall * 0.5)


func spot_on(_level: int, at: Vector2, turn: float = 0.0) -> Transform3D:
	return super(0, at, turn)


# --- What the model already has ---

func add_stairs(_level: int, _foot: Vector2, _way: Vector2, _wide: float = 1.15) -> void:
	pass


func add_inner_wall(_level: int, _from: Vector2, _to: Vector2, _openings: Array = []) -> void:
	pass


func add_balcony(_level: int, _side: Wall, _at: float = 0.0, _wide: float = 3.0, _deep: float = 1.3) -> void:
	pass


func add_lamp(_level: int, _at: Vector2) -> void:
	pass


func add_table(_level: int, _at: Vector2, _turn: float = 0.0, _long: float = 1.7) -> void:
	pass


func add_bed(_level: int, _at: Vector2, _turn: float = 0.0, _blanket: Color = Color("7a3f3a")) -> void:
	pass


func add_shelves(_level: int, _at: Vector2, _turn: float = 0.0, _wide: float = 1.4) -> void:
	pass


func add_chimney(_at: Vector2, _plan: Vector2 = Vector2(1.3, 0.7)) -> void:
	pass


## Whatever a map adds to the wing is taken in by the house itself.
func add_wing(_side: Wall, _at: float, _plan: Vector2, _way_in: float = 0.0, _wide: float = 1.5) -> MapBuilding:
	return self


func add_lean_to(_side: Wall, _at: float, _wide: float, _deep: float = 2.0, _closed: bool = false, _tall: float = 2.65) -> bool:
	return false


func add_landing(_level: int, _side: Wall, _at: float = 0.0, _wide: float = 1.5) -> void:
	pass
