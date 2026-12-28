class_name UndercityLand
extends MapLand
## A sunken strip of slum: one crooked street between scrap heaps, with a plaza halfway.
## Long from south to north, and walled in on every side.

const PLAZA := Vector2(0.0, -8.0)
const PLAZA_SIZE: float = 13.0
## Level ground for the buildings people can enter, as x, z, width and depth.
## See undercity_buildings.gd for the first three and undercity_houses.gd for the rest.
const PLOTS: Dictionary[String, Rect2] = {
	"garage": Rect2(-13.4, 14.5, 11.0, 15.0),
	"workshop": Rect2(8.4, 12.0, 9.0, 10.4),
	"inn": Rect2(2.2, -36.5, 13.0, 15.0),
	"noodles": Rect2(6.8, 27.5, 8.0, 10.5),
	"stacks": Rect2(-15.8, -36.0, 9.2, 11.0),
	"pawnshop": Rect2(-12.0, 5.6, 9.0, 7.6),
}
const PLOT_LEVEL: float = 0.1
const GARDEN := Vector2(8.5, -12.0) # The one place where light reaches the ground.


func _init(map_seed: int) -> void:
	super(map_seed)
	size_x = 90
	size_z = 132
	wall_height = 13.0
	set_play_area(Rect2(-22.0, -40.0, 44.0, 80.0))
	grass_area = Rect2(GARDEN - Vector2.ONE * 3.6, Vector2.ONE * 7.2)


## Where the middle of the street runs.
func street(z: float) -> float:
	return sin(z * 0.075) * 3.2 * smoothstep(6.0, 16.0, absf(z - PLAZA.y))


func edge_distance(x: float, z: float) -> float:
	var across := absf(x) / 27.0
	var along := absf(z) / 47.0
	return pow(pow(across, 5.0) + pow(along, 5.0), 0.2) + _noise.get_noise_2d(x + 300.0, z) * 0.04


func wall_at(x: float, z: float) -> float:
	return smoothstep(0.9, 1.1, edge_distance(x, z))


func height_at(x: float, z: float) -> float:
	# Flat where people walk most, lumpy behind the houses.
	var lumpy := smoothstep(4.0, 12.0, absf(x - street(z))) * smoothstep(12.0, 18.0, Vector2(x, z).distance_to(PLAZA))
	var level := _noise.get_noise_2d(x, z) * lerpf(0.25, 1.2, lumpy)
	level += 0.35 * (1.0 - smoothstep(1.5, 4.5, Vector2(x, z).distance_to(GARDEN)))
	for plot: Rect2 in PLOTS.values():
		level = lerpf(PLOT_LEVEL, level, smoothstep(0.3, 2.5, _from_plot(plot, x, z)))
	return level + wall_at(x, z) * wall_height + mountains(x, z) * 0.4


## Whether a building stands within `margin` metres of a spot.
func in_plot(spot: Vector2, margin: float) -> bool:
	for plot: Rect2 in PLOTS.values():
		if _from_plot(plot, spot.x, spot.y) < margin:
			return true
	return false


func _from_plot(plot: Rect2, x: float, z: float) -> float:
	return Vector2(maxf(maxf(plot.position.x - x, x - plot.end.x), 0.0), maxf(maxf(plot.position.y - z, z - plot.end.y), 0.0)).length()


## The garden is the only green ground.
func color_at(x: float, z: float, height: float, upness: float, colors: MapColors) -> Color:
	var green := 1.0 - smoothstep(3.0, 4.0, Vector2(x, z).distance_to(GARDEN))
	return super(x, z, height, upness, colors).lerp(Color("6f9a4a"), green)


## Flowers and grass grow only where the light lands.
func is_bare(spot: Vector2) -> bool:
	return spot.distance_to(GARDEN) > 3.5
