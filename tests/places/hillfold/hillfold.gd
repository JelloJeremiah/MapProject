class_name HillfoldMap
extends GameMap


func _make_land() -> MapLand:
	return HillfoldLand.new(map_seed)
