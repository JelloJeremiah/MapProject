class_name UndercityBuildings
extends RefCounted
## The three places people can walk into: a mechanic's garage, an engineering workshop and an inn.
## Each is laid out on its own plan: x runs along the front, z is 0 at the front and negative inside.

const WOOD := ScrapBuilder.WOOD
const METAL := ScrapBuilder.METAL
const CLOTH := ScrapBuilder.CLOTH
const MECHANIC: String = "res://characters/beatrice/beatrice.tscn"

var _map: UndercityMap
var _scrap: ScrapBuilder
var _random := RandomNumberGenerator.new()


func build(map: UndercityMap, scrap: ScrapBuilder) -> void:
	_map = map
	_scrap = scrap
	_random.seed = map.map_seed + 500
	_build_garage(plan_of("garage"))
	_build_workshop(plan_of("workshop"))
	_build_inn(plan_of("inn"))


## Turns a building's own plan into places on the map.
static func plan_of(title: String) -> Transform3D:
	var plot: Rect2 = UndercityLand.PLOTS[title]
	var west := plot.get_center().x < 0.0
	var front := plot.end.x if west else plot.position.x
	return Transform3D(Basis(Vector3.UP, PI * 0.5 if west else -PI * 0.5), Vector3(front, UndercityLand.PLOT_LEVEL, plot.get_center().y))


# --- The garage ---

func _build_garage(base: Transform3D) -> void:
	var tall := 4.9
	_floor(base, 15.0, 11.0, Color("4c4a48"))
	_wall(base, Vector2(-7.5, 0.0), Vector2(7.5, 0.0), tall, [Vector3(3.75, 6.0, 3.7), Vector3(11.25, 6.0, 3.7)], 0.1)
	_wall(base, Vector2(-7.5, -11.0), Vector2(7.5, -11.0), tall, [], 0.1)
	_wall(base, Vector2(-7.5, -11.0), Vector2(-7.5, 0.0), tall, [], 0.1)
	_wall(base, Vector2(7.5, -11.0), Vector2(7.5, 0.0), tall, [], 0.1)
	_roof(base, 15.0, 11.0, tall)
	_board(base, "GARAGE", Vector3(0.0, 4.3, 0.24))
	# Rolled-up shutters over both bays.
	for bay: float in [-3.75, 3.75]:
		_scrap.pipe(base * Vector3(bay - 2.9, 3.75, -0.35), base * Vector3(bay + 2.9, 3.75, -0.35), 0.24, Color("6d7072"), 12)
		_stain(base * Vector3(bay, 0.0, -4.3), 2.6)

	# First bay: up on a lift, wheels hanging, with somebody's lamp left underneath.
	var lifted := base * Transform3D(Basis(Vector3.UP, 0.02), Vector3(-3.75, 1.85, -4.4))
	_car(lifted, Color("74463a"), {"glass": true, "wheels": [true, true, true, false], "hood": 0.0})
	for side: float in [-1.0, 1.0]:
		var post := Vector3(-3.75 + side * 1.75, 0.0, -4.4)
		_scrap.box(base * Transform3D(Basis(), post + Vector3.UP * 1.75), Vector3(0.28, 3.5, 0.4), Color("a08040"))
		_scrap.box(base * Transform3D(Basis(), post + Vector3.UP * 0.05), Vector3(0.6, 0.1, 0.8), UndercityMap.DARK)
		_scrap.pipe(base * (post + Vector3(-side * 0.18, 0.1, 0.0)), base * (post + Vector3(-side * 0.18, 3.3, 0.0)), 0.05, Color("b8b4aa"), 8)
		for reach: float in [-1.1, 1.1]:
			_scrap.pipe(base * (post + Vector3(-side * 0.1, 2.05, 0.0)), base * (post + Vector3(-side * 1.0, 2.05, reach)), 0.07, Color("a08040").darkened(0.2), 6)
		_scrap.wall(base * Transform3D(Basis(), post + Vector3.UP * 1.75), Vector3(0.4, 3.5, 0.5))
	_scrap.box(base * Transform3D(Basis(), Vector3(-3.75, 3.52, -4.4)), Vector3(3.8, 0.14, 0.2), Color("a08040").darkened(0.2))
	_bulb(base, Vector3(-2.0, 4.75, -2.0), 0.8, 4.2, 9.5)

	# Second bay: nose on stands, hood up, one wheel off, engine half out.
	var raised := base * Transform3D(Basis(Vector3.UP, -0.09) * Basis(Vector3.RIGHT, -0.07), Vector3(3.6, 0.16, -4.3))
	_car(raised, Color("4a6468"), {"glass": true, "wheels": [false, true, true, true], "hood": 1.05})
	for stand: float in [-0.65, 0.65]:
		_scrap.pipe(base * Vector3(3.6 + stand, 0.0, -2.75), base * Vector3(3.6 + stand, 0.5, -2.75), 0.17, Color("8c3f34"), 4, "paint", 0.05)
	_scrap.put("tire", base * Transform3D(Basis(Vector3.BACK, 1.2), Vector3(5.6, 0.32, -2.2)), Color("3a393e"))
	_scrap.box(base * Transform3D(Basis(Vector3.UP, 0.3), Vector3(2.0, 0.12, -1.7)), Vector3(0.55, 0.22, 0.3), Color("8c3f34"))
	_bulb(base, Vector3(3.6, 4.75, -2.2), 1.3, 3.6, 8.5)

	# At the back: a stripped shell across the room, its engine hanging from a hoist.
	var shell := base * Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.06), Vector3(2.9, 0.12, -9.1))
	_car(shell, Color("7a5a44"), {"glass": false, "wheels": [false, false, false, false], "hood": 0.0, "bare": true})
	for prop: Vector2 in [Vector2(1.5, -8.5), Vector2(1.5, -9.7), Vector2(4.4, -8.5), Vector2(4.4, -9.7)]:
		_scrap.put("crate", base * Transform3D(Basis().scaled(Vector3(0.6, 0.5, 0.6)), Vector3(prop.x, 0.02, prop.y)), UndercityMap.BOARDS[1])
	var hook := Vector3(-0.4, 2.9, -8.7)
	for leg: float in [-0.9, 0.9]:
		_scrap.pipe(base * Vector3(hook.x - 0.8, 0.0, hook.z + leg), base * (hook + Vector3(-0.8, 0.1, leg * 0.1)), 0.06, Color("8c3f34"), 6)
	_scrap.pipe(base * (hook + Vector3(-1.0, 0.0, 0.0)), base * (hook + Vector3(0.1, 0.2, 0.0)), 0.07, Color("8c3f34"), 6)
	_scrap.pipe(base * (hook + Vector3(0.0, 0.1, 0.0)), base * (hook + Vector3(0.0, -1.1, 0.0)), 0.025, UndercityMap.DARK, 5)
	_engine(base * Transform3D(Basis(Vector3.UP, 0.4), hook + Vector3(0.0, -1.55, 0.0)))
	_scrap.wall(base * Transform3D(Basis(), Vector3(hook.x - 0.4, 0.9, hook.z)), Vector3(1.3, 1.8, 1.8))
	_bulb(base, Vector3(0.6, 4.75, -7.4), 0.9, 3.8, 9.0)

	# Along the walls.
	_bench(base * Transform3D(Basis(), Vector3(-4.6, 0.0, -10.3)), 4.4, true)
	for column in 4:
		for row in 3:
			_scrap.put("tire", base * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(7.3, 0.5 + row * 0.85, -6.0 + column * 0.8)), Color("3a393e"))
	for shelf in 3:
		_scrap.pipe(base * Vector3(7.15, 0.12 + shelf * 0.85, -6.5), base * Vector3(7.15, 0.12 + shelf * 0.85, -3.1), 0.03, UndercityMap.DARK, 5)
	for drum in 3:
		_scrap.put("drum", base * Transform3D(Basis(), Vector3(-6.9, 0.0, -1.2 - drum * 0.68)), [Color("5c6656"), Color("7d5140"), Color("4a5157")][drum])
	_scrap.wall(base * Transform3D(Basis(), Vector3(-6.9, 0.45, -1.9)), Vector3(0.7, 0.9, 2.1))
	# A compressor: tank on its side, motor and a coiled hose.
	_scrap.pipe(base * Vector3(-6.85, 0.55, -4.2), base * Vector3(-6.85, 0.55, -5.7), 0.34, Color("8c3f34"), 14)
	_scrap.pipe(base * Vector3(-6.85, 0.95, -4.6), base * Vector3(-6.85, 0.95, -5.1), 0.2, UndercityMap.STEEL, 10)
	_scrap.wall(base * Transform3D(Basis(), Vector3(-6.85, 0.5, -4.95)), Vector3(0.8, 1.0, 1.6))
	_map._spitting_wire(base * Vector3(4.4, 1.1, -3.0))
	_add_mechanic(base)


## Beatrice works here: under the raised hood for a while, then at the bench, then back again.
func _add_mechanic(base: Transform3D) -> void:
	if not ResourceLoader.exists(MECHANIC):
		return
	var mechanic := Helper.new()
	mechanic.name = "Beatrice"
	mechanic.character = load(MECHANIC)
	mechanic.title = "Beatrice"
	mechanic.add_station(&"engine", base * Transform3D(Basis(Vector3.UP, -0.09), Vector3(3.40, 0.015, -1.72)), ["spanner"])
	mechanic.add_station(&"bench", base * Transform3D(Basis(), Vector3(-4.3, 0.015, -9.50)), ["spanner", "part"])
	for spot: Vector2 in [Vector2(1.0, -1.35), Vector2(0.75, -6.9), Vector2(-3.4, -7.4)]:
		mechanic.way.append(base * Vector3(spot.x, 0.015, spot.y))
	_map.add_child(mechanic)
	_bulb(base, Vector3(-3.7, 4.75, -9.3), 1.9, 3.4, 6.5) # Over her bench.


## A small sedan, nose toward local Z. `parts` says which pieces are still on it.
func _car(place: Transform3D, color: Color, parts: Dictionary) -> void:
	var bare: bool = parts.get("bare", false)
	var body := PackedVector2Array([Vector2(-2.08, 0.3), Vector2(-2.16, 0.62), Vector2(-2.08, 0.94), Vector2(-1.3, 1.0),
		Vector2(0.8, 0.97), Vector2(1.7, 0.86), Vector2(2.08, 0.7), Vector2(2.14, 0.34)])
	for axle: float in [1.35, -1.35]: # Round arches over the wheels.
		for step in 7:
			var angle := step * PI / 6.0
			body.append(Vector2(axle + cos(angle) * 0.44, 0.3 + sin(angle) * 0.42))
	_scrap.loft(place, body, 0.86, 0.79, color)
	_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.42, 0.0)), Vector3(1.4, 0.24, 3.9), UndercityMap.DARK)
	# Roof on slim posts, with dark glass between them.
	var corners: Array[Vector3] = [Vector3(0.75, 0.98, 0.82), Vector3(0.62, 1.42, 0.28), Vector3(0.62, 1.42, -0.8), Vector3(0.75, 0.99, -1.32)]
	if parts["glass"]:
		_scrap.loft(place, PackedVector2Array([Vector2(-1.28, 0.97), Vector2(-0.8, 1.41), Vector2(0.26, 1.41), Vector2(0.78, 0.96)]), 0.74, 0.61, Color.WHITE, "glass")
	else:
		for seat: float in [-0.36, 0.36]: # Bare seats inside.
			_scrap.box(place * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(seat, 1.0, -0.35)), Vector3(0.5, 0.6, 0.14), Color("4a3c34"))
	for side: float in [-1.0, 1.0]:
		var flip := Vector3(side, 1.0, 1.0)
		for post in 3:
			_scrap.pipe(place * (corners[post] * flip), place * (corners[post + 1] * flip), 0.035, color.darkened(0.1), 6)
		_scrap.pipe(place * (Vector3(0.77, 0.99, -0.28) * flip), place * (Vector3(0.63, 1.42, -0.28) * flip), 0.035, color.darkened(0.1), 6)
		_scrap.box(place * Transform3D(Basis(), Vector3(side * 0.845, 0.66, -0.27)), Vector3(0.02, 0.56, 0.02), UndercityMap.DARK)
		_scrap.box(place * Transform3D(Basis(), Vector3(side * 0.845, 0.8, 0.1)), Vector3(0.03, 0.03, 0.14), Color("b0aca0"))
		if not bare:
			_scrap.pipe(place * Vector3(side * 0.6, 0.66, 2.05), place * Vector3(side * 0.6, 0.66, 2.15), 0.12, Color("d8d0b8"), 12)
			_scrap.box(place * Transform3D(Basis(), Vector3(side * 0.62, 0.74, -2.13)), Vector3(0.28, 0.12, 0.06), Color("8a2f28"))
	_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 1.43, -0.27)), Vector3(1.26, 0.05, 1.12), color)
	if not bare:
		for end: float in [2.17, -2.2]:
			_scrap.pipe(place * Vector3(-0.8, 0.44, end), place * Vector3(0.8, 0.44, end), 0.07, Color("a9a69c"), 8)
		for bar in 4:
			_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.56 + bar * 0.055, 2.13)), Vector3(0.8, 0.02, 0.04), Color("a9a69c"))
	var wheels: Array = parts["wheels"]
	for index in 4:
		var spot := Vector3(0.74 if index % 2 == 0 else -0.74, 0.34, 1.35 if index < 2 else -1.35)
		var out := signf(spot.x)
		_scrap.pipe(place * (spot - Vector3(out * 0.25, 0.0, 0.0)), place * (spot + Vector3(out * 0.04, 0.0, 0.0)), 0.13, Color("6a5a50"), 10)
		if wheels[index]:
			_scrap.put("tire", place * Transform3D(Basis(Vector3.BACK, -out * PI * 0.5).scaled(Vector3.ONE * 0.92), spot - Vector3(out * 0.09, 0.0, 0.0)), Color("3a393e"))
			_scrap.pipe(place * spot, place * (spot + Vector3(out * 0.12, 0.0, 0.0)), 0.19, Color("a9a69c"), 12, "paint", 0.1)
	var opened: float = parts["hood"]
	if opened > 0.0 or bare:
		_scrap.box(place * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.93, 1.4)), Vector3(1.25, 0.03, 1.05), Color("1d1b1c"))
	if opened > 0.0:
		_engine(place * Transform3D(Basis().scaled(Vector3.ONE * 0.75), Vector3(0.0, 0.86, 1.4)))
		var hinge := place * Transform3D(Basis(Vector3.RIGHT, -opened), Vector3(0.0, 1.0, 0.85))
		_scrap.box(hinge * Transform3D(Basis(), Vector3(0.0, 0.0, 0.6)), Vector3(1.45, 0.04, 1.2), color)
		_scrap.pipe(place * Vector3(0.6, 0.95, 1.6), hinge * Vector3(0.6, 0.0, 0.85), 0.015, UndercityMap.DARK, 4)
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, 0.85, 0.0)), Vector3(1.8, 1.2, 4.4))


## An engine block with cylinder heads, a fan, a belt wheel and pipes.
func _engine(place: Transform3D) -> void:
	_scrap.box(place, Vector3(0.5, 0.42, 0.72), Color("5e6266"))
	for side: float in [-1.0, 1.0]:
		_scrap.box(place * Transform3D(Basis(Vector3.BACK, -side * 0.5), Vector3(side * 0.22, 0.28, 0.0)), Vector3(0.2, 0.18, 0.7), Color("8c4a38"))
		for port in 3:
			_scrap.pipe(place * Vector3(side * 0.25, 0.15, port * 0.22 - 0.22), place * Vector3(side * 0.4, -0.08, port * 0.22 - 0.22), 0.035, UndercityMap.BRASS, 6)
	_scrap.pipe(place * Vector3(0.0, 0.32, -0.1), place * Vector3(0.0, 0.44, -0.1), 0.17, UndercityMap.BRASS, 12)
	_scrap.pipe(place * Vector3(0.0, 0.0, 0.36), place * Vector3(0.0, 0.0, 0.44), 0.18, UndercityMap.DARK, 12)


# --- The workshop ---

func _build_workshop(base: Transform3D) -> void:
	var tall := 4.6
	_floor(base, 10.4, 9.0, Color("54504a"))
	_wall(base, Vector2(-5.2, 0.0), Vector2(5.2, 0.0), tall,
			[Vector4(1.9, 1.7, 2.4, 1.2), Vector3(5.2, 2.6, 3.0), Vector4(8.5, 1.7, 2.4, 1.2)], 0.35)
	_wall(base, Vector2(-5.2, -9.0), Vector2(5.2, -9.0), tall, [], 0.35)
	_wall(base, Vector2(-5.2, -9.0), Vector2(-5.2, 0.0), tall, [], 0.35)
	_wall(base, Vector2(5.2, -9.0), Vector2(5.2, 0.0), tall, [], 0.35)
	_roof(base, 10.4, 9.0, tall)
	_board(base, "ENGINEERING", Vector3(0.0, 3.75, 0.24))

	# A boiler in the corner drives everything. Its firebox glows.
	var boiler := Vector3(-3.7, 0.0, -7.4)
	_scrap.pipe(base * boiler, base * (boiler + Vector3.UP * 0.35), 1.02, UndercityMap.DARK, 18)
	_scrap.pipe(base * (boiler + Vector3.UP * 0.35), base * (boiler + Vector3.UP * 2.7), 0.92, Color("7a4e3c"), 18)
	_scrap.pipe(base * (boiler + Vector3.UP * 2.7), base * (boiler + Vector3.UP * 3.15), 0.92, UndercityMap.BRASS, 18, "paint", 0.35)
	_scrap.pipe(base * (boiler + Vector3.UP * 3.1), base * (boiler + Vector3.UP * 6.4), 0.24, UndercityMap.DARK, 10)
	for hoop: float in [0.75, 1.5, 2.25]:
		_scrap.pipe(base * (boiler + Vector3.UP * hoop), base * (boiler + Vector3.UP * (hoop + 0.08)), 0.96, UndercityMap.BRASS, 18)
	_scrap.box(base * Transform3D(Basis(), boiler + Vector3(0.0, 0.72, 0.93)), Vector3(0.75, 0.5, 0.12), UndercityMap.DARK)
	for slot in 4:
		_scrap.box(base * Transform3D(Basis(), boiler + Vector3(slot * 0.15 - 0.225, 0.72, 1.0)), Vector3(0.07, 0.36, 0.04), Color.WHITE, "bulb")
	for dial: Vector2 in [Vector2(-0.25, 1.85), Vector2(0.25, 1.95)]:
		_scrap.pipe(base * (boiler + Vector3(dial.x, dial.y, 0.86)), base * (boiler + Vector3(dial.x, dial.y, 1.0)), 0.15, UndercityMap.BRASS, 12)
		_scrap.pipe(base * (boiler + Vector3(dial.x, dial.y, 1.0)), base * (boiler + Vector3(dial.x, dial.y, 1.01)), 0.12, Color("e4dcc4"), 12)
		_scrap.box(base * Transform3D(Basis(Vector3.BACK, dial.x * 4.0), boiler + Vector3(dial.x, dial.y + 0.03, 1.02)), Vector3(0.015, 0.09, 0.01), Color("8a2f28"))
	_scrap.wall(base * Transform3D(Basis(), boiler + Vector3.UP * 1.5), Vector3(1.9, 3.0, 1.9))
	_light(base * (boiler + Vector3(0.3, 0.9, 1.8)), MapLights.FIRELIGHT, 1.9, 6.0, 0.12)
	_map._steam(base * (boiler + Vector3(0.7, 2.7, 0.3)), 0.16)

	# A turning shaft under the roof, with belts down to the machines.
	var shaft_z := -5.2
	_scrap.pipe(base * Vector3(-4.9, 3.85, shaft_z), base * Vector3(4.9, 3.85, shaft_z), 0.06, Color("a9a69c"), 8)
	for wheel: Vector3 in [Vector3(-2.2, 0.55, 14), Vector3(1.2, 0.42, 12), Vector3(3.6, 0.5, 14)]:
		_map._gear(base * Vector3(wheel.x, 3.85, shaft_z), wheel.y, int(wheel.z), 0.14, UndercityMap.BRASS, 0.9, base.basis * Basis(Vector3.UP, PI * 0.5))
	for belt: Vector2 in [Vector2(1.5, 0.3), Vector2(3.9, 0.3)]:
		for side: float in [-1.0, 1.0]:
			_scrap.stuff = CLOTH
			var top := Vector3(belt.x, 3.85, shaft_z + side * belt.y)
			var low := Vector3(belt.x, 1.25, shaft_z - 2.6 + side * 0.16)
			_scrap.pipe(base * top, base * low, 0.035, Color("4a3a2e"), 5)
			_scrap.stuff = METAL
	_lathe(base * Transform3D(Basis(), Vector3(2.7, 0.0, -7.9)))

	# The great work in the middle of the room: a clockwork heart on a bench, half finished.
	_bench(base * Transform3D(Basis(), Vector3(0.0, 0.0, -3.6)), 2.6, false)
	var heart := Vector3(0.0, 1.62, -3.6)
	_scrap.pipe(base * (heart + Vector3(-0.5, -0.65, 0.0)), base * (heart + Vector3(-0.5, 0.55, 0.0)), 0.04, UndercityMap.BRASS, 6)
	_scrap.pipe(base * (heart + Vector3(0.55, -0.65, 0.0)), base * (heart + Vector3(0.55, 0.35, 0.0)), 0.04, UndercityMap.BRASS, 6)
	_map._gear(base * (heart + Vector3(-0.2, 0.1, 0.0)), 0.44, 16, 0.07, UndercityMap.BRASS, 0.5, base.basis)
	_map._gear(base * (heart + Vector3(0.42, 0.02, 0.0)), 0.24, 9, 0.07, Color("8c5a44"), -0.89, base.basis)
	_map._gear(base * (heart + Vector3(-0.2, 0.1, 0.12)), 0.2, 8, 0.05, Color("a9a69c"), -1.1, base.basis)
	_scrap.pipe(base * (heart + Vector3(-0.2, 0.1, 0.13)), base * (heart + Vector3(-0.2, 0.1, 0.2)), 0.07, Color.WHITE, 10, "mako")
	_bulb(base, Vector3(0.0, 4.45, -2.9), 1.3, 2.1, 7.5)

	# A drafting table, with plans pinned up around it.
	var desk := base * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-4.5, 0.0, -3.0))
	_scrap.stuff = WOOD
	_scrap.box(desk * Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0.0, 1.05, 0.0)), Vector3(1.7, 0.05, 1.0), Color("8a7a66"))
	_scrap.stuff = CLOTH
	_scrap.box(desk * Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0.0, 1.085, 0.0)), Vector3(1.25, 0.01, 0.75), Color("5a7f96"))
	for plan in 5:
		var pinned := Transform3D(Basis(Vector3.BACK, _random.randf_range(-0.1, 0.1)), Vector3(plan * 0.72 - 1.45, 2.15 + plan % 2 * 0.45, -0.46))
		_scrap.box(desk * pinned, Vector3(0.6, 0.45, 0.015), Color("5a7f96") if plan % 2 == 0 else Color("b8ab8a"))
		for line in 3:
			_scrap.box(desk * pinned * Transform3D(Basis(Vector3.BACK, line * 0.8), Vector3(0.0, 0.0, 0.01)), Vector3(0.36, 0.012, 0.01), Color("dfe6e4") if plan % 2 == 0 else Color("4a4038"))
	_scrap.stuff = METAL
	for leg: float in [-0.7, 0.7]:
		_map._pole(desk * Vector3(leg, 0.0, 0.3), desk * Vector3(leg, 1.0, 0.0))
	_scrap.wall(desk * Transform3D(Basis(), Vector3(0.0, 0.6, 0.0)), Vector3(1.7, 1.2, 0.9))
	_bulb(base, Vector3(-4.0, 4.45, -3.0), 1.9, 1.3, 5.0)

	# Shelves of parts, and a mechanical arm nobody has found a use for yet.
	_shelves(base * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(4.8, 0.0, -2.9)), 3.4)
	var arm: Array[Vector3] = [Vector3(1.9, 0.0, -1.4), Vector3(1.9, 0.9, -1.4), Vector3(2.35, 1.75, -1.55), Vector3(1.75, 2.3, -1.7), Vector3(1.4, 1.95, -1.75)]
	_scrap.pipe(base * arm[0], base * (arm[0] + Vector3.UP * 0.25), 0.36, UndercityMap.DARK, 12)
	for part in 4:
		_scrap.pipe(base * arm[part], base * arm[part + 1], 0.13 - part * 0.022, Color("a08040"), 10)
		_scrap.pipe(base * (arm[part + 1] - Vector3(0.0, 0.0, 0.15)), base * (arm[part + 1] + Vector3(0.0, 0.0, 0.15)), 0.16 - part * 0.025, UndercityMap.STEEL, 12)
	for finger: float in [-0.1, 0.1]:
		_scrap.pipe(base * arm[4], base * (arm[4] + Vector3(-0.12, -0.22, finger)), 0.025, Color("a9a69c"), 5)
	_scrap.wall(base * Transform3D(Basis(), arm[0] + Vector3.UP * 0.6), Vector3(0.75, 1.2, 0.75))
	_map._spitting_wire(base * Vector3(2.0, 1.35, -7.6))


## A lathe turning a brass rod.
func _lathe(place: Transform3D) -> void:
	_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.8, 0.0)), Vector3(2.5, 0.22, 0.55), Color("56696a"))
	for leg: float in [-1.0, 1.0]:
		_scrap.box(place * Transform3D(Basis(), Vector3(leg, 0.35, 0.0)), Vector3(0.35, 0.75, 0.5), Color("4a5a5b"))
	_scrap.box(place * Transform3D(Basis(), Vector3(-0.9, 1.1, 0.0)), Vector3(0.55, 0.45, 0.5), Color("56696a"))
	_scrap.box(place * Transform3D(Basis(), Vector3(1.0, 1.05, 0.0)), Vector3(0.3, 0.35, 0.35), Color("56696a"))
	_scrap.pipe(place * Vector3(-0.62, 1.15, 0.0), place * Vector3(-0.45, 1.15, 0.0), 0.17, Color("a9a69c"), 12)
	_scrap.pipe(place * Vector3(-0.45, 1.15, 0.0), place * Vector3(0.86, 1.15, 0.0), 0.05, UndercityMap.BRASS, 10)
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, 0.65, 0.0)), Vector3(2.5, 1.3, 0.6))


# --- The inn ---

## A common room and kitchen in front, and three bedrooms behind, each with its own door.
func _build_inn(base: Transform3D) -> void:
	var tall := 3.9
	_scrap.planks(base * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.015, -6.5)), 15.0, 13.0, Color("6a5844"), _random)
	_wall(base, Vector2(-7.5, 0.0), Vector2(7.5, 0.0), tall,
			[Vector4(1.9, 1.2, 2.25, 1.25), Vector3(6.0, 1.9, 2.8), Vector4(8.9, 1.2, 2.25, 1.25), Vector4(12.9, 1.2, 2.25, 1.25)], 0.75, 0.4)
	# A window for each bedroom.
	_wall(base, Vector2(7.5, -13.0), Vector2(-7.5, -13.0), tall,
			[Vector4(2.1, 0.9, 2.25, 1.55), Vector4(7.1, 0.9, 2.25, 1.55), Vector4(12.1, 0.9, 2.25, 1.55)], 0.75, 0.4)
	_wall(base, Vector2(-7.5, -13.0), Vector2(-7.5, 0.0), tall, [], 0.75)
	_wall(base, Vector2(7.5, -13.0), Vector2(7.5, 0.0), tall, [], 0.75)
	# Inside walls: the bedrooms, then the kitchen.
	_wall(base, Vector2(-7.5, -7.0), Vector2(7.5, -7.0), tall, [Vector3(2.5, 1.5, 2.6), Vector3(7.5, 1.5, 2.6), Vector3(12.5, 1.5, 2.6)], 0.95)
	_wall(base, Vector2(-2.5, -13.0), Vector2(-2.5, -7.0), tall, [], 0.95)
	_wall(base, Vector2(2.5, -13.0), Vector2(2.5, -7.0), tall, [], 0.95)
	_wall(base, Vector2(3.0, -7.0), Vector2(3.0, 0.0), tall, [Vector3(1.5, 1.5, 2.6)], 0.95)
	_roof(base, 15.0, 13.0, tall)
	_board(base, "INN", Vector3(-1.5, 3.35, 0.24))
	_porch(base)

	# The common room: a counter, tables, and a stove everybody sits around.
	_scrap.planks(base * Transform3D(Basis(), Vector3(1.4, 0.55, -3.1)), 2.4, 1.1, Color("5c4838"), _random)
	_scrap.stuff = WOOD
	_scrap.box(base * Transform3D(Basis(), Vector3(1.4, 1.12, -3.4)), Vector3(2.7, 0.08, 0.8), Color("8a6a48"))
	_scrap.stuff = ScrapBuilder.DULL
	for bottle in 9:
		var at := Vector3(0.35 + bottle * 0.26, 1.16, -3.5 + _random.randf_range(-0.15, 0.15))
		_scrap.pipe(base * at, base * (at + Vector3.UP * 0.2), 0.045, [Color("5c6f4a"), Color("7a4a34"), Color("8f8a78")][bottle % 3], 7)
		_scrap.pipe(base * (at + Vector3.UP * 0.2), base * (at + Vector3.UP * 0.31), 0.018, Color("5c4838"), 6)
	_scrap.stuff = METAL
	_scrap.wall(base * Transform3D(Basis(), Vector3(1.4, 0.6, -3.35)), Vector3(2.7, 1.2, 0.8))
	for hook in 3: # Room keys on the wall behind the counter.
		_scrap.pipe(base * Vector3(0.9 + hook * 0.3, 1.9, -6.8), base * Vector3(0.9 + hook * 0.3, 1.72, -6.78), 0.02, UndercityMap.BRASS, 5)
	_table(base * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-5.6, 0.0, -1.7)), 3)
	_table(base * Transform3D(Basis(Vector3.UP, -0.3), Vector3(-2.7, 0.0, -4.6)), 4)
	var stove := Vector3(-6.7, 0.0, -5.2)
	_scrap.pipe(base * (stove + Vector3.UP * 0.25), base * (stove + Vector3.UP * 1.15), 0.4, UndercityMap.DARK, 14)
	_scrap.pipe(base * (stove + Vector3.UP * 1.15), base * (stove + Vector3.UP * 5.2), 0.1, UndercityMap.DARK, 8)
	_scrap.box(base * Transform3D(Basis(), stove + Vector3(0.38, 0.68, 0.0)), Vector3(0.08, 0.3, 0.36), Color.WHITE, "bulb")
	_scrap.wall(base * Transform3D(Basis(), stove + Vector3.UP * 0.6), Vector3(0.9, 1.2, 0.9))
	_light(base * (stove + Vector3(1.2, 0.9, 0.0)), MapLights.FIRELIGHT, 1.8, 6.0, 0.12)
	_bulb(base, Vector3(-3.4, 3.75, -2.9), 0.7, 1.8, 7.5)
	_rug(base * Transform3D(Basis(Vector3.UP, 0.1), Vector3(-1.4, 0.05, -2.2)), Vector2(1.7, 2.6), Color("7a463c"))

	# The kitchen.
	_bench(base * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(6.9, 0.0, -3.4)), 3.6, false)
	_pots(base * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(7.25, 2.2, -3.4)))
	_scrap.put("drum", base * Transform3D(Basis(), Vector3(6.9, 0.0, -0.6)), Color("4a5157"))
	_scrap.put("crate", base * Transform3D(Basis(Vector3.UP, 0.2), Vector3(3.7, 0.0, -0.7)), UndercityMap.BOARDS[0])
	_bulb(base, Vector3(5.2, 3.75, -3.4), 0.8, 1.5, 6.0)

	# Three bedrooms, each a little different.
	for room in 3:
		var middle := -5.0 + room * 5.0
		_bed(base * Transform3D(Basis(), Vector3(middle - 1.55, 0.0, -11.6)), UndercityMap.CLOTHS[room])
		if room == 1: # A shared room with a second bed.
			_bed(base * Transform3D(Basis(), Vector3(middle + 1.55, 0.0, -11.6)), UndercityMap.CLOTHS[4])
		else:
			_table(base * Transform3D(Basis(Vector3.UP, 0.4), Vector3(middle + 1.4, 0.0, -11.3)), 1)
		_scrap.put("crate", base * Transform3D(Basis(Vector3.UP, 0.1).scaled(Vector3(1.0, 0.75, 0.8)), Vector3(middle - 0.45, 0.02, -12.5)), UndercityMap.BOARDS[room])
		_rug(base * Transform3D(Basis(Vector3.UP, _random.randf_range(-0.2, 0.2)), Vector3(middle + 0.2, 0.05, -9.6)), Vector2(1.5, 1.1), UndercityMap.CLOTHS[(room + 2) % 5].darkened(0.15))
		_bulb(base, Vector3(middle, 3.75, -9.9), 0.75, 1.4, 5.5)
		# A curtain tied back over each doorway.
		var top := Vector3(middle - 0.72, 2.55, -6.82)
		_scrap.cloth([base * top, base * (top + Vector3(0.42, 0.0, 0.0)), base * (top + Vector3(0.2, -2.3, 0.06)), base * (top + Vector3(0.0, -2.35, 0.06))], 0.03, UndercityMap.CLOTHS[(room + 1) % 5])


## A tarp over the inn's door.
func _porch(base: Transform3D) -> void:
	var corners: Array[Vector3] = [Vector3(-3.0, 3.0, 0.15), Vector3(0.0, 3.0, 0.15), Vector3(0.1, 2.7, 1.5), Vector3(-3.1, 2.75, 1.5)]
	var placed: Array[Vector3] = []
	for corner in corners:
		placed.append(base * corner)
	_scrap.cloth(placed, 0.12, Color("7d5446"))
	for post in [2, 3]:
		_map._pole(base * Vector3(corners[post].x, -0.2, 1.5), base * (corners[post] + Vector3.UP * 0.1))


func _bed(place: Transform3D, blanket: Color) -> void:
	_scrap.stuff = WOOD
	_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.28, 0.0)), Vector3(1.15, 0.12, 2.1), Color("5c4838"))
	for post: Vector3 in [Vector3(-0.54, 0.4, -1.03), Vector3(0.54, 0.4, -1.03), Vector3(-0.54, 0.25, 1.03), Vector3(0.54, 0.25, 1.03)]:
		_scrap.box(place * Transform3D(Basis(), post), Vector3(0.09, post.y * 2.0, 0.09), Color("5c4838"))
	_scrap.planks(place * Transform3D(Basis(), Vector3(0.0, 0.62, -1.04)), 1.05, 0.5, Color("6a5640"), _random)
	_scrap.stuff = CLOTH
	_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.42, 0.0)), Vector3(1.02, 0.18, 1.96), Color("a89c84"))
	_scrap.box(place * Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0.0, 0.56, -0.72)), Vector3(0.68, 0.13, 0.38), Color("c0b69c"))
	_scrap.stuff = METAL
	var folds: Array[Vector3] = [place * Vector3(-0.57, 0.54, -0.35), place * Vector3(0.57, 0.54, -0.42), place * Vector3(0.58, 0.55, 1.0), place * Vector3(-0.58, 0.54, 1.0)]
	_scrap.cloth(folds, -0.05, blanket)
	for side: float in [-0.58, 0.58]:
		_scrap.cloth([place * Vector3(side, 0.55, -0.38), place * Vector3(side, 0.55, 1.0), place * Vector3(side * 1.05, 0.24, 0.95), place * Vector3(side * 1.05, 0.2, -0.3)], 0.02, blanket)
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, 0.28, 0.0)), Vector3(1.2, 0.56, 2.1))


func _table(place: Transform3D, stools: int) -> void:
	_scrap.stuff = WOOD
	_scrap.pipe(place * Vector3(0.0, 0.74, 0.0), place * Vector3(0.0, 0.8, 0.0), 0.56, Color("7a6248"), 12)
	_scrap.pipe(place * Vector3(0.0, 0.0, 0.0), place * Vector3(0.0, 0.74, 0.0), 0.1, Color("5c4838"), 8)
	for stool in stools:
		var spot := Vector3(cos(stool * TAU / stools + 0.6), 0.0, sin(stool * TAU / stools + 0.6)) * 0.92
		_scrap.pipe(place * (spot + Vector3.UP * 0.42), place * (spot + Vector3.UP * 0.48), 0.19, Color("6a5640"), 10)
		for leg in 3:
			var out := Vector3(cos(leg * TAU / 3.0), 0.0, sin(leg * TAU / 3.0))
			_scrap.pipe(place * (spot + out * 0.19), place * (spot + out * 0.1 + Vector3.UP * 0.43), 0.02, Color("5c4838"), 5)
	_scrap.stuff = METAL
	_scrap.pipe(place * Vector3(0.18, 0.8, 0.1), place * Vector3(0.18, 0.91, 0.1), 0.045, Color("a9a69c"), 8)
	_scrap.pipe(place * Vector3(-0.15, 0.8, -0.08), place * Vector3(-0.15, 0.83, -0.08), 0.12, Color("a09580"), 10)
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, 0.4, 0.0)), Vector3(1.0, 0.8, 1.0))


func _pots(place: Transform3D) -> void:
	_scrap.pipe(place * Vector3(-1.5, 0.0, 0.0), place * Vector3(1.5, 0.0, 0.0), 0.02, UndercityMap.DARK, 5)
	for pot in 6:
		var at := Vector3(pot * 0.5 - 1.25, 0.0, 0.0)
		var size := _random.randf_range(0.1, 0.17)
		_scrap.pipe(place * at, place * (at - Vector3.UP * 0.18), 0.01, UndercityMap.DARK, 4)
		_scrap.pipe(place * (at - Vector3.UP * 0.18), place * (at - Vector3.UP * (0.18 + size)), size, [UndercityMap.BRASS, UndercityMap.STEEL][pot % 2], 10)


func _rug(place: Transform3D, size: Vector2, color: Color) -> void:
	_scrap.stuff = CLOTH
	_scrap.box(place, Vector3(size.x, 0.02, size.y), color)
	_scrap.box(place * Transform3D(Basis(), Vector3.UP * 0.006), Vector3(size.x * 0.8, 0.02, size.y * 0.84), color.lightened(0.18))
	_scrap.stuff = METAL


# --- Shared by all three ---

func _floor(base: Transform3D, wide: float, deep: float, color: Color) -> void:
	_scrap.stuff = ScrapBuilder.DULL
	var steps := Vector2i(roundi(wide / 2.5), roundi(deep / 2.5))
	var slab := Vector2(wide / steps.x, deep / steps.y)
	for x in steps.x: # Cracked slabs of poured concrete.
		for z in steps.y:
			var at := Vector3((x + 0.5) * slab.x - wide * 0.5, -0.02, -(z + 0.5) * slab.y)
			_scrap.box(base * Transform3D(Basis(), at), Vector3(slab.x - 0.03, 0.06 + _random.randf() * 0.015, slab.y - 0.03), color.darkened(_random.randf() * 0.18))
	_scrap.stuff = METAL


## A wall of patchwork on both sides, from one corner of the plan to another. Each opening is
## its middle, in metres along the wall, then its width and height. A fourth number is the height of its
## sill, and makes it a window with true glass. Walk such walls so that outdoors is on the right-hand side.
## `boards` is the share of wood. `wear` is how dusty and broken the glass is, against the rest of the map.
func _wall(base: Transform3D, from: Vector2, to: Vector2, tall: float, openings: Array, boards: float, wear: float = 0.7) -> void:
	var along := Vector3(to.x - from.x, 0.0, to.y - from.y)
	var length := along.length()
	along /= length
	var line := base * Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(from.x, 0.0, from.y))
	var x := 0.0
	for gap: Variant in openings:
		var is_window := gap is Vector4
		var opening := Vector3(gap.x, gap.y, gap.z)
		var sill: float = gap.w if is_window else 0.0
		if is_window:
			var size := Vector2(opening.y, opening.z - sill)
			var hole := line * Transform3D(Basis(), Vector3(opening.x, sill + size.y * 0.5, 0.0))
			_panel(line, opening.x - opening.y * 0.5, opening.x + opening.y * 0.5, -0.2, sill, boards)
			_scrap.wall(hole, Vector3(size.x, size.y, 0.1)) # Glass stops people.
			_map.windows.add_clear_window(hole, size, wear, MapWindows.FRAME, Vector2i(2, 2))
		_panel(line, x, opening.x - opening.y * 0.5, -0.2, tall, boards)
		_panel(line, opening.x - opening.y * 0.5, opening.x + opening.y * 0.5, opening.z, tall, boards)
		for side: float in [-0.5, 0.5]:
			_scrap.stuff = WOOD
			_scrap.box(line * Transform3D(Basis(), Vector3(opening.x + side * opening.y, (sill + opening.z) * 0.5, 0.0)), Vector3(0.14, opening.z - sill + 0.1, 0.3), Color("4a3c32"))
		_scrap.box(line * Transform3D(Basis(), Vector3(opening.x, opening.z, 0.0)), Vector3(opening.y + 0.3, 0.16, 0.32), Color("4a3c32"))
		_scrap.stuff = METAL
		x = opening.x + opening.y * 0.5
	_panel(line, x, length, -0.2, tall, boards)


func _panel(line: Transform3D, from: float, to: float, low: float, high: float, boards: float) -> void:
	if to - from < 0.05:
		return
	var middle := Vector3((from + to) * 0.5, (low + high) * 0.5, 0.0)
	_scrap.stuff = WOOD
	_scrap.box(line * Transform3D(Basis(), middle), Vector3(to - from, high - low, 0.1), Color("3a322c"))
	_scrap.stuff = METAL
	_scrap.wall(line * Transform3D(Basis(), middle), Vector3(to - from, high - low, 0.26))
	for side: float in [0.0, PI]:
		var x := from
		while x < to - 0.05:
			var piece := minf(_random.randf_range(0.9, 1.9), to - x)
			if to - x - piece < 0.4:
				piece = to - x
			var face := 0.075 + _random.randf() * 0.03
			var place := line * Transform3D(Basis(Vector3.UP, side) * Basis(Vector3.BACK, _random.randf_range(-0.008, 0.008)),
					Vector3(x + piece * 0.5, middle.y, face if side == 0.0 else -face))
			if _random.randf() < boards:
				_scrap.planks(place, piece, high - low, UndercityMap.BOARDS[_random.randi() % 4], _random)
			else:
				_scrap.sheet(place, piece + 0.06, high - low, UndercityMap.RUST[_random.randi() % 9].lightened(0.08))
			x += piece


func _roof(base: Transform3D, wide: float, deep: float, tall: float) -> void:
	_scrap.stuff = WOOD
	_scrap.box(base * Transform3D(Basis(), Vector3(0.0, tall + 0.05, -deep * 0.5)), Vector3(wide + 0.5, 0.1, deep + 0.5), Color("40362e"))
	var beams := int(wide / 2.4)
	for beam in beams:
		_scrap.box(base * Transform3D(Basis(), Vector3((beam + 0.5) / beams * wide - wide * 0.5, tall - 0.1, -deep * 0.5)), Vector3(0.18, 0.22, deep - 0.1), Color("4a3c32"))
	_scrap.stuff = METAL
	_scrap.wall(base * Transform3D(Basis(), Vector3(0.0, tall + 0.1, -deep * 0.5)), Vector3(wide + 0.4, 0.25, deep + 0.4))
	var strips := int(wide / 1.3)
	for strip in strips:
		var x := (strip + 0.5) / strips * wide - wide * 0.5
		var turn := Basis(Vector3.UP, _random.randf_range(-0.03, 0.03)) * Basis(Vector3.RIGHT, PI * 0.5 + 0.035)
		_scrap.sheet(base * Transform3D(turn, Vector3(x, tall + 0.36 + strip % 2 * 0.04, -deep * 0.5)), wide / strips + 0.25, deep + _random.randf_range(0.7, 1.3), UndercityMap.RUST[_random.randi() % 9].darkened(0.1))
		if _random.randf() < 0.5:
			_scrap.put("tire", base * Transform3D(Basis(), Vector3(x, tall + 0.42, -_random.randf_range(1.0, deep - 1.0))), Color("38373c"))


func _board(base: Transform3D, text: String, at: Vector3) -> void:
	var wide := 0.42 * text.length() + 0.5
	var place := base * Transform3D(Basis(Vector3.BACK, 0.02), at)
	_scrap.planks(place * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), 0.85, wide, Color("5c4a38"), _random)
	var letters := Label3D.new()
	letters.text = text
	letters.font_size = 96
	letters.outline_size = 0
	letters.pixel_size = 0.0062
	letters.modulate = Color("d2c296")
	letters.shaded = true
	letters.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	letters.transform = place * Transform3D(Basis(), Vector3(0.0, 0.0, 0.06))
	_map.add_child(letters)
	_map._colored_light(base * (at + Vector3(0.0, -0.3, 1.4)), UndercityMap.LAMP, 0.9, 4.5)


## A bare bulb under a tin shade. Its light may cast shadows, so it stays within the walls.
func _bulb(base: Transform3D, hook: Vector3, drop: float, energy: float, reach: float) -> void:
	var low := hook - Vector3.UP * drop
	_scrap.pipe(base * hook, base * low, 0.012, UndercityMap.DARK, 4)
	_scrap.pipe(base * low, base * (low - Vector3.UP * 0.14), 0.05, Color("56696a"), 12, "paint", 0.24)
	_scrap.pipe(base * (low - Vector3.UP * 0.1), base * (low - Vector3.UP * 0.21), 0.05, Color.WHITE, 8, "bulb", 0.03)
	_light(base * (low - Vector3.UP * 0.32), UndercityMap.LAMP, energy, reach, 0.02)
	_map._halo(base * (low - Vector3.UP * 0.18), UndercityMap.LAMP, 0.9, 0.06)


func _light(place: Vector3, color: Color, energy: float, reach: float, flicker: float) -> void:
	_map.lights._add_omni(_map, place, color, energy, reach, flicker)


## A dark, oily patch.
func _stain(place: Vector3, wide: float) -> void:
	_map._stains.append(Vector3(place.x, place.z, wide))


func _bench(place: Transform3D, wide: float, tools: bool) -> void:
	_scrap.planks(place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.92, 0.0)), 0.85, wide, Color("7a6248"), _random)
	for leg: Vector2 in [Vector2(-0.47, -0.32), Vector2(0.47, -0.32), Vector2(-0.47, 0.32), Vector2(0.47, 0.32)]:
		_scrap.stuff = WOOD
		_scrap.box(place * Transform3D(Basis(), Vector3(leg.x * wide, 0.45, leg.y)), Vector3(0.1, 0.9, 0.1), Color("5c4838"))
	_scrap.stuff = METAL
	for thing in int(wide * 2.0):
		var at := Vector3(_random.randf_range(-0.45, 0.45) * wide, 0.95, _random.randf_range(-0.3, 0.3))
		if absf(at.x) < 0.85 and not tools:
			continue
		var kind: String = ["stub", "offcut", "brick"][_random.randi() % 3]
		_scrap.put(kind, place * Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.35, 0.6)), at), UndercityMap.RUST[_random.randi() % 9].lightened(0.15))
	if tools: # Spanners in order of size on a board, and a vise.
		_scrap.stuff = WOOD
		_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 1.9, -0.5)), Vector3(wide * 0.9, 1.1, 0.04), Color("6a5640"))
		_scrap.stuff = METAL
		for tool in 12:
			var long := 0.22 + tool % 6 * 0.055
			var at := Vector3((tool % 6 - 2.5) * wide * 0.14, 2.2 - tool / 6 * 0.55, -0.45)
			_scrap.box(place * Transform3D(Basis(), at), Vector3(0.035, long, 0.02), Color("a9a69c"))
			_scrap.pipe(place * (at + Vector3(0.0, long * 0.5, -0.01)), place * (at + Vector3(0.0, long * 0.5, 0.012)), 0.045, Color("a9a69c"), 6)
		_scrap.box(place * Transform3D(Basis(), Vector3(wide * 0.36, 1.05, 0.25)), Vector3(0.18, 0.2, 0.3), Color("4c6062"))
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, 0.48, 0.0)), Vector3(wide, 0.96, 0.85))


func _shelves(place: Transform3D, wide: float) -> void:
	_scrap.stuff = WOOD
	for level in 4:
		_scrap.box(place * Transform3D(Basis(), Vector3(0.0, 0.35 + level * 0.65, 0.0)), Vector3(wide, 0.05, 0.5), Color("6a5640"))
	for side: float in [-0.5, 0.0, 0.5]:
		_scrap.box(place * Transform3D(Basis(), Vector3(side * wide, 1.25, -0.2)), Vector3(0.08, 2.5, 0.08), Color("5c4838"))
	_scrap.stuff = METAL
	for level in 4:
		var x := -wide * 0.45
		while x < wide * 0.45:
			var at := Vector3(x, 0.38 + level * 0.65, _random.randf_range(-0.08, 0.08))
			match _random.randi() % 4:
				0: _scrap.pipe(place * at, place * (at + Vector3.UP * _random.randf_range(0.15, 0.35)), 0.1, UndercityMap.CLOTHS[_random.randi() % 5], 9)
				1: _scrap.box(place * Transform3D(Basis(Vector3.UP, _random.randf_range(-0.2, 0.2)), at + Vector3.UP * 0.13), Vector3(0.28, 0.26, 0.3), UndercityMap.BOARDS[_random.randi() % 4])
				2: _scrap.pipe(place * (at + Vector3(0.0, 0.16, -0.04)), place * (at + Vector3(0.0, 0.16, 0.04)), 0.16, UndercityMap.BRASS, 9)
				3: _scrap.put("stub", place * Transform3D(Basis(Vector3.UP, 1.4).scaled(Vector3.ONE * 0.5), at), UndercityMap.STEEL)
			x += _random.randf_range(0.32, 0.5)
	_scrap.wall(place * Transform3D(Basis(), Vector3(0.0, 1.25, 0.0)), Vector3(wide, 2.5, 0.55))
