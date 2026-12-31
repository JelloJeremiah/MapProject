class_name MapShore
extends RefCounted
## Tells every shader where a map's water lies, so that banks, stones, cliffs and buildings
## get wet beside it and the water laps against them. It asks MapLand, so any kind of water works.

## Metres from the water's middle line (or a pool's rim) where land can be wet, and where it no longer is.
const WET_TO: float = 3.6
const DRY_FROM: float = 6.0

var _picture: ImageTexture # Kept here, because shaders do not keep it alive.


func lay(land: MapLand) -> void:
	if land.river == null and land.lake == null and land.streams.is_empty():
		RenderingServer.global_shader_parameter_set(&"shore_area", Vector4.ZERO)
		return
	var corner := Vector2(-land.size_x * 0.5, -land.size_z * 0.5)
	var rows: Array[PackedFloat32Array] = []
	rows.resize(land.size_z + 1)
	var measure := func(row: int) -> void:
		var line := PackedFloat32Array()
		for column in land.size_x + 1:
			var x := corner.x + column
			var z := corner.y + row
			if land.lake != null and land.is_far_from_streams(x, z): # Most of a large map, answered quickly.
				var away := maxf(land.lake.from_shore(x, z) + LakeShape.RIM, 0.0)
				if land.river == null:
					line.append(land.lake.level)
					line.append(1.0 - smoothstep(WET_TO, DRY_FROM, away))
					continue
			var near := 1.0 - smoothstep(WET_TO, DRY_FROM, land.from_water(x, z))
			line.append(land.water_level(x, z))
			line.append(near if land.has_water(z) else 0.0)
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, land.size_z + 1, LandGrid.THREADS, true))
	var all := PackedFloat32Array()
	for row in rows:
		all.append_array(row)
	var image := Image.create_from_data(land.size_x + 1, land.size_z + 1, false, Image.FORMAT_RGF, all.to_byte_array())
	image.convert(Image.FORMAT_RGH) # Every graphics card can blend these smoothly.
	_picture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set(&"shore_map", _picture.get_rid())
	# Half a metre outward, so the middle of each dot falls on its own metre.
	RenderingServer.global_shader_parameter_set(&"shore_area", Vector4(
			corner.x - 0.5, corner.y - 0.5, 1.0 / (land.size_x + 1), 1.0 / (land.size_z + 1)))
