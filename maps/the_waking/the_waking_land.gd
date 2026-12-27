class_name TheWakingLand
extends MapLand
## A lonely rock in a black sea, with a headland to the north, a bay of ribs to the south,
## and a pit in the east that is not a pit.

const RADIUS: float = 38.0
const SEA: float = -26.0
const SEABED: float = -40.0
const ALTAR := Vector2(0.0, -35.0)
const HEART := Vector2(-22.0, -1.0)
const MAW := Vector2(20.0, 1.0)
## Radius of the throat, where nobody may stand, and of the slope around it.
const THROAT: float = 4.4
const MAW_RIM: float = 13.0
const RAW := Color("5a2a35")


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 124
	size_z = 128
	far_radius = 0.0
	set_play_area(Rect2(-38.0, -44.0, 76.0, 86.0))


## Distance from the middle to the edge, in a direction.
func lip(way: Vector2) -> float:
	var reach := RADIUS + _noise.get_noise_2d(way.x * RADIUS, way.y * RADIUS + 400.0) * 7.0
	return reach + 10.0 * smoothstep(0.86, 0.985, -way.y) + 8.0 * smoothstep(0.86, 0.98, way.y)


func from_drop(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	return lip(spot.normalized()) - spot.length()


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / 62.0


func can_stand(x: float, z: float) -> bool:
	return super(x, z) and Vector2(x, z).distance_to(MAW) > THROAT + 1.4


func height_at(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var level := _noise.get_noise_2d(x, z) * 2.0
	level = lerpf(1.3, level, smoothstep(4.0, 15.0, spot.distance_to(ALTAR)))
	level = lerpf(-4.6, level, smoothstep(THROAT, MAW_RIM, spot.distance_to(MAW)))
	return lerpf(level, SEABED, 1.0 - smoothstep(-9.0, 0.5, from_drop(x, z)))


## Bare stone, turning to raw skin around the heart, the mouth and the ribs.
func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var color := super(x, z, height, upness, colors)
	var spot := Vector2(x, z)
	var ragged := _noise.get_noise_2d(x * 5.0, z * 5.0 + 70.0) * 5.0
	var raw := 1.0 - smoothstep(7.0, 15.0, spot.distance_to(MAW) + ragged)
	raw = maxf(raw, 1.0 - smoothstep(4.0, 11.0, spot.distance_to(HEART) + ragged))
	raw = maxf(raw, (1.0 - smoothstep(4.5, 8.5, absf(x) + ragged)) * smoothstep(3.0, 14.0, z) * 0.7)
	return color.lerp(RAW, raw * 0.85)
