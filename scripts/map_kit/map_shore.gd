class_name MapShore
extends RefCounted
## Tells every shader where a map's water lies, so that banks, stones, cliffs and buildings
## get wet beside it and the water laps against them. It asks MapLand, so any kind of water works.

## Metres from the water's middle line (or a pool's rim) where land can be wet, and where it no longer is.
const WET_TO: float = 3.6
const DRY_FROM: float = 6.0

var _picture: ImageTexture # Kept here, because shaders do not keep it alive.


func lay(land: MapLand) -> void:
	if land.river == null and land.lake == null:
		RenderingServer.global_shader_parameter_set(&"shore_area", Vector4.ZERO)
		return
	var image := Image.create_empty(land.size_x + 1, land.size_z + 1, false, Image.FORMAT_RGF)
	var corner := Vector2(-land.size_x * 0.5, -land.size_z * 0.5)
	var rows: Array[PackedColorArray] = []
	rows.resize(land.size_z + 1)
	var measure := func(row: int) -> void:
		var line := PackedColorArray()
		for column in land.size_x + 1:
			var x := corner.x + column
			var z := corner.y + row
			var near := 1.0 - smoothstep(WET_TO, DRY_FROM, land.from_water(x, z))
			line.append(Color(land.water_level(x, z), near if land.has_water(z) else 0.0, 0.0))
		rows[row] = line
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(measure, land.size_z + 1, LandGrid.THREADS, true))
	for row in land.size_z + 1:
		for column in land.size_x + 1:
			image.set_pixel(column, row, rows[row][column])
	image.convert(Image.FORMAT_RGH) # Every graphics card can blend these smoothly.
	_picture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set(&"shore_map", _picture.get_rid())
	# Half a metre outward, so the middle of each dot falls on its own metre.
	RenderingServer.global_shader_parameter_set(&"shore_area", Vector4(
			corner.x - 0.5, corner.y - 0.5, 1.0 / (land.size_x + 1), 1.0 / (land.size_z + 1)))
