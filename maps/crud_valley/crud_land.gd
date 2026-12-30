class_name CrudLand
extends MapLand
## The height formula of the first valley, unchanged, as answers to the questions today's game asks a land.

## Ground size in metres. The walkable floor is an oval inside it.
const SIZE_X: int = 128
const SIZE_Z: int = 160
const FLOOR_RADIUS := Vector2(44.0, 62.0)

var _floor_bumps: float


func _init(map_seed: int, walls: float, floor_bumps: float) -> void:
	super(map_seed) # Its bumps come from the same noise as the first valley's.
	wall_height = walls
	_floor_bumps = floor_bumps
	size_x = SIZE_X
	size_z = SIZE_Z
	far_radius = 0.0


func bumps() -> FastNoiseLite:
	return _noise


## 0 at the middle of the valley, about 1 where the walls begin.
func edge_distance(x: float, z: float) -> float:
	var oval := Vector2(x / FLOOR_RADIUS.x, z / FLOOR_RADIUS.y).length()
	return oval + _noise.get_noise_2d(x + 500.0, z) * 0.12


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.88, 1.2, edge_distance(x, z))


func height_at(x: float, z: float) -> float:
	var rim := wall_height * (1.0 + 0.5 * _noise.get_noise_2d(x, z + 900.0))
	return _noise.get_noise_2d(x, z) * _floor_bumps * 2.0 + wall_at(x, z) * rim


func normal_at(x: float, z: float) -> Vector3:
	var slope_x := height_at(x - 0.5, z) - height_at(x + 0.5, z)
	var slope_z := height_at(x, z - 0.5) - height_at(x, z + 0.5)
	return Vector3(slope_x, 1.0, slope_z).normalized()
