class_name PartBatch
extends RefCounted
## Collects many modeled pieces from props/parts and draws them as one mesh for each material. Pieces are put, stretched,
## laid as a covering over a surface (and cut where it ends), or joined into pipes. Made for houses, and useful for anything.

const SET: String = "parts"
## How each covering is laid: its models, how far the next piece lies across and down, how much higher its lower end is,
## and how far it lies above the surface.
const LAID: Dictionary[int, Array] = {
	BuildStyle.Covering.CORRUGATED: ["corrugated_%d", 3, 0.845, 1.7, 0.016, 0.026],
	BuildStyle.Covering.SEAMED: ["seamed_%d", 2, 0.52, 2.35, 0.006, 0.004],
	BuildStyle.Covering.TILES: ["tiles_%d", 3, 1.0, 0.34, 0.0, 0.02],
	BuildStyle.Covering.SLATES: ["slates_%d", 3, 1.0, 0.2, 0.012, 0.02],
	BuildStyle.Covering.SHAKES: ["shakes_%d", 3, 1.0, 0.3, 0.012, 0.03],
	BuildStyle.Covering.THATCH: ["thatch_%d", 3, 1.0, 0.56, 0.0, 0.0],
	BuildStyle.Covering.PLATES: ["plates_%d", 2, 0.93, 0.93, 0.008, 0.008],
	BuildStyle.Covering.PANELS: ["panels_%d", 2, 1.2, 1.0, 0.0, 0.0],
}
const RIDGES: Dictionary[int, String] = {
	BuildStyle.Covering.CORRUGATED: "ridge_metal", BuildStyle.Covering.SEAMED: "ridge_metal", BuildStyle.Covering.TILES: "ridge_tile",
	BuildStyle.Covering.SLATES: "ridge_tile", BuildStyle.Covering.SHAKES: "ridge_wood", BuildStyle.Covering.THATCH: "ridge_thatch",
	BuildStyle.Covering.PLATES: "ridge_metal", BuildStyle.Covering.PANELS: "ridge_smooth"}

static var _dyed: Dictionary[String, Array] = {} # Models in one color: material, mesh and arrays of each part.

var rust: float = 0.3
var glow := Color("ffb861")
var luck: int = 0 ## Decides which version of a piece lies where.

var _tools: Dictionary[String, SurfaceTool] = {}
var _cuttings: Dictionary[String, Array] = {} # Points, normals and colors of pieces that were cut.


## One piece, in the parent's own directions.
func put(model: String, place: Transform3D, tint := Color.WHITE, cuts: Array[Plane] = [], within := Transform3D.IDENTITY) -> void:
	for part: Array in _open(model, tint):
		var title := _title(part[0], within.basis * place.basis)
		if not cuts.is_empty():
			var crossing: Array[Plane] = []
			var box: AABB = place * (part[1] as ArrayMesh).get_aabb()
			var is_gone := false
			for cut in cuts:
				if cut.distance_to(box.get_support(-cut.normal)) > -0.001:
					is_gone = true
				elif cut.distance_to(box.get_support(cut.normal)) > 0.004:
					crossing.append(cut)
			if is_gone:
				continue
			if not crossing.is_empty():
				_cut(title, part[2], place, crossing, within)
				continue
		if not _tools.has(title):
			_tools[title] = SurfaceTool.new()
		_tools[title].append_from(part[1], 0, within * place)


## A piece 1 m long, repeated and stretched a little to reach from `from` to `to`. `up` says where its y points.
func run(model: String, from: Vector3, to: Vector3, up: Vector3, tint := Color.WHITE, size := Vector2.ONE, longest: float = 1.0) -> void:
	var way := to - from
	if way.length() < 0.02:
		return
	var along := way.normalized()
	var out := along.cross(up).normalized()
	var turn := Basis(along, out.cross(along), out)
	var count := maxi(roundi(way.length() / longest), 1)
	for index in count:
		put(model, Transform3D(turn * Basis.from_scale(Vector3(way.length() / count, size.x, size.y)), from + way * (index + 0.5) / count), tint)


## A pipe through some points, with a joint at every corner. Its radius is 5 cm times `wide`.
func pipe(points: PackedVector3Array, tint: Color, wide: float = 1.0) -> void:
	for index in points.size() - 1:
		var way := points[index + 1] - points[index]
		if way.length() > 0.01:
			var turn := Basis(Quaternion(Vector3.UP, way.normalized())) if way.normalized().y > -0.999 else Basis(Vector3.RIGHT, PI)
			put("pipe", Transform3D(turn * Basis.from_scale(Vector3(wide, way.length(), wide)), points[index]), tint)
		if index > 0:
			put("pipe_joint", Transform3D(Basis.from_scale(Vector3.ONE * wide), points[index]), tint)


## Lays a covering over the part of a surface that `area` names. In `sheet`, x runs across, y out of the surface and z down.
## Pieces keep to one grid for the whole surface, so areas beside each other fit. `cuts` are planes in the sheet's own
## directions, their normals pointing to what must go. `colors` holds the usual one first and then those of patches.
func cover(sheet: Transform3D, area: Rect2, covering: int, colors: PackedColorArray, patches: float = 0.0, cuts: Array[Plane] = []) -> void:
	var laid: Array = LAID[covering]
	var across: float = laid[2]
	var down: float = laid[3]
	var planes: Array[Plane] = cuts.duplicate()
	planes.append(Plane(Vector3.LEFT, -area.position.x))
	planes.append(Plane(Vector3.RIGHT, area.end.x))
	planes.append(Plane(Vector3.FORWARD, -area.position.y))
	var is_wall := absf(sheet.basis.z.normalized().y) > 0.98
	if is_wall: # Roofs keep the uneven edge of their last row.
		planes.append(Plane(Vector3.BACK, area.end.y))
	var tilt := Basis(Vector3.RIGHT, -atan2(laid[4], down))
	for row in range(floori(area.position.y / down) - 1, ceili(area.end.y / down)):
		var shift := 0.5 if row % 2 != 0 and covering not in [BuildStyle.Covering.PANELS, BuildStyle.Covering.SEAMED] else 0.0
		for column in range(floori(area.position.x / across - shift - 0.5), ceili(area.end.x / across - shift + 0.5) + 1):
			var dice := absi(hash(Vector3i(column, row, luck)))
			var tint := colors[0]
			if colors.size() > 1 and dice % 1000 < patches * 1000.0:
				tint = colors[1 + (dice / 1000) % (colors.size() - 1)]
			tint = tint.darkened((dice / 7 % 4) * 0.045)
			var model := String(laid[0]) % (1 + dice / 31 % int(laid[1]))
			put(model, Transform3D(tilt, Vector3((column + shift) * across, laid[5], row * down)), tint, planes, sheet)


## Draws everything as children of `parent`. Beyond `seen_to` metres it is left out; 0 always shows it.
## Coverings need no shadows of their own: the plain wall or roof behind them casts the same ones.
func finish(parent: Node3D, seen_to: float = 0.0, shades: bool = true) -> void:
	for title in _cuttings:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _cuttings[title][0]
		arrays[Mesh.ARRAY_NORMAL] = _cuttings[title][1]
		arrays[Mesh.ARRAY_COLOR] = _cuttings[title][2]
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range((_cuttings[title][0] as PackedVector3Array).size()))
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if not _tools.has(title):
			_tools[title] = SurfaceTool.new()
		_tools[title].append_from(mesh, 0, Transform3D.IDENTITY)
	for title in _tools:
		var glows := title.begins_with("GLOW")
		var drawn := PaintKit.add_mesh(parent, _tools[title].commit(), PropKit.look(title, glow if glows else Color.WHITE, rust))
		if seen_to > 0.0:
			drawn.visibility_range_end = seen_to
		if glows or not shades:
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tools.clear()
	_cuttings.clear()


## The material's name with its grain turned the way the piece was turned.
func _title(own: String, turn: Basis) -> String:
	if not own.contains("_"):
		return own
	var axis := (turn[["X", "Y", "Z"].find(own.get_slice("_", 1))] as Vector3).abs().max_axis_index()
	return own.get_slice("_", 0) + "_" + ["X", "Y", "Z"][axis]


static func _open(model: String, tint: Color) -> Array:
	var key := model + tint.to_html()
	if _dyed.has(key):
		return _dyed[key]
	var found := []
	var dye := tint.srgb_to_linear()
	for part: Array in PropKit.surfaces(SET, model):
		var own: Array = part[1]
		var colors: PackedColorArray = own[Mesh.ARRAY_COLOR]
		for index in colors.size():
			colors[index] *= dye
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
			arrays[kind] = own[kind]
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		found.append([part[0], mesh, arrays])
	_dyed[key] = found
	return found


## Adds what is left of a piece once everything beyond some planes is gone.
func _cut(title: String, arrays: Array, place: Transform3D, cuts: Array[Plane], within: Transform3D) -> void:
	var points: PackedVector3Array = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var turn := within.basis * place.basis
	if not _cuttings.has(title):
		_cuttings[title] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var kept: Array = _cuttings[title]
	for corner in range(0, order.size(), 3):
		var shape: Array[Vector3] = [points[order[corner]], points[order[corner + 1]], points[order[corner + 2]]]
		var lean: Array[Vector3] = [normals[order[corner]], normals[order[corner + 1]], normals[order[corner + 2]]]
		for cut in cuts:
			var next: Array[Vector3] = []
			var next_lean: Array[Vector3] = []
			for index in shape.size():
				var after := (index + 1) % shape.size()
				var a := cut.distance_to(shape[index])
				var b := cut.distance_to(shape[after])
				if a <= 0.0:
					next.append(shape[index])
					next_lean.append(lean[index])
				if (a <= 0.0) != (b <= 0.0):
					next.append(shape[index].lerp(shape[after], a / (a - b)))
					next_lean.append(lean[index].lerp(lean[after], a / (a - b)))
			shape = next
			lean = next_lean
			if shape.size() < 3:
				break
		for index in range(1, shape.size() - 1):
			for one: int in [0, index, index + 1]:
				kept[0].append(within * shape[one])
				kept[1].append((turn * lean[one]).normalized())
				kept[2].append(colors[order[corner]])
