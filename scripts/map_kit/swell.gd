class_name Swell
extends RefCounted
## The waves of lakes, for whatever floats on them. The same sum as shaders/swell.gdshaderinc: change both together.

const WAVES: Array[Vector4] = [Vector4(0.86, 0.51, 10.0, 0.105), Vector4(0.42, 0.91, 6.4, 0.075), Vector4(0.99, -0.17, 4.2, 0.052), Vector4(-0.36, 0.93, 2.8, 0.030)]

static var now: float = 0.0 ## The lake's clock, which MapLake runs and hands to the shader.
static var strength: float = 0.0 ## `waves` of the map with the lake, 0 without one.


## How far the water stands above its level here, over ground this deep.
static func height_at(x: float, z: float, deep: float) -> float:
	if strength <= 0.0:
		return 0.0
	var total := 0.0
	for index in 4:
		var wave := WAVES[index]
		var often := TAU / wave.z
		var bent := 0.9 * sin((z * wave.x - x * wave.y) * often * 0.23 + index * 1.7)
		var turn := (x * wave.x + z * wave.y) * often - now * sqrt(9.8 * often) * 0.62 + bent
		total += wave.w * (2.0 * pow(sin(turn) * 0.5 + 0.5, 1.6) - 0.9)
	return total * (0.78 + 0.22 * sin(x * 0.021 + z * 0.017 + now * 0.11)) * strength * smoothstep(0.1, 1.0, deep)
