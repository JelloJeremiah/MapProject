class_name MapGlow
extends RefCounted
## Lamps, signs, furnaces and lit windows color the ground and the walls near them. Real lights are few and costly, so
## the light of everything else is worked out once, when the map opens, into a picture that shaders read
## (`glow_at` in shaders/nearby.gdshaderinc). It asks MapLights and MapWindows what glows, so nothing has to be listed.
## How strong it is follows the hour: `glow_air`, set by Atmosphere.

## Dots for each metre.
const FINE: int = 2
## A glow this near a real light belongs to it, and lights nothing a second time.
const SAME: float = 1.6
## How far light from a window falls on the ground.
const WINDOW_REACH: float = 6.5
## Windows higher than this above the ground are too far up to be seen on it.
const HIGHEST: float = 9.0
## Bands of the picture that are worked out side by side.
const BANDS: int = 24


## Something that glows.
class Source:
	var spot: Vector2
	var height: float ## In the world.
	var above: float ## The ground below it.
	var light: Vector3 ## Color and strength.
	var reach: float
	var way: Vector2 ## Where a window looks. Zero shines all around.


var sources: Array[Source] = []

var _land: MapLand
var _picture: ImageTexture # Kept here, because shaders do not keep it alive.
var _solid: PackedByteArray
var _solid_wide: int
var _solid_high: int
var _wide: int
var _high: int
var _bands: Array[PackedByteArray] = []


## Call when everything stands and `measured` has been laid.
func lay(map: GameMap, measured: MapNearby) -> void:
	_land = map.terrain
	_gather(map)
	if sources.is_empty():
		clear()
		return
	var solid := measured.solid_picture()
	_solid = solid.get_data()
	_solid_wide = solid.get_width()
	_solid_high = solid.get_height()
	_wide = _land.size_x * FINE
	_high = _land.size_z * FINE
	_bands.resize(BANDS)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_shine, BANDS, LandGrid.THREADS, true))
	var bytes := PackedByteArray()
	for band in _bands:
		bytes.append_array(band)
	_bands.clear()
	_solid = PackedByteArray()
	var image := Image.create_from_data(_wide, _high, false, Image.FORMAT_RGBAF, bytes)
	image.convert(Image.FORMAT_RGBAH)
	_picture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set(&"glow_map", _picture.get_rid())
	RenderingServer.global_shader_parameter_set(&"glow_share", map.near_glow)


static func clear() -> void:
	RenderingServer.global_shader_parameter_set(&"glow_share", 0.0)


# --- What glows ---

func _gather(map: GameMap) -> void:
	var real: Array[Vector3] = []
	for one in map.lights.lit:
		real.append(one.light.global_position)
	for halo in map.lights.halos:
		var place: Vector3 = halo.node.global_position
		if _travels(halo.node) or real.any(func(lamp: Vector3) -> bool: return lamp.distance_to(place) < SAME):
			continue
		_add(place, halo.color, clampf(2.5 + halo.size * 1.3, 3.5, 10.0), clampf(0.8 + halo.size * 0.45, 1.0, 3.0), Vector2.ZERO)
	for one in map.glows:
		_add(one[0], one[1], one[2], one[3], Vector2.ZERO)
	if not is_instance_valid(map.windows) or not map.windows.is_inside_tree():
		return
	for window in map.windows.shining(real):
		var place: Transform3D = window[0]
		var size: Vector2 = window[1]
		var way := Vector2(place.basis.z.x, place.basis.z.z).normalized()
		_add(place.origin, MapLights.LAMPLIGHT, WINDOW_REACH, clampf(sqrt(size.x * size.y), 0.5, 1.8) * 2.0, way)


func _add(place: Vector3, color: Color, reach: float, power: float, way: Vector2) -> void:
	var source := Source.new()
	source.spot = Vector2(place.x, place.z)
	if absf(place.x) > _land.size_x * 0.5 or absf(place.z) > _land.size_z * 0.5:
		return
	source.height = place.y
	source.above = place.y - _land.height_at(place.x + way.x, place.z + way.y)
	if source.above > HIGHEST or source.above < -1.0:
		return
	# Only the hue of a color counts: how bright a thing is drawn says little about how much light it gives.
	var light := color.srgb_to_linear()
	var most := maxf(light.r, maxf(light.g, light.b))
	# A little paler than the lamp itself, or brown earth turns red.
	source.light = (Vector3(light.r, light.g, light.b) / maxf(most, 0.05)).lerp(Vector3.ONE, 0.16) * power
	source.reach = reach
	source.way = way
	sources.append(source)


## Trains carry their glow away with them.
func _travels(node: Node) -> bool:
	while node != null:
		if node.has_meta(&"travels"):
			return true
		node = node.get_parent()
	return false


# --- Where the light falls ---

## One band of the picture. Runs on several threads, so it only reads.
func _shine(band: int) -> void:
	var from := _high * band / BANDS
	var to := _high * (band + 1) / BANDS
	var sums := PackedFloat32Array()
	sums.resize(_wide * (to - from) * 4)
	var corner := Vector2(_land.size_x, _land.size_z) * 0.5
	for source in sources:
		var middle := (source.spot + corner) * FINE
		var reach := source.reach * FINE
		var last := mini(ceili(middle.y + reach), to - 1)
		for y in range(maxi(floori(middle.y - reach), from), last + 1):
			for x in range(maxi(floori(middle.x - reach), 0), mini(ceili(middle.x + reach), _wide - 1) + 1):
				var spot := Vector2(x + 0.5, y + 0.5) / FINE - corner
				var toward := spot - source.spot
				var away := toward.length()
				if away >= source.reach:
					continue
				var amount := 1.0 - away / source.reach
				amount *= amount / (1.0 + 0.16 * (away * away + source.above * source.above * 0.4))
				if source.way != Vector2.ZERO:
					var ahead := toward.dot(source.way)
					if ahead <= 0.0:
						continue
					# The higher a window, the farther out its light lands.
					amount *= smoothstep(0.0, 0.5 + source.above * 0.3, ahead) * lerpf(0.15, 1.0, ahead / away) * 1.5
				if amount < 0.004 or _is_hidden(spot, source.spot, away):
					continue
				var index := ((y - from) * _wide + x) * 4
				var strength := amount * maxf(source.light.x, maxf(source.light.y, source.light.z))
				sums[index] += source.light.x * amount
				sums[index + 1] += source.light.y * amount
				sums[index + 2] += source.light.z * amount
				sums[index + 3] += source.height * strength
	for index in range(0, sums.size(), 4):
		var most := maxf(sums[index], maxf(sums[index + 1], sums[index + 2]))
		if most > 0.0:
			sums[index + 3] /= most
	_bands[band] = sums.to_byte_array()


## Whether something solid stands between. What the light sits in, and what it falls on, do not count.
func _is_hidden(spot: Vector2, source: Vector2, away: float) -> bool:
	var way := (source - spot) / maxf(away, 0.001)
	var corner := Vector2(_land.size_x, _land.size_z) * 0.5
	var step := 0.6
	while step < away - 0.9:
		var at := (spot + way * step + corner) * MapNearby.FINE
		var x := clampi(int(at.x), 0, _solid_wide - 1)
		var y := clampi(int(at.y), 0, _solid_high - 1)
		if _solid[(y * _solid_wide + x) * 4] > 252:
			return true
		step += 0.4
	return false
