class_name RiverCourse
extends RefCounted
## Where a map's river runs. Rivers run from south to north: from high z to low z.
## A map extends this to bend the river, and MapLand and MapRiver both follow it.

## Half the width of the drawn water, in metres. The banks cover its edges.
const HALF_WIDTH: float = 3.0

## Height of the water where z is 0, and how much it rises for each metre south.
## The water lies in one flat, gently sloping plane, which reflections need.
var level_at_zero: float = -0.7
var slope: float = 0.008
## The stretch characters can wade in, as z.
var starts: float = 60.0
var ends: float = -60.0
## How far north plants line the banks, as z.
var banks_end: float = -56.0
## A round pool in the river. A radius of 0 means there is none.
var pool: Vector2
var pool_radius: float = 0.0
## Whether the river wells up in the pool, instead of coming from farther south.
var is_spring: bool = false
## Where a waterfall lands in the pool, as z, if `has_source_fall`. A brook feeds it from `brook_from`.
var has_source_fall: bool = false
var fall_foot: float
var brook_from: float
## Whether the river leaves over a cliff at `ends`.
var has_end_fall: bool = false


## Middle of the river, as x.
func center(_z: float) -> float:
	return 0.0


func level(z: float) -> float:
	return level_at_zero + z * slope


func plane() -> Plane:
	return Plane(Vector3(0.0, 1.0, -slope).normalized(), Vector3(0.0, level_at_zero, 0.0))


## Metres from the middle of the river. The pool counts as a very wide piece of river.
func distance(x: float, z: float) -> float:
	var from_pool := INF
	if pool_radius > 0.0:
		from_pool = maxf(Vector2(x, z).distance_to(pool) - pool_radius, 0.0)
		if is_spring and z > pool.y:
			return from_pool
	return minf(absf(x - center(z)), from_pool)


func half_width(z: float) -> float:
	if pool_radius <= 0.0:
		return HALF_WIDTH
	var reach := pool_radius + 3.0
	return maxf(HALF_WIDTH, sqrt(maxf(reach * reach - (z - pool.y) ** 2.0, 0.0)))


## 1 in the river and 0 where its banks end. `away` comes from `distance`.
func bed(away: float) -> float:
	return 1.0 - smoothstep(2.5, 11.0, away)


## Presses the river bed and its banks into the ground.
func carve(ground: float, z: float, away: float) -> float:
	var channel := level(z) + 0.35 - 0.8 * (1.0 - smoothstep(1.3, 2.9, away))
	return lerpf(ground, channel, bed(away))
