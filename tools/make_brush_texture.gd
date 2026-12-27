extends SceneTree
## Paints art/brush.png: a repeating tile of overlapping brush strokes.
## Only needs running again if you want different strokes.

const SIZE: int = 512
const STROKES: int = 2600


func _initialize() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var pixels := PackedFloat32Array()
	pixels.resize(SIZE * SIZE)
	pixels.fill(0.5)
	for stroke in STROKES:
		var center := Vector2(random.randf(), random.randf()) * SIZE
		var angle := random.randf_range(-0.55, 0.55) + (PI * 0.5 if random.randf() < 0.25 else 0.0)
		var along := Vector2.from_angle(angle)
		var half_length := random.randf_range(18.0, 46.0)
		var half_width := random.randf_range(4.0, 10.0)
		var tone := clampf(random.randfn(0.5, 0.2), 0.0, 1.0)
		var bristle := random.randf() * 100.0
		var reach := int(half_length + half_width)
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var u := (x * along.x + y * along.y) / half_length
				var v := (-x * along.y + y * along.x) / half_width
				if absf(u) > 1.0 or absf(v) > 1.0:
					continue
				var streak := sin(v * 9.0 + bristle) * 0.5 + sin(v * 23.0 + bristle * 1.7) * 0.5
				var cover := (1.0 - u * u * u * u) * (1.0 - v * v * v * v)
				cover = clampf(cover * (0.85 + 0.35 * streak), 0.0, 1.0) * 0.8
				var column := posmod(int(center.x) + x, SIZE)
				var row := posmod(int(center.y) + y, SIZE)
				var index := row * SIZE + column
				pixels[index] = lerpf(pixels[index], tone + streak * 0.05, cover)
	var picture := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_L8)
	for index in pixels.size():
		var tone := clampf(pixels[index], 0.0, 1.0)
		picture.set_pixel(index % SIZE, index / SIZE, Color(tone, tone, tone))
	DirAccess.make_dir_recursive_absolute("res://art")
	picture.save_png("res://art/brush.png")
	quit()
