class_name HillfoldLand
extends MapLand
## A hillside above a stream, with a drop all around. The village on it is grown by `Settlement`, not placed:
## change `map_seed` in the scene and another Hillfold grows from the same story.

const RADIUS: float = 54.0
const LOWLAND: float = -34.0
const SQUARE := Vector2(-7.0, 8.0)
const HALL := Vector2(35.0, -12.0)


class Stream extends RiverCourse:
	func center(z: float) -> float:
		return -25.0 + sin(z * 0.06) * 4.0


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 144
	size_z = 144
	lake_level = -41.0
	set_play_area(Rect2(-52.0, -52.0, 104.0, 104.0))
	river = Stream.new()
	river.is_spring = true
	river.has_end_fall = true
	river.pool = Vector2(river.center(43.0), 43.0)
	river.pool_radius = 3.0
	river.starts = 49.0
	river.banks_end = -38.0
	river.ends = 0.0
	while from_drop(river.center(river.ends), river.ends) > 0.4:
		river.ends -= 0.1
	_grow_village(map_seed)


## The story in households. The oldest and strongest are named first and choose first.
func _grow_village(map_seed: int) -> void:
	var town := Settlement.new(self, SQUARE, map_seed)
	town.sight = SQUARE
	town.keep_open(SQUARE, 6.5)
	town.keep_view(SQUARE, HALL, 3.4) # From the square, everybody looks up at the burned hall.
	town.add_lane("Toll road", Vector2(-46.0, 2.0), SQUARE, 3.0)
	town.add_lane("Hall way", SQUARE, HALL + Vector2(-8.0, 4.0), 2.6)
	town.keep_open(town.lanes[-1].points[int(town.lanes[-1].points.size() * 0.8)], 4.4) # The lord's gate.
	town.add_lane("Stream path", SQUARE, Vector2(-15.0, -34.0), 2.0)
	town.add_lane("Field way", SQUARE, Vector2(12.0, 42.0), 2.2)
	town.add_lane("Back lane", Vector2(12.0, 42.0), HALL + Vector2(-6.0, 6.0), 1.8)
	town.set_down("Hall", "Burned two winters ago with the lord inside. Nobody has touched it since", HALL, -70.0, Vector2(13.0, 9.0))
	town.want("Toll house", "Every cart over the bridge pays here", Vector2(6.4, 6.0), {"purpose": "store", "water": 1.4, "on": "Toll road", "lane": 1.0})
	town.want("Reeve", "Kept the toll for the lord, and now keeps it for himself: the largest house, right on the square", Vector2(12.0, 8.6), {"purpose": "hall", "heart": 1.6, "view": 1.0, "crowd": -0.2})
	town.want("Clerk", "Counts the reeve's money, and lives against his wall", Vector2(5.4, 7.6), {"beside": "Reeve"})
	town.want("The Low Lantern", "The inn, where people say what they dare not say on the square", Vector2(10.0, 7.6), {"purpose": "inn", "heart": 1.3, "view": 0.8})
	town.want("Smith", "Shoes the carters' horses, away from thatch and washing", Vector2(7.0, 6.4), {"purpose": "works", "on": "Toll road", "heart": 0.5, "crowd": -0.4})
	town.want("Dyer", "Needs running water, and nobody wants the smell", Vector2(7.0, 6.0), {"purpose": "shop", "water": 1.4, "heart": -0.3, "on": "Stream path"})
	town.want("Widow", "Her husband died putting out the fire. She can see the hall from her door", Vector2(5.4, 5.4), {"high": 1.2, "heart": -0.3, "on": "Hall way"})
	town.want("Weaver", "Hangs her cloth where the wind comes up the hill", Vector2(6.6, 6.0), {"heart": 0.7, "crowd": 0.8})
	town.want("Weaver's son", "Built onto his mother's house when he married", Vector2(4.8, 5.4), {"beside": "Weaver"})
	town.want("Baker", "Bakes for everyone, so everyone passes", Vector2(6.0, 6.8), {"purpose": "shop", "heart": 0.9, "crowd": 1.0})
	town.want("Carter", "Broke an axle and cannot pay the reeve", Vector2(6.4, 5.6), {"on": "Field way", "crowd": 0.5})
	town.want("Field hands", "Two families in one room, squeezed in last", Vector2(5.0, 5.0), {"crowd": 1.4, "heart": 0.3})
	town.want("Shepherd", "Lives by the gate to the high fields and talks to few", Vector2(5.6, 5.0), {"high": 0.8, "crowd": -0.8, "heart": -0.6})
	town.grow()
	settlement = town


## Distance from the middle to the edge, in a direction.
func lip(way: Vector2) -> float:
	return RADIUS + _noise.get_noise_2d(way.x * RADIUS, way.y * RADIUS + 400.0) * 7.0


func from_drop(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	return lip(spot.normalized()) - spot.length()


func edge_distance(x: float, z: float) -> float:
	return Vector2(x, z).length() / (RADIUS + 5.0)


## Trees stay out of the views, and away from the middle of the village.
func blocks_view(x: float, z: float) -> bool:
	return settlement.in_view(Vector2(x, z)) or Vector2(x, z).distance_to(SQUARE) < 16.0


func height_at(x: float, z: float) -> float:
	var level := smoothstep(-16.0, 44.0, x) * 14.0 + _noise.get_noise_2d(x, z) * 2.6
	if Vector2(x, z).length() < 90.0:
		level = river.carve(level, z, river.distance(x, z))
	if settlement != null:
		level = settlement.shape(level, x, z)
	var drop := 1.0 - smoothstep(-9.0, 0.5, from_drop(x, z))
	if drop > 0.0:
		var lowland := LOWLAND + _broad.get_noise_2d(x, z) * 40.0 + _noise.get_noise_2d(x * 0.25, z * 0.25) * 6.0
		level = lerpf(level, lowland, drop)
	return settle(level, x, z)
