class_name LakeShape
extends RefCounted
## Where a map's lake lies. A map extends this and says in `shore_at` how far each place is from the shore; MapLand,
## MapLake, boats and swimmers all ask `from_shore`. Call `measure` once at the end of the land's `_init`: everything asks
## so often that looking the answer up in a grid makes the map open seconds sooner. The lake is level, and on a map with a `far_land` it goes on into the lakes of that landscape.

## MapLand.from_water counts from this far out in the water, so that plants and lights keep off the wet edge.
const RIM: float = 2.0

## Height of the water.
var level: float = -1.0
## A pond ends at its own shore: nothing of it is drawn beyond, however low the land there lies. A map with one leaves `lake_level` alone.
var is_pond: bool = false
## Metres over which the land comes down to the water, and how steep its beach is.
var beach: float = 16.0
var beach_slope: float = 0.1
## How deep it gets, and how far out from the shore.
var depth: float = 7.0
var deep_from: float = 9.0
var deep_to: float = 48.0


var _grid: LandGrid


## Metres from the shoreline: positive on land, negative on the water. Islands are land too. Maps answer this one.
func shore_at(_x: float, _z: float) -> float:
	return INF


## The same, for everybody to ask.
func from_shore(x: float, z: float) -> float:
	return _grid.at(x, z) if _grid != null and _grid.covers(x, z) else shore_at(x, z)


## Works out the shore everywhere within `reach` metres of the middle.
func measure(reach: float) -> void:
	_grid = LandGrid.new(shore_at, reach, 2.0)


## Lowers the ground to a gentle beach and a bed that falls away. Pass the land through this before `settle`.
func carve(ground: float, x: float, z: float) -> float:
	var away := from_shore(x, z)
	if away >= beach:
		return ground
	if away >= 0.0:
		return lerpf(level + away * beach_slope, maxf(ground, level + 0.3), smoothstep(0.0, beach, away))
	return level + maxf(away, -12.0) * beach_slope - (depth - 1.2) * smoothstep(deep_from, deep_to, -away)


func plane() -> Plane:
	return Plane(Vector3.UP, level)
