class_name Combat
extends Node3D
## A fight: everybody stands on squares and moves from square to square. The DM screen starts and ends it.
## Who stands where is always read from where they are, so nothing can get out of step.

const PARTY_COLOR := Color(0.45, 0.95, 0.60)
## Players farther than this from every foe are brought to the edge of the fight.
const NEARBY: float = 30.0
## Metres per second for players. Faster characters hold back here, or they would overshoot their square.
const RUN: float = 4.8
const SMALLEST: float = 15.0
const LARGEST: float = 36.0
## Seconds without getting nearer before somebody is simply set down where they were going.
const PATIENCE: float = 1.2
## How many squares everybody can move, until the rules say otherwise.
const MOVE: int = 6
## Players run at least this many squares, and walk less.
const RUNS: int = 2

var active: bool = false
## The encounter being fought.
var title: String = ""
var grid := CombatGrid.new()
## For fights under a roof: how high things are left standing in front and at the back, and how far around. Nothing (zero) under open sky.
var roof := Vector3.ZERO

var _creatures: Array[Creature] = []
var _party: Array[Player] = []
var _ways: Dictionary[Player, Array] = {} # Places still to pass.
var _nearest: Dictionary[Player, float] = {}
var _waited: Dictionary[Player, float] = {}
var _rings: Array[Decal] = []
var _hurrying: Dictionary[Player, bool] = {}
var _scout := CombatGrid.new() # Finds ways outside of fights. Never seen.


func _ready() -> void:
	grid.name = "Grid"
	add_child(grid)
	_scout.name = "Scout"
	add_child(_scout)


## `creatures` is the DM screen's own list, so it stays up to date by itself. Returns what went wrong, or nothing.
func begin(encounter: String, map: GameMap, creatures: Array[Creature], party: Array[Player]) -> String:
	_creatures = creatures
	_party = party
	var foes := creatures.filter(func(one: Creature) -> bool: return one.encounter == encounter)
	if foes.is_empty():
		return "Put somebody in this encounter first."
	for player in party:
		if player.vehicle != null:
			player.vehicle.release_rider()
	var starts: Array[Vector3] = []
	for foe: Creature in foes:
		starts.append(foe.place_now())
	for player in party:
		if starts.any(func(place: Vector3) -> bool: return place.distance_to(player.global_position) < NEARBY):
			starts.append(player.global_position)
	var area := Rect2(starts[0].x, starts[0].z, 0.0, 0.0)
	for start in starts:
		area = area.expand(Vector2(start.x, start.z))
	var far := 0.0
	for start in starts:
		far = maxf(far, area.get_center().distance_to(Vector2(start.x, start.z)))
	grid.survey(map.terrain, area.get_center(), clampf(far + 7.5, SMALLEST, LARGEST), starts, _people())

	# Everybody gets a square before anybody moves, the biggest first and the players last.
	var joining: Array[Creature] = []
	for one in creatures:
		if one.encounter == encounter or (not one.is_hidden() and grid.cells.has(CombatGrid.cell_at(one.place_now()))):
			joining.append(one)
	joining.sort_custom(func(a: Creature, b: Creature) -> bool: return a.squares > b.squares)
	var taken: Dictionary[Vector2i, bool] = {}
	var spots: Dictionary[Node3D, Vector3] = {}
	for one: Node3D in joining + party:
		var wide := width_of(one)
		var base := grid.nearest(_place_now(one), wide, taken)
		if base == CombatGrid.NOWHERE:
			grid.vanish()
			return "There is not enough level ground here for %s." % (one.title if one is Creature else "the players")
		for cell in CombatGrid.squares_of(base, wide):
			taken[cell] = true
		spots[one] = grid.place_of(base, wide)
	for one in joining:
		if one.is_hidden():
			one.put_at(spots[one]) # Nobody has seen it yet.
		else:
			one.walk_along([spots[one]])
	for player in party:
		if spots[player].distance_to(player.global_position) < CombatGrid.SQUARE * 1.5:
			_walk(player, [spots[player]])
		else:
			set_down(player, spots[player])
		_add_ring(player)
	active = true
	title = encounter
	roof = _find_roof(map, spots)
	grid.appear()
	return ""


func finish(at_once: bool = false) -> void:
	active = false
	title = ""
	roof = Vector3.ZERO
	_ways.clear()
	for ring in _rings:
		if is_instance_valid(ring):
			ring.queue_free()
	_rings.clear()
	if at_once:
		grid.vanish()
	else:
		grid.fade_out()


# --- Moving ---

static func width_of(who: Node3D) -> int:
	return (who as Creature).squares if who is Creature else 1


## The squares somebody would stand on at a place, or CombatGrid.NOWHERE if they cannot.
func squares_at(place: Vector3, who: Node3D) -> Vector2i:
	if place == Vector3.INF:
		return CombatGrid.NOWHERE
	var base := CombatGrid.base_at(place, width_of(who))
	return base if grid.fits(base, width_of(who), taken_by_others(who)) else CombatGrid.NOWHERE


## Where somebody can go in one move. See CombatGrid.within.
func moves_of(who: Node3D) -> Dictionary[Vector2i, Vector3i]:
	var wide := width_of(who)
	return grid.within(CombatGrid.base_at(_place_now(who), wide), wide, taken_by_others(who), MOVE)


## Sends somebody walking, square by square. False if there is no way there, or it is more than one move away.
## `far` lets the DM break that rule.
func send(who: Node3D, place: Vector3, far: bool = false) -> bool:
	if not far:
		var goal := squares_at(place, who)
		var found := moves_of(who)
		if goal == CombatGrid.NOWHERE or not found.has(goal) or found[goal].z == 0:
			return false
		var steps := grid.steps_to(goal, found, width_of(who))
		if who is Creature:
			(who as Creature).walk_along(steps)
		else:
			_walk(who as Player, steps)
		return true
	var to := squares_at(place, who)
	if to == CombatGrid.NOWHERE:
		return false
	var wide := width_of(who)
	var from := CombatGrid.base_at(who.global_position, wide)
	var way := grid.way_between(from, to, wide, taken_by_others(who))
	if way.is_empty():
		if from != to:
			return false
		way = [grid.place_of(to, wide)]
	if who is Creature:
		(who as Creature).walk_along(way)
	else:
		_walk(who as Player, way)
	return true


## The way for somebody outside of a fight: around walls and drops if there is one, or else straight there.
func way_outside(map: GameMap, who: Creature, to: Vector3) -> Array[Vector3]:
	var from := who.global_position
	var straight: Array[Vector3] = [to]
	var away := Vector2(to.x - from.x, to.z - from.z).length()
	if away < 1.0 or away > 70.0 or _is_clear(from, to):
		return straight
	_scout.survey(map.terrain, Vector2(from.x + to.x, from.z + to.z) * 0.5, away * 0.5 + 9.0, [from], _people(), false)
	if _scout.cells.is_empty():
		return straight
	var start := _scout.nearest(from, 1, {})
	var end := _scout.nearest(to, 1, {})
	if end == CombatGrid.NOWHERE or _scout.cells[end].distance_to(to) > CombatGrid.SQUARE * 1.5:
		return straight
	var steps := _scout.way_between(start, end, 1, {})
	if steps.is_empty():
		return straight
	steps[-1] = to
	# Cut across wherever nothing is in the way, so nobody outside of a fight walks in squares.
	var way: Array[Vector3] = []
	var here := from
	var next := 0
	while next < steps.size():
		var farthest := next
		for index in range(mini(next + 12, steps.size() - 1), next, -1):
			if _is_clear(here, steps[index]):
				farthest = index
				break
		here = steps[farthest]
		way.append(here)
		next = farthest + 1
	return way


## Whether somebody could walk straight from one place to the other.
func _is_clear(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var people := _people()
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var side := flat.normalized().cross(Vector3.UP) * 0.35
	var count := ceili(flat.length() / 0.8)
	var last := from
	for index in range(1, count + 1):
		var spot := from + flat * (float(index) / count)
		spot.y = last.y
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.9, spot + Vector3.DOWN * 0.9, 1, people))
		if hit.is_empty():
			return false
		for shift: Vector3 in [side, -side]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(last + shift + Vector3.UP, (hit["position"] as Vector3) + shift + Vector3.UP, 1, people)).is_empty():
				return false
		last = hit["position"]
	return absf(last.y - to.y) < 1.0


## The DM screen's own list, so ways can be found before any fight has begun.
func know(creatures: Array[Creature], party: Array[Player]) -> void:
	_creatures = creatures
	_party = party


## Whether a player should run right now.
func is_hurrying(player: Player) -> bool:
	return is_walking(player) and _hurrying.get(player, false)


## The free place on the grid nearest to somebody who joins later, or who was moved by hand.
func place_near(place: Vector3, who: Node3D) -> Vector3:
	var base := grid.nearest(place, width_of(who), taken_by_others(who))
	return place if base == CombatGrid.NOWHERE else grid.place_of(base, width_of(who))


func taken_by_others(who: Node3D) -> Dictionary[Vector2i, bool]:
	var taken: Dictionary[Vector2i, bool] = {}
	for one: Node3D in _creatures + _party:
		if one == who or (one is Creature and (one as Creature).is_hidden()):
			continue
		for cell in CombatGrid.squares_of(CombatGrid.base_at(_place_now(one), width_of(one)), width_of(one)):
			taken[cell] = true
	return taken


## Which way a player should walk right now. `main.gd` passes it on.
func push_for(player: Player, delta: float) -> Vector3:
	var way: Array = _ways.get(player, [])
	if way.is_empty():
		return Vector3.ZERO
	var ahead: Vector3 = way[0] - player.global_position
	ahead.y = 0.0
	var away := ahead.length()
	var last := way.size() == 1
	if away < _nearest[player] - 0.02:
		_nearest[player] = away
		_waited[player] = 0.0
	else:
		_waited[player] += delta
	if away < (0.08 if last else 0.3) or _waited[player] > PATIENCE:
		if last or _waited[player] > PATIENCE:
			set_down(player, way[0])
		way.pop_front()
		_nearest[player] = INF
		_waited[player] = 0.0
		return Vector3.ZERO if last else push_for(player, 0.0)
	if _hurrying.get(player, false):
		var left := away
		for index in range(1, way.size()):
			left += (way[index] as Vector3).distance_to(way[index - 1])
		return ahead / away * clampf(left * 3.0, 0.7, RUN) / maxf(player.running_speed(), RUN)
	return ahead / away * (clampf(away * 2.0, 0.3, 1.0) if last else 1.0)


func is_walking(player: Player) -> bool:
	return not (_ways.get(player, []) as Array).is_empty()


## Moves a player at once, without changing where they return to after a fall.
func set_down(player: Player, place: Vector3) -> void:
	var before := player.spawn_position
	player.place_at(place + Vector3.UP * 0.02)
	player.spawn_position = before


func _walk(player: Player, way: Array[Vector3]) -> void:
	_ways[player] = way
	_hurrying[player] = way.size() >= RUNS
	_nearest[player] = INF
	_waited[player] = 0.0


func _place_now(who: Node3D) -> Vector3:
	if who is Creature:
		return (who as Creature).place_now()
	var way: Array = _ways.get(who, [])
	return who.global_position if way.is_empty() else way[-1]


# --- Around it ---

func _people() -> Array[RID]:
	var found: Array[RID] = []
	for one: CollisionObject3D in _creatures + _party:
		found.append(one.get_rid())
	return found


## If anybody has a roof overhead, it is cut away, and so are the walls in front.
func _find_roof(map: GameMap, spots: Dictionary[Node3D, Vector3]) -> Vector3:
	var space := get_world_3d().direct_space_state
	var skipped := _people()
	var rock := map.get_node_or_null("Ceiling")
	if rock != null: # A cave's roof is hidden as a whole.
		for part: CollisionObject3D in rock.find_children("*", "CollisionObject3D", true, false):
			skipped.append(part.get_rid())
	if map.terrain.ceiling_at(grid.middle.x, grid.middle.y) != INF: # In a cave the floor rises and falls, so nothing low is cut.
		var top := -INF
		for cell in grid.cells:
			top = maxf(top, grid.cells[cell].y)
		return Vector3(top + 1.0, top + 30.0, 1000.0) # The rock at the back stays, or sky would show behind it.
	var lowest := INF
	var highest := -INF
	var roofed := false
	for one in spots:
		var head := spots[one] + Vector3.UP * 1.9
		lowest = minf(lowest, spots[one].y)
		highest = maxf(highest, spots[one].y + maxf(2.6, (one as Creature).tall + 0.2 if one is Creature else 0.0))
		roofed = roofed or not space.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + Vector3.UP * 40.0, 1, skipped)).is_empty()
	return Vector3(maxf(lowest + 0.9, highest - 2.4), highest, grid.reach + 3.0) if roofed else Vector3.ZERO


## The middle of the squares (x and z), and in y how far they reach from it.
func area() -> Vector3:
	var box := Rect2(Vector2.INF, Vector2.ZERO)
	for cell in grid.cells:
		var spot := Vector2(grid.cells[cell].x, grid.cells[cell].z)
		box = Rect2(spot, Vector2.ZERO) if box.position == Vector2.INF else box.expand(spot)
	var middle := box.get_center()
	return Vector3(middle.x, box.size.length() * 0.35, middle.y)


## The corner from which the fewest fighters and squares are hidden, in degrees. `now` wins when it makes no difference.
func best_heading(tilt: float, now: float) -> float:
	var space := get_world_3d().direct_space_state
	var skipped := _people()
	var spots: Array[Vector4] = [] # And how much each matters.
	for one: Node3D in _creatures + _party:
		if one is Player or not (one as Creature).is_hidden():
			var place := _place_now(one)
			spots.append(Vector4(place.x, place.y + 1.2, place.z, 6.0))
	for index in range(0, grid.cells.size(), 5):
		var place: Vector3 = grid.cells.values()[index]
		spots.append(Vector4(place.x, place.y + 0.4, place.z, 1.0))
	var best := 0.0
	var least := INF
	for corner in 4:
		var heading := corner * 90.0 - 135.0
		var toward_eye := Basis.from_euler(Vector3(deg_to_rad(-tilt), deg_to_rad(heading), 0.0)).z
		var hidden := absf(angle_difference(deg_to_rad(heading), deg_to_rad(now)))
		for spot in spots:
			var from := Vector3(spot.x, spot.y, spot.z)
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + toward_eye * 14.0, 1, skipped)).is_empty():
				hidden += spot.w
		if hidden < least:
			least = hidden
			best = heading
	return best


func _add_ring(player: Player) -> void:
	var ring := Creature.new_ring(1)
	ring.modulate = PARTY_COLOR
	ring.emission_energy = 0.9
	player.add_child(ring)
	_rings.append(ring)
