class_name FarLand
extends RefCounted
## A landscape grown by tools/far_land: heights, slopes, rivers and forest for ten kilometres around a map.
## It only answers questions. FarLandView draws it.

const FOLDER: String = "res://art/far_land/"
## Between these distances from the middle, a map's own land hands over to this one.
const BLEND_FROM: float = 170.0
const BLEND_TO: float = 520.0
## From here on FarLandView draws the land, and the map's ground ends.
const DRAWN_FROM: float = 540.0

static var _opened: Dictionary[String, FarLand] = {}

var reach: float = 5000.0
var size: int = 1024
var treeline: float = 400.0
var snowline: float = 600.0
## In dry lands, rivers are beds of sand.
var dry: bool = false
## How far it is turned around the map, as cosine and sine.
var turn := Vector2(1.0, 0.0)
var heights_picture: ImageTexture
## Red and green: which way the ground leans. Blue: how sheltered a place lies. Alpha: rivers.
var ground_picture: ImageTexture
## Red: forest. Green: damp soil. Blue: deep forest, away from its edge. Alpha: whether it can be seen from the map.
var growth_picture: ImageTexture

var _heights: PackedFloat32Array
var _growth: PackedByteArray
var _ground: PackedByteArray


static func open(name: String, degrees: float = 0.0) -> FarLand:
	if not _opened.has(name):
		var land := FarLand.new()
		if not land._read(name):
			push_error("There is no landscape called %s in art/far_land." % name)
			return null
		_opened = {name: land} # Only the last one is kept.
	var result := _opened[name]
	result.turn = Vector2.from_angle(deg_to_rad(degrees))
	return result


func _read(name: String) -> bool:
	var packed := FileAccess.get_file_as_bytes(FOLDER + name + ".far")
	if packed.is_empty():
		return false
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + name + ".json"))
	size = int(about.size)
	reach = about.reach
	treeline = about.treeline
	snowline = about.snowline
	dry = about.get("dry", false)
	var points := size * size
	var data := packed.decompress(points * 10, FileAccess.COMPRESSION_DEFLATE)
	var picture := Image.create_from_data(size, size, false, Image.FORMAT_RH, data.slice(0, points * 2))
	heights_picture = ImageTexture.create_from_image(picture)
	var exact := picture.duplicate() as Image
	exact.convert(Image.FORMAT_RF)
	_heights = exact.get_data().to_float32_array()
	_ground = data.slice(points * 2, points * 6)
	_growth = data.slice(points * 6, points * 10)
	ground_picture = _texture(_ground)
	growth_picture = _texture(_growth)
	return true


func _texture(data: PackedByteArray) -> ImageTexture:
	var picture := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


## Height above the lakes.
func height(x: float, z: float) -> float:
	var at := _place(x, z)
	var column := int(at.x)
	var row := int(at.y)
	var u := at.x - column
	var v := at.y - row
	var first := row * size + column
	return lerpf(lerpf(_heights[first], _heights[first + 1], u), lerpf(_heights[first + size], _heights[first + size + 1], u), v)


## How much forest there is, from 0 to 1.
func forest(x: float, z: float) -> float:
	return _growth[_nearest(x, z)] / 255.0


## How deep inside a forest a place lies: low at its edge.
func depth(x: float, z: float) -> float:
	return _growth[_nearest(x, z) + 2] / 255.0


func is_seen(x: float, z: float) -> bool:
	return _growth[_nearest(x, z) + 3] > 127


func _place(x: float, z: float) -> Vector2:
	var turned := Vector2(x * turn.x + z * turn.y, z * turn.x - x * turn.y)
	return ((turned / reach * 0.5 + Vector2(0.5, 0.5)) * (size - 1)).clamp(Vector2.ZERO, Vector2.ONE * (size - 1.01))


func _nearest(x: float, z: float) -> int:
	var at := _place(x, z)
	return (int(at.y + 0.5) * size + int(at.x + 0.5)) * 4
