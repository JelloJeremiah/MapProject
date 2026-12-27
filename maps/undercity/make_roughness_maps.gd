extends SceneTree
## Paints the roughness maps for the undercity's scrap: metal, wood and cloth. Each repeats seamlessly.
## Red is roughness (dark is shiny), green is where rust or dirt settles, blue is height for dents and grain.
## Usage: <godot> --headless --path . -s res://maps/undercity/make_roughness_maps.gd, then --import

const SIZE: int = 512
const FOLDER: String = "res://maps/undercity/textures/"

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 5
	var broad := _noise(1, 0.012, 4)
	var fine := _noise(2, 0.06, 4)
	var grit := _noise(3, 0.25, 2)
	var pits := _noise(4, 0.035, 5)
	var scratches := _scratches(420)
	var metal := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var wood := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var cloth := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var wide := broad.get_pixel(x, y).r
			var small := fine.get_pixel(x, y).r
			var dust := grit.get_pixel(x, y).r
			var pit := pits.get_pixel(x, y).r
			# Metal: greasy smooth paint, scratched bright, with rough scabs of rust.
			var rust := smoothstep(0.5, 0.62, wide * 0.45 + pit * 0.55)
			var scratch := scratches[y * SIZE + x] * (1.0 - rust)
			var rough := lerpf(0.36 + small * 0.26 + dust * 0.06, 0.88 + dust * 0.12, rust) - scratch * 0.2
			var height := 0.5 + (small - 0.5) * 0.2 + rust * (0.12 + (dust - 0.5) * 0.45) - scratch * 0.25
			metal.set_pixel(x, y, Color(clampf(rough, 0.0, 1.0), rust, clampf(height, 0.0, 1.0)))
			# Wood: grain runs up and down. Weathered ridges are dull, handled hollows a little smoother.
			var bend := (wide - 0.5) * 60.0
			var grain := fine.get_pixel(posmod(int(x * 5.0 + bend), SIZE), int(y * 0.25) if y < SIZE / 2 else int((SIZE - 1 - y) * 0.25)).r
			var crack := smoothstep(0.66, 0.76, grain)
			wood.set_pixel(x, y, Color(clampf(0.66 + grain * 0.26 + crack * 0.15 + dust * 0.06, 0.0, 1.0), smoothstep(0.45, 0.7, wide * 0.6 + grain * 0.4), clampf(0.8 - grain * 0.4 - crack * 0.4, 0.0, 1.0)))
			# Cloth: a coarse weave, with worn, greasy patches.
			var weave := 0.5 + 0.25 * (sin(x * TAU / 8.0) * signf(sin(y * TAU / 16.0)) + sin(y * TAU / 8.0) * signf(sin(x * TAU / 16.0)))
			var grease := smoothstep(0.55, 0.7, wide * 0.6 + small * 0.4)
			cloth.set_pixel(x, y, Color(clampf(0.95 - grease * 0.27 - weave * 0.06, 0.0, 1.0), grease, weave))
	DirAccess.make_dir_recursive_absolute(FOLDER)
	metal.save_png(FOLDER + "metal_roughness.png")
	wood.save_png(FOLDER + "wood_roughness.png")
	cloth.save_png(FOLDER + "cloth_roughness.png")
	print("Painted 3 roughness maps")
	quit()


func _noise(number: int, often: float, layers: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = often
	noise.fractal_octaves = layers
	return noise.get_seamless_image(SIZE, SIZE)


## Fine lines at all angles, wrapping around the edges.
func _scratches(count: int) -> PackedFloat32Array:
	var marks := PackedFloat32Array()
	marks.resize(SIZE * SIZE)
	for line in count:
		var at := Vector2(_random.randf(), _random.randf()) * SIZE
		var way := Vector2.from_angle(_random.randf() * TAU)
		var deep := _random.randf_range(0.3, 1.0)
		var long := _random.randi_range(15, 130)
		for step in long:
			var fade := sin(PI * step / long)
			marks[posmod(int(at.y), SIZE) * SIZE + posmod(int(at.x), SIZE)] = deep * fade
			at += way
			way = way.rotated(_random.randf_range(-0.01, 0.01))
	return marks
