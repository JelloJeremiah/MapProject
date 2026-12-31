class_name GreatTower
extends Node3D
## The great tower the pilgrims came to see, broken since. Laid stone by stone: every course and every block has its own depth and shade.
## It stands 900 m away, where a metre is about one point on the screen, so blocks are 3 to 6 m wide and shade is painted into them:
## neither shadows nor contact shade reach that far.

const AROUND: int = 80 ## Blocks in one course.
const COURSE: float = 4.5
const CORE: float = 14.0 ## How deep one looks into windows and the breach.
const SECTIONS: Array[Vector4] = [ # Start height, height, bottom radius, top radius.
	Vector4(0.0, 126.0, 74.0, 60.0), Vector4(126.0, 126.0, 50.0, 42.0), Vector4(252.0, 122.0, 34.0, 29.0)]
const TO_VALLEY: float = 1.86 ## The direction the valley lies in.
const BREACH := Vector2(1.28, 214.0) ## Where something struck it: direction and height.
const RING: float = 105.0

var halo: Node3D ## The shattered ring, which the map turns slowly.

var _random := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _tool: SurfaceTool


func build(random_seed: int, stone: Color, glow_color: Color) -> void:
	_random.seed = random_seed
	_noise.seed = random_seed
	_noise.frequency = 1.0
	var look := PaintKit.paint(stone)
	var glow := PaintKit.glowing(glow_color, 8.0)
	_begin()
	var walls := _walls()
	_lay(walls)
	_drop_stones()
	PaintKit.add_mesh(self, _tool.commit(), look)
	_light_windows(glow)
	_hang_ring(look, glow)


## How far out each block reaches, by course and place around. 0 is where nothing stands any more.
func _walls() -> Array[PackedFloat32Array]:
	var rows: Array[PackedFloat32Array] = []
	for index in SECTIONS.size():
		var part := SECTIONS[index]
		var count := int(part.y / COURSE)
		for course in count:
			var share := course / float(count)
			var from_top := count - 1 - course
			var row := PackedFloat32Array()
			row.resize(AROUND)
			for block in AROUND:
				var angle := block * TAU / AROUND
				var place := block % 8 # Two blocks of buttress, then six of wall.
				var plain := lerpf(part.z, part.w, share)
				var out := plain + _random.randf_range(-0.45, 0.45)
				var opening := false
				if place < 2:
					out += (6.5 - index * 1.2) * (1.0 - floorf(share * 4.0) * 0.2)
				elif place > 2 and share > 0.13 and share < 0.86:
					var beside := absf(place - 5.0) # From the middle of the niche, which ends in a pointed arch.
					if beside <= 2.0 - smoothstep(0.7, 0.86, share) * 2.2:
						out -= 3.6
						opening = beside < 1.0 and ((share > 0.2 and share < 0.42) or (share > 0.56 and share < 0.77))
				if course < 3:
					out += 7.5 - course * 2.2 # Steps at the foot.
				elif absf(share - 0.5) < 0.02:
					out = maxf(out, plain) + 2.6 # A band halfway up.
				if from_top == 1:
					out = plain + 7.5
				elif from_top == 2:
					out = plain + 5.5
				elif from_top == 3:
					out = plain + (4.5 if block % 2 == 0 else 0.5) # Brackets that carry the gallery.
				elif from_top == 0:
					out = plain + 6.8 if block % 4 < 2 else plain - 1.0 # Battlements.
				if opening:
					out = plain - CORE
				# What time and the blow have taken.
				var height := part.x + course * COURSE
				var rough := _noise.get_noise_3d(cos(angle) * 1.7, height * 0.035, sin(angle) * 1.7)
				var hit := Vector2(wrapf(angle - BREACH.x, -PI, PI) * 46.0 / 21.0, (height - BREACH.y) / 36.0).length() + rough * 0.75
				if hit < 1.0:
					out = plain - CORE + (9.0 if course % 4 == 0 else 0.0) # Torn floors show inside.
				elif hit < 1.22:
					out = minf(out, plain - _random.randf_range(1.0, 5.0))
				if from_top < 4 and rough + _random.randf_range(-0.1, 0.1) > 0.2:
					out = plain - 2.0 # Gaps in galleries and battlements.
				if index == 2:
					var left := 0.62 + 0.38 * cos(angle - 3.6) + _noise.get_noise_2d(cos(angle) * 3.0 + 9.0, sin(angle) * 3.0) * 0.5
					if share > left + _random.randf_range(-0.03, 0.03) and course > 6:
						out = 0.0
				row[block] = out
			rows.append(row)
	return rows


## Turns those depths into stone: the face of each block, and its top, bottom and sides where a neighbor stands farther in.
func _lay(rows: Array[PackedFloat32Array]) -> void:
	for course in rows.size():
		var low := course * COURSE
		var row := rows[course]
		var above: PackedFloat32Array = rows[course + 1] if course + 1 < rows.size() else PackedFloat32Array()
		for block in AROUND:
			var out := row[block]
			var beside := row[(block + 1) % AROUND]
			var higher := above[block] if not above.is_empty() else 0.0
			var a := _way(block)
			var b := _way(block + 1)
			var paint := _paint(rows, course, block)
			var up := Vector3.UP * COURSE
			var foot := Vector3.UP * low
			if out > 0.0:
				_quad(a * out + foot, b * out + foot, b * out + foot + up, a * out + foot + up, (a + b).normalized(), paint, 0.86, 1.06)
			if absf(out - higher) > 0.05:
				var facing := Vector3.UP if out > higher else Vector3.DOWN
				var color := paint * 1.12 if out > higher else paint * 0.5
				if out > higher + 1.5 and _random.randf() < 0.6: # Grass and moss settle on ledges.
					color = color.lerp(Color(0.62, 0.98, 0.42), 0.55)
				_quad(a * out + foot + up, b * out + foot + up, b * higher + foot + up, a * higher + foot + up, facing, color, 1.0, 1.0)
			if absf(out - beside) > 0.05:
				var side := b.cross(Vector3.UP) * (1.0 if out > beside else -1.0)
				if side.dot(b - a) * (out - beside) < 0.0:
					side = -side
				_quad(b * minf(out, beside) + foot, b * maxf(out, beside) + foot, b * maxf(out, beside) + foot + up, b * minf(out, beside) + foot + up, (side * 0.4 + b).normalized(), paint * 0.9 * clampf(1.1 - absf(out - beside) * 0.075, 0.22, 1.0), 0.86, 1.0) # Lit as the wall around it is, or sides would catch sun that the tower itself blocks.


## Its own shade of stone, darker the deeper it lies between its neighbors, with stains below ledges and algae at the water.
func _paint(rows: Array[PackedFloat32Array], course: int, block: int) -> Color:
	var out := rows[course][block]
	var around := 0.0
	for step in [-2, -1, 1, 2]:
		around += maxf(rows[course][posmod(block + step, AROUND)] - out, 0.0) * 0.25
	var over := maxf(rows[mini(course + 1, rows.size() - 1)][block] - out, 0.0) + maxf(rows[mini(course + 2, rows.size() - 1)][block] - out, 0.0) * 0.6
	var light := _random.randf_range(0.84, 1.14) * clampf(1.05 - around * 0.055 - over * 0.05, 0.3, 1.05)
	var color := Color(light, light, light).lerp(Color(light * 1.12, light, light * 0.86), _random.randf() * 0.7)
	var angle := block * TAU / AROUND
	var streak := smoothstep(0.1, 0.5, _noise.get_noise_2d(angle * 9.0, course * 0.05))
	color = color * (1.0 - streak * 0.28)
	var green := smoothstep(0.05, 0.45, _noise.get_noise_3d(cos(angle) * 2.6 + 5.0, course * 0.11, sin(angle) * 2.6)) * 0.5
	green = maxf(green, 0.75 * (1.0 - smoothstep(2.0, 7.0, course)))
	color = color.lerp(Color(light * 0.62, light * 0.86, light * 0.5), green)
	color.a = 1.0
	return color


func _drop_stones() -> void:
	for index in 46:
		var angle := BREACH.x + _random.randfn(0.0, 0.75)
		var away := _random.randf_range(80.0, 135.0)
		var size := Vector3(_random.randf_range(3.0, 11.0), _random.randf_range(3.0, 7.0), _random.randf_range(3.0, 9.0))
		var turn := Basis.from_euler(Vector3(_random.randf_range(-0.6, 0.6), _random.randf() * TAU, _random.randf_range(-0.6, 0.6)))
		_block(Transform3D(turn, Vector3(cos(angle) * away, _random.randf_range(6.0, 12.0), sin(angle) * away)), size, _random.randf_range(0.7, 1.0))


## Light still burns deep in a few of the upper windows.
func _light_windows(glow: Material) -> void:
	var part := SECTIONS[1]
	for bay in 10:
		var angle := (bay * 8 + 5.5) * TAU / AROUND
		if absf(wrapf(angle - TO_VALLEY, -PI, PI)) > 1.5 or bay % 4 == 1:
			continue
		var slit := BoxMesh.new()
		slit.size = Vector3(3.0, 23.0, 1.6)
		var away := lerpf(part.z, part.w, 0.66) - CORE + 3.0
		PaintKit.add_mesh(self, slit, glow, Transform3D(Basis(Vector3.UP, -angle), Vector3(cos(angle) * away, part.x + part.y * 0.665, sin(angle) * away)))


## A ring of carved blocks with a band of light inside, broken into pieces that still float.
func _hang_ring(look: Material, glow: Material) -> void:
	var tilt := Node3D.new()
	tilt.rotation = Vector3(0.52, 0.0, 0.2)
	add_child(tilt)
	halo = Node3D.new()
	halo.position = Vector3.UP * 330.0
	tilt.add_child(halo)
	_begin()
	for piece: Vector3 in [Vector3(0.1, 2.2, 0.0), Vector3(2.32, 3.6, 6.0), Vector3(3.75, 4.2, -8.0), Vector3(4.32, 6.2, 3.0)]:
		var count := int((piece.y - piece.x) / 0.045)
		for step in count:
			var from_end := mini(step, count - 1 - step)
			var angle := piece.x + (step + 0.5) * (piece.y - piece.x) / count
			var wide := RING * (piece.y - piece.x) / count
			var here := Transform3D(Basis(Vector3.UP, -angle), Vector3(cos(angle) * RING, piece.z, sin(angle) * RING))
			var carved := step % 6 == 2 and from_end > 1
			if from_end > 0 or _random.randf() < 0.5:
				_block(here, Vector3(9.0 + _random.randf_range(-0.6, 0.6), 7.0, wide * 0.97), _random.randf_range(0.86, 1.06))
			for rim: float in [-1.0, 1.0]:
				if from_end >= _random.randi_range(0, 3) and _random.randf() > 0.06:
					_block(here * Transform3D(Basis.IDENTITY, Vector3(1.4, rim * 4.7, 0.0)), Vector3(13.0 + _random.randf_range(-0.8, 0.8), 2.6, wide * 0.94), _random.randf_range(0.8, 1.12))
			if carved:
				_block(here * Transform3D(Basis.IDENTITY, Vector3(3.6, 0.0, 0.0)), Vector3(12.0, 15.0, wide * 0.6), 1.05)
		for end: float in [piece.x, piece.y]: # Splinters hang where it broke.
			for splinter in 4:
				var angle := end + (0.025 + splinter * 0.022) * (1.0 if end == piece.y else -1.0)
				var at := Vector3(cos(angle), 0.0, sin(angle)) * (RING + _random.randf_range(-7.0, 7.0)) + Vector3.UP * (piece.z + _random.randf_range(-6.0, 6.0))
				_block(Transform3D(Basis.from_euler(Vector3(_random.randf(), _random.randf() * TAU, _random.randf())), at), Vector3.ONE * _random.randf_range(1.6, 4.6), 0.95)
		PaintKit.add_mesh(halo, PaintKit.arc(RING - 5.2, 1.6, 2.6, piece.x + 0.06, piece.y - 0.06, count), glow, Transform3D(Basis(), Vector3.UP * piece.z))
	PaintKit.add_mesh(halo, _tool.commit(), look)


func _begin() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _way(block: int) -> Vector3:
	var angle := (block % AROUND) * TAU / AROUND
	return Vector3(cos(angle), 0.0, sin(angle))


func _block(here: Transform3D, size: Vector3, light: float) -> void:
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var across := Vector3.ZERO
			across[(axis + 1) % 3] = half[(axis + 1) % 3]
			var along := Vector3.ZERO
			along[(axis + 2) % 3] = half[(axis + 2) % 3]
			var middle := out * half[axis]
			var normal := (here.basis * out).normalized()
			var shade := light * (0.86 + normal.y * 0.18)
			_quad(here * (middle - across - along), here * (middle + across - along), here * (middle + across + along), here * (middle - across + along), normal, Color(shade, shade, shade), 1.0, 1.0)


## Corners go around, starting low; wound so the front faces along `normal`.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color, low: float, high: float) -> void:
	var points: Array[Vector3] = [a, b, c, a, c, d]
	var lights: Array[float] = [low, low, high, low, high, high]
	if (b - a).cross(c - a).dot(normal) > 0.0:
		points = [a, c, b, a, d, c]
		lights = [low, high, low, low, high, high]
	for index in 6:
		_tool.set_normal(normal)
		_tool.set_color(Color(color.r * lights[index], color.g * lights[index], color.b * lights[index]))
		_tool.set_uv(Vector2.ZERO)
		_tool.add_vertex(points[index])
