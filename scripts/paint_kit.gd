class_name PaintKit
## Shared building blocks for maps: painted materials and simple shapes.

const PAINT: Shader = preload("res://shaders/paint.gdshader")
const PAINT_MIRRORED: Shader = preload("res://shaders/paint_mirrored.gdshader")
const FABRIC: Shader = preload("res://shaders/fabric.gdshader")
const INK: Shader = preload("res://shaders/ink.gdshader")
const INK_CUT: Shader = preload("res://shaders/ink_cut.gdshader")
const INK_EYE: Shader = preload("res://shaders/ink_eye.gdshader")
const INK_HAIR: Shader = preload("res://shaders/ink_hair.gdshader")
const INK_FACE: Shader = preload("res://shaders/ink_face.gdshader")
const INK_OUTLINE: Shader = preload("res://shaders/ink_outline.gdshader")
const INK_METAL: Shader = preload("res://shaders/ink_metal.gdshader")
const INK_GLASS: Shader = preload("res://shaders/ink_glass.gdshader")
const LEAVES: Shader = preload("res://shaders/leaves.gdshader")
const UNDERGROWTH: Shader = preload("res://shaders/undergrowth.gdshader")
const GRASS: Shader = preload("res://shaders/grass.gdshader")
const CALM_GRASS: Shader = preload("res://shaders/graphic_grass.gdshader")
const CALM_GROUND: Shader = preload("res://shaders/graphic_ground.gdshader")
const CALM_GROUND_MIRRORED: Shader = preload("res://shaders/graphic_ground_mirrored.gdshader")
const WATER: Shader = preload("res://shaders/water.gdshader")
const RIVER: Shader = preload("res://shaders/river.gdshader")
const LAKE: Shader = preload("res://shaders/lake.gdshader")
const BRUSH: Texture2D = preload("res://art/brush.png")
const NOISE: Texture2D = preload("res://art/soft_noise.tres")
const SURFACES: CompressedTexture2DArray = preload("res://art/materials/surface.png")
const BUMPS: CompressedTexture2DArray = preload("res://art/materials/bumps.png")
const FABRICS: CompressedTexture2DArray = preload("res://art/materials/fabric.png")

## What a thing is made of. Each has its own pattern, bumps and shine (see tools/material_kit).
enum Surface { PLAIN = -1, ROCK, STONE, EARTH, TURF, PEBBLES, BARK, WOOD, PLANKS, METAL, CLOTH, BONE,
	PLASTER, CLAY, BLOCKS, FIELDSTONE, BRICK, FLAGSTONES }

## How cloth is woven (see tools/material_kit/make_fabrics.py). LINEN is uneven, CANVAS thick and even, TWILL has slanted ribs,
## WOOL is brushed and soft, KNIT has columns of small Vs, SATIN shines along its threads.
enum Fabric { LINEN, CANVAS, TWILL, WOOL, KNIT, SATIN }

## Walls and floors that are laid in rows. PLASTER to FLAGSTONES are made by tools/material_kit/make_walls.py. Give them a
## [enum Grain] of Y on anything that does not face north, south, east or west, or two pictures cross on it.

## Which way the grain runs. WORLD lays the pattern over everything alike, with the grain upright.
## X, Y and Z follow the thing itself, for boards, beams, doors and anything that leans or turns.
enum Grain { WORLD = -1, X, Y, Z }


static func material(shader: Shader, settings: Dictionary[StringName, Variant] = {}) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	if shader != GRASS and shader != CALM_GRASS:
		result.set_shader_parameter(&"brush", BRUSH)
	result.set_shader_parameter(&"noise", NOISE)
	if shader == FABRIC or shader == INK:
		result.set_shader_parameter(&"fabrics", FABRICS)
	if shader in [PAINT, PAINT_MIRRORED, CALM_GROUND, CALM_GROUND_MIRRORED, FABRIC]:
		result.set_shader_parameter(&"surfaces", SURFACES)
		result.set_shader_parameter(&"bumps", BUMPS)
	for setting: StringName in settings:
		result.set_shader_parameter(setting, settings[setting])
	return result


## A material without the painter's textures, for effects such as rain.
static func bare_material(shader: Shader, settings: Dictionary[StringName, Variant] = {}) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader
	for setting: StringName in settings:
		result.set_shader_parameter(setting, settings[setting])
	return result


## A solid look in one color. Say what it is made of, or it stays plain.
static func paint(color: Color, surface: Surface = Surface.PLAIN, grain: Grain = Grain.WORLD) -> ShaderMaterial:
	if surface == Surface.CLOTH:
		return fabric(color, Fabric.LINEN, grain)
	var look := material(PAINT, {&"base_color": color, &"surface_kind": surface, &"grain_axis": grain})
	if surface == Surface.WOOD:
		look.set_shader_parameter(&"rim_amount", 0.15) # The bright rim would wash the grain out of flat, sawn sides.
	return look


## Woven cloth. `threads` above 1 makes them thicker.
static func fabric(color: Color, weave: Fabric, grain: Grain = Grain.WORLD, threads: float = 2.0) -> ShaderMaterial:
	return material(FABRIC, {&"base_color": color, &"surface_kind": Surface.CLOTH, &"grain_axis": grain, &"fabric_kind": weave, &"weave_scale": threads,
		&"rim_amount": 0.2}) # Cloth has soft hairs at its edges instead of the bright rim.


## Plaster that has come off in places, baring what is behind it: truly deeper, with a broken edge. `crumble` 0.2 is a few
## holes, 0.6 a ruin. `behind` can be BRICK, FIELDSTONE or BLOCKS.
static func old_plaster(color: Color, crumble: float, behind: Surface = Surface.BRICK, behind_color: Color = Color("7f4a38"), grain: Grain = Grain.Y) -> ShaderMaterial:
	var look := paint(color, Surface.PLASTER, grain)
	look.set_shader_parameter(&"crumble", crumble)
	look.set_shader_parameter(&"under_kind", behind)
	look.set_shader_parameter(&"under_color", behind_color)
	return look


## Metal, from clean (rust 0) to rusted through (rust 1).
static func metal(color: Color, rust: float = 0.3, grain: Grain = Grain.WORLD) -> ShaderMaterial:
	return material(PAINT, {&"base_color": color, &"surface_kind": Surface.METAL, &"grain_axis": grain, &"rust": rust})


static func glowing(color: Color, energy: float) -> ShaderMaterial:
	return material(PAINT, {&"base_color": color, &"rim_amount": 0.0, &"glow_color": color, &"glow_energy": energy})


static func add_mesh(parent: Node3D, mesh: Mesh, look: Material, place: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = look
	instance.transform = place
	parent.add_child(instance)
	return instance


static func add_shape(body: CollisionObject3D, shape: Shape3D, place: Transform3D = Transform3D.IDENTITY) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = place
	body.add_child(collision)


## A solid block with worn, slightly uneven corners.
static func add_block(parent: Node3D, size: Vector3, place: Transform3D, look: Material, random: RandomNumberGenerator, solid: bool = true) -> void:
	var corners := PackedVector3Array()
	for index in 8:
		var corner := Vector3(
			0.5 if index & 1 else -0.5, 0.5 if index & 2 else -0.5, 0.5 if index & 4 else -0.5)
		var wear := Vector3(random.randf(), random.randf(), random.randf()) * 0.12
		corners.append(corner * size * (Vector3.ONE - wear))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made_of: Variant = (look as ShaderMaterial).get_shader_parameter(&"surface_kind") if look is ShaderMaterial else null
	var is_wood: bool = made_of == Surface.WOOD or made_of == Surface.PLANKS
	if is_wood:
		Timber.prepare(tool)
		Timber.add(tool, Transform3D(Basis(), Vector3.ZERO), size, Timber.vary(Color.WHITE, Timber.number_at(place.origin)), -1, corners)
	tool.set_smooth_group(-1)
	for face: Array in [] if is_wood else [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
		for index: int in [0, 2, 1, 0, 3, 2]:
			tool.add_vertex(corners[face[index]])
	if not is_wood:
		tool.generate_normals()
	var body := StaticBody3D.new()
	body.transform = place
	add_mesh(body, tool.commit(), look)
	if solid:
		var shape := ConvexPolygonShape3D.new()
		shape.points = corners
		add_shape(body, shape)
	parent.add_child(body)


## Turns a rounded cloud of points into a faceted rock.
static func faceted(shape: ConvexPolygonShape3D) -> ArrayMesh:
	var faces := PackedVector3Array()
	var points := shape.points
	for a in points.size():
		for b in points.size():
			for c in points.size():
				if a >= b or a >= c or b == c:
					continue
				var plane := Plane(points[a], points[b], points[c])
				var outside := false
				for point in points:
					if plane.distance_to(point) > 0.0001:
						outside = true
						break
				if not outside and plane.normal != Vector3.ZERO:
					faces.append_array([points[a], points[b], points[c]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for point in faces:
		tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


## A round tower or pillar whose top has crumbled unevenly.
static func broken_column(bottom: float, top: float, height: float, crumble: float, sides: int, random: RandomNumberGenerator) -> ArrayMesh:
	var rim := PackedFloat32Array()
	for side in sides:
		var wave := 0.5 + 0.5 * sin(side * TAU / sides + 0.8)
		rim.append(height - crumble * clampf(wave * 0.75 + random.randf() * 0.35, 0.0, 1.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for side in sides:
		var next := (side + 1) % sides
		var a := Vector3(cos(side * TAU / sides), 0.0, sin(side * TAU / sides))
		var b := Vector3(cos(next * TAU / sides), 0.0, sin(next * TAU / sides))
		var a_top := a * lerpf(bottom, top, rim[side] / height) + Vector3.UP * rim[side]
		var b_top := b * lerpf(bottom, top, rim[next] / height) + Vector3.UP * rim[next]
		var middle := Vector3.UP * (height - crumble * 0.75)
		for point: Vector3 in [a * bottom, b_top, b * bottom, a * bottom, a_top, b_top, a_top, middle, b_top]:
			tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()


## Part of a ring lying flat, with a square cross-section.
static func arc(radius: float, width: float, thickness: float, from: float, to: float, steps: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var profile: Array[Vector2] = [
		Vector2(-width, -thickness) * 0.5, Vector2(width, -thickness) * 0.5,
		Vector2(width, thickness) * 0.5, Vector2(-width, thickness) * 0.5]
	for step in steps:
		var directions: Array[Vector3] = []
		for angle: float in [lerpf(from, to, step / float(steps)), lerpf(from, to, (step + 1) / float(steps))]:
			directions.append(Vector3(cos(angle), 0.0, sin(angle)))
		for side in 4:
			var p := profile[side]
			var q := profile[(side + 1) % 4]
			var a := directions[0] * (radius + p.x) + Vector3.UP * p.y
			var b := directions[0] * (radius + q.x) + Vector3.UP * q.y
			var c := directions[1] * (radius + q.x) + Vector3.UP * q.y
			var d := directions[1] * (radius + p.x) + Vector3.UP * p.y
			for point: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()
