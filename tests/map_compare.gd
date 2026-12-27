extends SceneTree
## Records every shape, plant and material on a map, or checks a map against such a record.
## Use it to prove that work on the shared map kit leaves existing maps as they were.
## Needs a window: plants cannot be read back without a graphics card.
## Usage: <godot> --path . -s res://tests/map_compare.gd -- save valley
##        <godot> --path . -s res://tests/map_compare.gd -- check valley

const FOLDER: String = "res://test_output/"
const CLOSE_ENOUGH: float = 0.002


func _initialize() -> void:
	_run()


func _run() -> void:
	var given := OS.get_cmdline_user_args()
	var title: String = given[1]
	await process_frame
	var began := Time.get_ticks_msec()
	var map: Node3D = (load("res://maps/%s/%s.tscn" % [title, title]) as PackedScene).instantiate()
	root.add_child(map)
	print("Loading took %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	await process_frame
	var things := _describe(map)
	var path := FOLDER + "map_%s.var" % title
	var failed := 0
	if given[0] == "save":
		DirAccess.make_dir_recursive_absolute(FOLDER)
		FileAccess.open(path, FileAccess.WRITE).store_var(things)
		print("Saved %d things" % things.size())
	else:
		failed = _compare(FileAccess.open(path, FileAccess.READ).get_var(), things)
	map.queue_free()
	await process_frame
	quit(mini(failed, 1))


## Each thing becomes a label that must match exactly and numbers that must nearly match.
func _describe(map: Node3D) -> Array:
	var things: Array = []
	for node: Node in map.find_children("*", "Node3D", true, false):
		var numbers := PackedFloat64Array()
		var label := ""
		if node is MeshInstance3D:
			var drawn := node as MeshInstance3D
			label = "mesh %d %d" % [drawn.layers, drawn.cast_shadow]
			label += _add_mesh(drawn.mesh, numbers) + _add_look(drawn.material_override, numbers)
		elif node is MultiMeshInstance3D:
			var patch := node as MultiMeshInstance3D
			var buffer := patch.multimesh.buffer
			label = "patch %d %d %d" % [patch.layers, patch.cast_shadow, patch.multimesh.instance_count]
			label += _add_mesh(patch.multimesh.mesh, numbers) + _add_look(patch.material_override, numbers)
			_add_mix(Array(buffer), numbers)
		elif node is CollisionShape3D:
			var shape := (node as CollisionShape3D).shape
			label = "%s %d" % [shape.get_class(), (node.get_parent() as CollisionObject3D).collision_layer]
			if shape is HeightMapShape3D:
				_add_mix(Array((shape as HeightMapShape3D).map_data), numbers)
			else:
				_add_mesh(shape.get_debug_mesh(), numbers)
		elif node is Light3D:
			label = "light"
			numbers.append((node as Light3D).light_energy)
		else:
			continue
		var place := (node as Node3D).global_transform
		for part: Vector3 in [place.origin, place.basis.x, place.basis.y, place.basis.z]:
			numbers.append_array([part.x, part.y, part.z])
		things.append([label, numbers, str(map.get_path_to(node))])
	return things


func _add_mesh(mesh: Mesh, numbers: PackedFloat64Array) -> String:
	var label := ""
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
			if arrays[kind] == null:
				continue
			label += " %d:%d" % [kind, arrays[kind].size()]
			var flat: Array = []
			for value: Variant in arrays[kind]:
				if value is Vector3:
					flat.append_array([value.x, value.y, value.z])
				elif value is Vector2:
					flat.append_array([value.x, value.y])
				elif value is Color:
					flat.append_array([value.r, value.g, value.b, value.a])
				else:
					flat.append(value)
			_add_mix(flat, numbers)
		label += _add_look(mesh.surface_get_material(surface), numbers)
	return label


func _add_look(look: Material, numbers: PackedFloat64Array) -> String:
	if not look is ShaderMaterial:
		return ""
	var shader := (look as ShaderMaterial).shader
	for setting: Dictionary in shader.get_shader_uniform_list():
		var value: Variant = (look as ShaderMaterial).get_shader_parameter(setting.name)
		if value is float or value is int or value is bool:
			numbers.append(float(value))
		elif value is Color:
			numbers.append_array([value.r, value.g, value.b])
		elif value is Vector4:
			numbers.append_array([value.x, value.y, value.z, value.w])
	return " " + shader.resource_path.get_file()


## Boils a long list down to three numbers that move when any entry, or the order, changes.
func _add_mix(values: Array, numbers: PackedFloat64Array) -> void:
	var mixes := Vector3.ZERO
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for index in values.size():
		var value := float(values[index])
		a += value
		b += value * sin(index * 1.7)
		c += value * cos(index * 0.61)
	var share := 1.0 / sqrt(maxf(values.size(), 1.0))
	mixes = Vector3(a, b, c) * share
	numbers.append_array([mixes.x, mixes.y, mixes.z])


func _compare(before: Array, after: Array) -> int:
	var waiting: Dictionary[String, Array] = {}
	for thing: Array in after:
		waiting.get_or_add(thing[0], []).append(thing)
	var missing := 0
	for thing: Array in before:
		var found := -1
		var others: Array = waiting.get(thing[0], [])
		for index in others.size():
			if _same(thing[1], others[index][1]):
				found = index
				break
		if found >= 0:
			others.remove_at(found)
			continue
		missing += 1
		if missing <= 12:
			print("  gone or changed: ", thing[2], "  ", thing[0])
	var extra := 0
	for label: String in waiting:
		for thing: Array in waiting[label]:
			extra += 1
			if extra <= 12:
				print("  new or changed: ", thing[2], "  ", label)
	print("RESULT: %d before, %d now, %d gone or changed, %d new or changed" % [before.size(), after.size(), missing, extra])
	return missing + extra


func _same(one: PackedFloat64Array, other: PackedFloat64Array) -> bool:
	if one.size() != other.size():
		return false
	for index in one.size():
		if absf(one[index] - other[index]) > CLOSE_ENOUGH * maxf(1.0, absf(one[index]) * 0.001):
			return false
	return true
