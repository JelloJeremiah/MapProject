class_name PropKit
## Ready-made things to put on any map: boats, barrels, nets, stoves. Each set is a file in props/, made by the Blender
## scripts in art/models/, and holds many models by name. A model's materials say what it is made of (WOOD, CANVAS, IRON
## and so on, with _X, _Y or _Z for the way its grain runs), its corners hold its colors, and boxes named after it with
## `_solid` at the end are what people bump into.

const FOLDER: String = "res://props/"

static var _sets: Dictionary[String, Dictionary] = {} # Mesh and solid boxes of every model.
static var _looks: Dictionary[String, Material] = {}


## The names of all models in a set.
static func names(from: String) -> Array:
	return _open(from).keys()


## A model with its looks on. `tints` recolors parts by the name of their material, such as {"PAINT": Color.RED}.
static func mesh(from: String, model: String, tints: Dictionary[String, Color] = {}) -> ArrayMesh:
	var plain: ArrayMesh = _open(from)[model].mesh
	if tints.is_empty():
		return plain
	var dyed := plain.duplicate() as ArrayMesh
	for part in dyed.get_surface_count():
		var title := (_open(from)[model].parts as PackedStringArray)[part]
		if tints.has(title.get_slice("_", 0)):
			dyed.surface_set_material(part, _look(title, tints[title.get_slice("_", 0)]))
	return dyed


## Puts one model down as a child of `parent`. With a body, it can be bumped into.
static func stand(parent: Node3D, from: String, model: String, place: Transform3D, tints: Dictionary[String, Color] = {}, body: StaticBody3D = null) -> MeshInstance3D:
	var drawn := MeshInstance3D.new()
	drawn.mesh = mesh(from, model, tints)
	drawn.transform = place
	parent.add_child(drawn)
	if body != null:
		add_solids(body, from, model, place)
	return drawn


static func add_solids(body: StaticBody3D, from: String, model: String, place: Transform3D) -> void:
	for box: Array in _open(from)[model].solids:
		var shape := BoxShape3D.new()
		shape.size = box[1] * place.basis.get_scale().x
		var there: Transform3D = place * (box[0] as Transform3D)
		PaintKit.add_shape(body, shape, there.orthonormalized())


static func _open(from: String) -> Dictionary:
	if _sets.has(from):
		return _sets[from]
	var found: Dictionary = {}
	var scene := (load("%s%s/%s.glb" % [FOLDER, from, from]) as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var title := String(part.name)
		if title.contains("_solid"):
			var box := part.mesh.get_aabb()
			var model: Dictionary = found.get_or_add(title.get_slice("_solid", 0), {"solids": []})
			var place := part.transform * Transform3D(Basis(), box.get_center())
			(model.solids as Array).append([place.orthonormalized(), box.size * part.transform.basis.get_scale()])
			continue
		var made := part.mesh.duplicate() as ArrayMesh
		var parts := PackedStringArray()
		for surface in made.get_surface_count():
			var material := made.surface_get_material(surface).resource_name
			parts.append(material)
			made.surface_set_material(surface, _look(material, Color.WHITE))
		found.get_or_add(title, {"solids": []}).merge({"mesh": made, "parts": parts})
	scene.free()
	_sets[from] = found
	return found


static func _look(title: String, tint: Color) -> Material:
	var key := title + tint.to_html()
	if _looks.has(key):
		return _looks[key]
	var kind := title.get_slice("_", 0)
	var way := title.get_slice("_", 1) if title.contains("_") else ""
	var grain := ["X", "Y", "Z"].find(way) as PaintKit.Grain # -1 is the world's own.
	var look: ShaderMaterial
	match kind:
		"WOOD": look = PaintKit.paint(tint, PaintKit.Surface.WOOD, grain)
		"PLANKS", "PAINT": look = PaintKit.paint(tint, PaintKit.Surface.PLANKS, grain)
		"BARK": look = PaintKit.paint(tint, PaintKit.Surface.BARK, grain)
		"STONE": look = PaintKit.paint(tint, PaintKit.Surface.STONE)
		"IRON": look = PaintKit.metal(tint, 0.35, PaintKit.Grain.Y)
		"BRASS": look = PaintKit.metal(tint, 0.05, PaintKit.Grain.Y)
		"CANVAS": look = PaintKit.fabric(tint, PaintKit.Fabric.CANVAS, PaintKit.Grain.X)
		"WOOL": look = PaintKit.fabric(tint, PaintKit.Fabric.WOOL, PaintKit.Grain.X)
		"ROPE": look = PaintKit.fabric(tint, PaintKit.Fabric.TWILL, PaintKit.Grain.Y, 1.0)
		"GLOW":
			look = PaintKit.glowing(Color("ffb861") if tint == Color.WHITE else tint, 2.4)
			look.set_shader_parameter(&"glow_up_close", 0.5)
		_: look = PaintKit.paint(tint)
	_looks[key] = look
	return look
