class_name EdgeStrips
extends RefCounted
## Worn edges for houses the building kit puts together from boxes: the same thin strips that art/models/town/edges.py finds on whole
## models. `MapBuilding` tells it every box it lays outdoors, and it finds by itself which edges of stone and brick lie open.
## Wood loses splinters by itself (timber.gdshaderinc), and plaster flakes by itself (`WallFit`).

const WIDE: float = 0.22 ## Metres a strip reaches from its edge.
const FINER: float = 1.15 ## How much smaller the damage is than on the big models: these houses are built of smaller stones.
const PALER: float = 1.25 ## Freshly broken stone against the wall around it.
const COVER: int = -1 ## A surface for things that only cover edges.
const LIFT: float = 0.005
const LEAST: float = 0.05 ## Narrower faces get none.
const STEP: float = 0.5 ## Every so many metres it asks again whether an edge lies open.
const SHORT: float = 0.25
## What each surface is called in shaders/grunge_surface.gdshaderinc, and how bright it is there before its tint.
const KINDS: Dictionary[int, Array] = {
	PaintKit.Surface.STONE: [8, Vector3(0.359, 0.296, 0.22)], PaintKit.Surface.FIELDSTONE: [8, Vector3(0.359, 0.296, 0.22)],
	PaintKit.Surface.BLOCKS: [13, Vector3(0.36, 0.30, 0.225)], PaintKit.Surface.BRICK: [6, Vector3(0.34, 0.165, 0.105)]}


class Box:
	var place: Transform3D
	var back: Transform3D
	var half: Vector3
	var around: AABB
	var color: Color
	var surface: int

	func holds(point: Vector3) -> bool:
		if not around.has_point(point):
			return false
		var at := (back * point).abs()
		return at.x < half.x and at.y < half.y and at.z < half.z


var _boxes: Array[Box] = []


func add(place: Transform3D, plan: Vector3, color: Color, surface: int) -> void:
	var box := Box.new()
	box.place = place
	box.back = place.affine_inverse()
	box.half = plan * 0.5
	box.around = place * AABB(plan * -0.5, plan)
	box.color = color
	box.surface = surface
	_boxes.append(box)


## All strips of the house, or null if nothing on it breaks.
func make() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var found := false
	for box in _boxes:
		if not KINDS.has(box.surface):
			continue
		var near: Array[Box] = []
		for other in _boxes:
			if other != box and other.around.grow(0.05).intersects(box.around):
				near.append(other)
		for axis in 3:
			for one: float in [-1.0, 1.0]:
				for two: float in [-1.0, 1.0]:
					found = _wear_edge(tool, box, near, axis, one, two) or found
	if not found:
		return null
	tool.index()
	return tool.commit()


func _wear_edge(tool: SurfaceTool, box: Box, near: Array[Box], axis: int, one: float, two: float) -> bool:
	var way := box.place.basis[axis]
	var a := box.place.basis[(axis + 1) % 3] * one
	var b := box.place.basis[(axis + 2) % 3] * two
	var long := box.half[axis] * 2.0
	if long < SHORT:
		return false
	var middle := box.place.origin + a * box.half[(axis + 1) % 3] + b * box.half[(axis + 2) % 3]
	var steps := ceili(long / STEP)
	var from := -1
	var found := false
	for step in steps + 1:
		var open := step < steps and _is_open(near, middle + way * ((step + 0.5) / steps - 0.5) * long, a, b)
		if open and from < 0:
			from = step
		elif not open and from >= 0:
			if (step - from) * long / steps >= SHORT:
				var start := middle + way * (float(from) / steps - 0.5) * long
				var end := middle + way * (float(step) / steps - 0.5) * long
				_lay(tool, box, start, end, a, b, box.half[(axis + 2) % 3] * 2.0)
				_lay(tool, box, start, end, b, a, box.half[(axis + 1) % 3] * 2.0)
				found = true
			from = -1
	return found


## Whether nothing carries on where this edge ends, and nothing covers it.
func _is_open(near: Array[Box], spot: Vector3, a: Vector3, b: Vector3) -> bool:
	for point: Vector3 in [spot + (a + b) * 0.012, spot + b * 0.03 - a * 0.06, spot + a * 0.03 - b * 0.06]:
		for other in near:
			if other.holds(point):
				return false
	return true


## One side of an edge: on the face that looks toward `out`, reaching away from `beside`.
func _lay(tool: SurfaceTool, box: Box, start: Vector3, end: Vector3, out: Vector3, beside: Vector3, deep: float) -> void:
	if deep < LEAST:
		return
	var wide := minf(deep, WIDE)
	var way := (end - start).normalized()
	if way.x + way.y * 1.01 + way.z * 1.02 < 0.0: # Both sides, and pieces that follow each other, count the same way.
		way = -way
	var line := start - way * start.dot(way)
	var own := clampf(absi(hash((line * 20.0).round())) % 1000 / 1000.0, 0.01, 0.99)
	var up := Vector3.UP if absf(out.y) < 0.7 else Vector3.BACK
	var right := up.cross(out).normalized()
	var kind: Array = KINDS[box.surface]
	var color := box.color.srgb_to_linear() * PALER
	var base: Vector3 = kind[1]
	tool.set_color(Color(minf(color.r / base.x * 0.5, 1.0), minf(color.g / base.y * 0.5, 1.0), minf(color.b / base.z * 0.5, 1.0), 1.0))
	tool.set_normal(out)
	tool.set_tangent(Plane(right, 1.0))
	tool.set_uv2(Vector2(kind[0], 0.0))
	var corners: Array[Vector3] = [start, end, end - beside * wide, start - beside * wide]
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(out) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for index in order:
		var point := corners[index]
		tool.set_uv(Vector2(point.dot(right), -point.dot(up)) * 0.5)
		tool.set_custom(0, Color(point.dot(way) * FINER, 0.0 if index < 2 else wide * FINER, wide * FINER, own))
		tool.add_vertex(point + out * LIFT)
