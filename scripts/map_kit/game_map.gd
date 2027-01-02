class_name GameMap
extends Node3D
## The base of every map. It asks the map for its land, then builds the ground, river, cliffs,
## landmarks and plants from that. To make a new map, extend this and MapLand:
## see tools/map_template for the smallest example.

const SAND_GROUND: Shader = preload("res://shaders/sand_ground.gdshader")

## Change this number for a different arrangement of hills, trees and rocks.
@export var map_seed: int = 7
@export var colors: MapColors
## How much sun, sky and weather reaches this place. Leave empty for a map under the open sky.
@export var surroundings: Surroundings
## What open ground is made of, between the patches of bare earth, pebbles and rock.
@export var ground_surface: PaintKit.Surface = PaintKit.Surface.TURF
## What river banks and beds are made of. EARTH is fine soil; PEBBLES and ROCK suit mountain streams.
@export var bank_surface: PaintKit.Surface = PaintKit.Surface.EARTH
## Desert floor: wind ripples in loose sand and cracked, dried clay, wherever the land's `loose_at` and `clay_at` say so.
@export var sandy_ground: bool = false
## Dust that streaks low over the ground, and a few dust devils. 0 is none.
@export_range(0.0, 2.0, 0.1) var blowing_dust: float = 0.0

## How people build here: a file from styles/. Roofs, walls, pipes, lamps, fences and far towns follow it, and `buildings.add_quarter`
## gives part of the map another. Without one, houses are the plain kit.
@export var building_style: BuildStyle

## What years do to buildings and the ground they stand on: soil banked up against walls, damp and moss in closed corners, corners
## worn bare, dirt splashed up the walls, oil and soot around engines and fires, stones around rocks. 0 is none, 1 a lived-in place.
@export_range(0.0, 1.5, 0.05) var ground_wear: float = 0.0
## Scattered chips, now and then a broken patch, and splinters in wood along the edges of buildings, on rich and poor ones alike.
## Most of every edge stays whole. They find their places themselves.
## 0 is none, 1 a lived-in place.
@export_range(0.0, 1.5, 0.05) var edge_wear: float = 0.0
## How strongly lit windows, signs and furnaces color the ground and walls near them after dark. 0 is none.
@export_range(0.0, 2.0, 0.05) var near_glow: float = 0.0

@export_group("Sound")
## What footsteps sound like on this map's own ground: a name such as "mud" or "metal". Leave empty to go by what the ground is made of.
@export var own_footing: String = ""
## The same for things the map has built itself. Buildings from the kit have wooden floors.
@export var built_footing: String = "rock"

@export_group("Plants and rocks")
@export_range(0, 200) var tree_count: int = 34
@export_range(0, 200) var rock_count: int = 40
@export_range(0, 6000) var far_tree_count: int = 2600
## Lawn is short all over. Meadow mixes short, full, tall and dry grass. Wild is taller, Dry is thin and wiry.
@export var grass_type: MapGrass.Meadow = MapGrass.Meadow.MEADOW
## Graphic grass: a calm carpet in three greens that drift into each other along the wind.
## The greens are in `colors`. `grass_type` then changes nothing.
@export var calm_meadow: bool = false
## Grass, flowers and undergrowth all bend to the same gusts, which roll over the land in waves.
## A calm meadow always does this for its grass; the graphic trees do too.
@export var rolling_wind: bool = false
## How thick the grass is. 0 is none, 0.4 is sparse, 1 is a full meadow.
@export_range(0.0, 2.0, 0.05) var lushness: float = 1.0
@export_range(0, 400) var bush_count: int = 130
## How many bushes, ferns and flowers grow together in thickets and drifts, each with a reason to be there, instead of
## evenly spread. The rest stand alone. Plants then also thin out with distance. 0 is the old, even look.
@export_range(0.0, 1.0, 0.05) var thickets: float = 0.0
## Ferns, and as many broad-leaved plants.
@export_range(0, 1000) var fern_count: int = 260
@export_range(0, 2000) var wildflower_count: int = 420
@export_range(0, 400) var mushroom_count: int = 90
@export_range(0, 30) var log_count: int = 9

## Stands of reeds and patches of water lilies in the shallows of a lake.
@export_range(0, 1500) var reed_count: int = 0
@export_range(0, 600) var lily_count: int = 0
## Gulls that wheel over the middle of the map's water or over `gull_haunt`.
@export_range(0, 24) var gull_count: int = 0
@export var gull_haunt: Vector3 = Vector3(0.0, 14.0, 0.0)

@export_group("Calm meadow")
## How wide a clump of grass is, in metres. Blades of one clump lean the same way.
@export_range(0.6, 4.0, 0.1) var clump_width: float = 1.5
## How much clumps differ in height, shade and direction. 0 is an even lawn.
@export_range(0.0, 1.0, 0.05) var clumpiness: float = 1.0
## How much taller and shorter whole areas of grass are.
@export_range(0.0, 0.7, 0.05) var height_change: float = 0.4
## How far gusts bend the grass. 1 is a gentle breeze, 0 keeps it still.
@export_range(0.0, 3.0, 0.05) var grass_sway: float = 1.0
## How clearly gusts of wind show as soft patches of light over the field.
@export_range(0.0, 1.5, 0.05) var wave_strength: float = 1.0
## Soft shine of the sun along bent blades.
@export_range(0.0, 2.0, 0.05) var grass_shine: float = 1.0
## Grass painted on the ground beyond the last real blades and on the far land, tuft by tuft, so fields run on to the horizon.
## 0 is off, 1 is clear. Needs `calm_meadow`.
@export_range(0.0, 1.0, 0.05) var painted_fields: float = 0.0

@export_group("Far scenery")
## A grown landscape around the map: a name from art/far_land: "alps", "highland", "lakeland" (a long lake to the north) or "badlands" (dry, with mesas). Plains, lakes, rivers, mountains and forests
## then follow by themselves (see tools/far_land). Empty keeps simple hills, and only then do `far_woods` and `far_peaks` count.
@export var far_land: String = ""
## Turns that landscape around the map, in degrees, to put another side of it in view.
@export_range(-180.0, 180.0, 1.0) var far_land_turn: float = 0.0
## How dense its forests are. 0 is none.
@export_range(0.0, 1.0, 0.05) var far_forests: float = 1.0
## Hedgerows along old fields, copses and single trees on the open land between the forests. Without anything of a known size
## out there, nobody can tell how far they look. Needs `far_land`.
@export_range(0.0, 1.0, 0.05) var open_country: float = 0.0
## Flat painted woods across the far land. 0 is none.
@export_range(0.0, 2.0, 0.05) var far_woods: float = 1.0
## Towns and castles in the distance, set where they can be seen from the map.
@export_range(0, 6) var far_towns: int = 2
@export_range(0, 3) var far_castles: int = 1
## Height of the last ring of peaks behind everything. 0 is none.
@export_range(0.0, 2.0, 0.05) var far_peaks: float = 1.0

## Trees with clear balls of leaves and curved trunks (see GraphicTree): oaks, birches, pines and spruces in the map's own colors, and simpler ones far away.
@export var graphic_trees: bool = false
## Bushes, ferns and flowers in the same style as those trees.
@export var graphic_plants: bool = false

@export_group("Cliffs")
## Large, calm rock faces with few cracks, for cliffs and boulders. 0 is the busy, detailed rock.
@export_range(0.0, 1.0, 0.05) var calm_rock: float = 0.0
## 0 is nearly smooth rock, 1 is craggy, 2 is wild.
@export_range(0.0, 2.0, 0.05) var cliff_ruggedness: float = 1.0
## How much moss grows on the rock.
@export_range(0.0, 1.0, 0.05) var moss_amount: float = 0.5
## How much ivy hangs from the ledges. 0 means none.
@export_range(0.0, 2.0, 0.05) var hanging_plants: float = 1.0

## Rock that breaks along its layers and joints, from great overhangs down to a fist, with damp streaks, lichen and moss on its ledges.
## For cliffs, boulders and fallen stones alike.
@export var broken_rock: bool = false
## Jointed is hard mountain rock, layered is sandstone in level bands, for dry lands.
@export var rock_kind: RockForm.Kind = RockForm.Kind.JOINTED
## How much the layers climb: 0 is level, 0.2 a clear slant. All rock on a map leans the same way.
@export_range(-0.5, 0.5, 0.01) var rock_dip: float = 0.17
## Dark streaks where water runs down the rock.
@export_range(0.0, 1.0, 0.05) var damp_rock: float = 0.5

@export_group("Ledges")
## Lets hard layers of rock break out of the hills as cliffs about this high, in metres. They follow the slopes by themselves,
## fade out, and stay off paths, water and villages (see LandLedges). 0 is none. Flat land stays flat.
@export_range(0.0, 12.0, 0.5) var ledge_height: float = 0.0
## How much of the slopes that suit them get one.
@export_range(0.0, 1.0, 0.05) var ledge_share: float = 0.5
## How many stones have fallen from them.
@export_range(0.0, 3.0, 0.1) var rubble: float = 1.0

@export_group("Windows")
## Share of windows with a lamp inside. Fewer are lit by day, all of them at night.
@export_range(0.0, 1.0, 0.05) var lit_windows: float = 0.6
## 0 is freshly washed, 0.3 is lived in, 1 can hardly be seen through.
@export_range(0.0, 1.0, 0.05) var window_dust: float = 0.2
## Share of windows with broken panes.
@export_range(0.0, 1.0, 0.05) var broken_windows: float = 0.0
## Share of windows with planks nailed across them.
@export_range(0.0, 1.0, 0.05) var boarded_windows: float = 0.0
## Frost and snow that never leave, for frozen places. Snowy weather brings its own.
@export_range(0.0, 1.0, 0.05) var window_frost: float = 0.0
## Moss creeping in from the edges, for damp and forgotten places.
@export_range(0.0, 1.0, 0.05) var window_moss: float = 0.0

@export_group("Cave")
## Spikes hanging from the ceiling, on maps that have one. About half have a partner on the floor.
@export_range(0, 400) var stalactite_count: int = 90

@export_group("Water")
## How many stones break up the stream. 0 is nearly none.
@export_range(0.0, 3.0, 0.1) var stream_stones: float = 1.0
## Mist and flying drops where a waterfall lands. 0 means none.
@export_range(0.0, 2.0, 0.05) var waterfall_mist: float = 1.0
## How cloudy the river is. 0 is clear as glass, 3 hides the bed.
@export_range(0.0, 4.0, 0.1) var river_murk: float = 0.7
## Size of the ripples on the river. 0 is a mirror.
@export_range(0.0, 3.0, 0.1) var river_ripples: float = 1.0
## Height of the waves on a lake. 1 is a light breeze, about 40 cm from trough to crest. Boats and swimmers ride them. 0 is flat.
@export_range(0.0, 2.5, 0.1) var waves: float = 0.0
## Colorful plants, blossoms and stones in shallow water, and schools of fish. 0 is a bare bed.
@export_range(0.0, 2.0, 0.1) var water_life: float = 0.0

var terrain: MapLand
## The ground's own material, for whatever should melt into it.
var ground_look: ShaderMaterial
var lights: MapLights
var windows: MapWindows
var buildings: MapBuildings
## Walks that must be possible, from one place to another: over bridges, up steps, through arches. tests/map_check.gd tries them.
var ways: Array[PackedVector3Array] = []
## Where a boarded way leads from an upper door to a hill. Walls and fences laid afterward leave a gap there.
var back_doors: PackedVector2Array = []
## Things that glow without a halo or a lamp, for `near_glow`. Use `add_glow`.
var glows: Array[Array] = []
## Fences and field walls, along which brambles grow where nobody keeps them down (`thickets`).
var hedges: Array[PackedVector2Array] = []
## Oil and soot on the ground, for `ground_wear`: x, z, reach in metres and strength from 0 to 1. Use `add_stain`.
var stains: PackedVector4Array = []
var _shore := MapShore.new()
var _nearby := MapNearby.new()
var _glow := MapGlow.new()

@onready var _spawn: Marker3D = $SpawnPoint


func _ready() -> void:
	if colors == null:
		colors = MapColors.new()
	colors = colors.planned()
	Settlement.style = building_style
	terrain = _make_land()
	if calm_meadow:
		terrain.dry_share = 0.0
		terrain.far_dry_share = 0.3
	if far_land != "":
		terrain.far_land = FarLand.open(far_land, far_land_turn)
		terrain.far_radius = FarLand.DRAWN_FROM * 1.06 # The landscape draws itself from there on.
	if broken_rock:
		terrain.turf_to = 0.62
		terrain.rock_from = 0.50
	terrain.measure()
	var ledges := LandLedges.new(map_seed, terrain.grid)
	_leave_benches(ledges)
	ledges.grow(terrain, Vector2(_spawn.position.x, _spawn.position.z), ledge_height, ledge_share)
	if not ledges.lines.is_empty():
		terrain.ledges = ledges
	terrain.keep_clear(Vector2(_spawn.position.x, _spawn.position.z), 9.0, 0.0, 5.0, 7.0)
	_build_ground()
	_build_lakes()
	if terrain.lake != null:
		var lake := MapLake.new()
		lake.name = "Lake"
		add_child(lake)
		lake.build(self)
	if terrain.river != null:
		var river := MapRiver.new()
		river.name = "River"
		add_child(river)
		river.build(self)
	if not terrain.streams.is_empty():
		var running := MapStreams.new()
		running.name = "Streams"
		add_child(running)
		running.build(self)
	var cliffs := MapCliffs.new()
	cliffs.name = "Cliffs"
	add_child(cliffs)
	cliffs.build(self)
	_lay_cliffs(cliffs)
	cliffs.finish()
	var ceiling: MapCeiling = null
	if terrain.ceiling_at(0.0, 0.0) != INF:
		ceiling = MapCeiling.new()
		ceiling.name = "Ceiling"
		add_child(ceiling)
		ceiling.build(self)
	lights = MapLights.new()
	lights.name = "Lights"
	add_child(lights)
	lights.build(self)
	windows = MapWindows.new()
	windows.name = "Windows"
	windows.build(self)
	buildings = MapBuildings.new()
	buildings.name = "Buildings"
	buildings.build(self)
	_build_landmarks()
	MapStreams.bridge_paths(self)
	if buildings.finish():
		add_child(buildings)
	else:
		buildings.free()
		buildings = null
	if windows.finish(): # A map without windows gets nothing extra.
		add_child(windows)
	else:
		windows.free()
	if ceiling != null:
		ceiling.hang_spikes()
	var foliage := MapFoliage.new()
	foliage.name = "Foliage"
	add_child(foliage)
	foliage.build(self)
	var own_rocks := foliage.rocks.size() # Those below a cliff lie in rubble already.
	foliage.rocks.append_array(cliffs.fallen)
	var undergrowth := MapUndergrowth.new()
	undergrowth.name = "Undergrowth"
	add_child(undergrowth)
	undergrowth.build(self, foliage.trees, foliage.rocks)
	if terrain.lake != null and reed_count + lily_count > 0:
		var shallows := WaterPlants.new()
		shallows.name = "WaterPlants"
		add_child(shallows)
		shallows.build(self)
	if water_life > 0.0 and (terrain.lake != null or terrain.river != null or not terrain.streams.is_empty()):
		var life := WaterLife.new()
		life.name = "WaterLife"
		add_child(life)
		life.build(self)
	if gull_count > 0:
		var gulls := Gulls.new()
		gulls.name = "Gulls"
		add_child(gulls)
		gulls.build(gull_count, gull_haunt, map_seed)
	var vistas := MapVistas.new()
	vistas.name = "Vistas"
	add_child(vistas)
	vistas.build(self)
	_plant_extras()
	if blowing_dust > 0.0:
		var dust := BlowingDust.new()
		dust.name = "BlowingDust"
		add_child(dust)
		dust.build(self, blowing_dust)
	if surroundings != null and surroundings.contact_shadows + surroundings.bounced_light > 0.0:
		_nearby.lay(self, undergrowth.spots())
	else:
		MapNearby.clear()
	if near_glow > 0.0 and surroundings != null and surroundings.contact_shadows + surroundings.bounced_light > 0.0:
		_glow.lay(self, _nearby)
	else:
		MapGlow.clear()
	RenderingServer.global_shader_parameter_set(&"wood_wear", edge_wear)
	if ground_wear > 0.0 and surroundings != null and surroundings.contact_shadows + surroundings.bounced_light > 0.0:
		var wear := MapWear.new()
		wear.name = "Wear"
		add_child(wear)
		wear.build(self, foliage.rocks.slice(0, own_rocks), _nearby)
	else:
		MapWear.clear()
	_spawn.position.y = terrain.height_at(_spawn.position.x, _spawn.position.z) + 0.1


# --- What each map fills in ---

## The shape of the land. Every map needs this one.
func _make_land() -> MapLand:
	return MapLand.new(map_seed)


## Ledges that people left standing, such as the bench of a quarry (`ledges.add_bench`).
func _leave_benches(_ledges: LandLedges) -> void:
	pass


## Rock over the walls and drops. This suits any map whose walls and drops go all the way around
## or run off its sides. Others can lay their own with `add_wall`, `add_drop` and `add_fence`.
func _lay_cliffs(cliffs: MapCliffs) -> void:
	cliffs.add_all()
	if terrain.from_drop(0.0, 0.0) != INF:
		add_fence(terrain.trace(terrain.from_drop, 1.6, 3.0)[0])


## Lights, ruins, buildings and anything else that makes the place itself.
func _build_landmarks() -> void:
	pass


## Trees and other things placed by hand after everything else grew, so nothing moves for them.
func _plant_extras() -> void:
	pass


# --- Shared by all maps ---

## Places a torch, campfire, lantern, crystal or shaft of light on the ground at x and z.
## `turn` is in degrees. `color` changes crystals and shafts; leave it out for their usual color.
func add_light(kind: MapLights.Kind, spot: Vector2, turn: float = 0.0, color: Color = Color.TRANSPARENT) -> Node3D:
	if color == Color.TRANSPARENT:
		color = colors.rune_color if kind == MapLights.Kind.CRYSTAL else MapLights.DAYLIGHT
	if kind == MapLights.Kind.LANTERN and buildings != null and buildings.has_town(spot): # The lamp of the style.
		var style := buildings.style_at(spot)
		buildings.town_models().stand_lamp(spot, turn, style)
		return buildings.town_models()
	var place := terrain.ground(spot)
	var roof := terrain.ceiling_at(spot.x, spot.y)
	terrain.keep_clear(spot, 3.0, 1.3)
	if kind == MapLights.Kind.CAMPFIRE:
		terrain.keep_bare(spot, 1.5)
		add_stain(spot, 1.5, 0.8)
	return lights.add(kind, place, deg_to_rad(turn), color, 14.0 if roof == INF else roof - place.y)


## Lets something that glows color what is near it. Lamps, fires, halos and windows do this by themselves.
func add_glow(place: Vector3, color: Color, reach: float = 4.0, power: float = 1.0) -> void:
	glows.append([place, color, reach, power])


## Oil below an engine, or soot around a fire. It only shows on maps with `ground_wear`.
func add_stain(spot: Vector2, reach: float, strength: float = 0.8) -> void:
	stains.append(Vector4(spot.x, spot.y, reach, strength))


## A place that keeps making a sound, such as a fire or a humming machine. `sound` is a name from sounds/beds,
## `loud` goes from 0 to 1 and `reach` is how far off it can be heard, in metres. Only the nearest few are played.
func add_sound(sound: String, place: Vector3, loud: float = 1.0, reach: float = 12.0, holder: Node3D = null) -> Node3D:
	var spot := Marker3D.new()
	spot.position = place
	spot.set_meta(&"sound", sound)
	spot.set_meta(&"loud", loud)
	spot.set_meta(&"reach", reach)
	spot.add_to_group(&"sound_spots")
	(holder if holder != null else self).add_child(spot)
	return spot


## Something for metal, glass and puddles to reflect, within `size` metres around a place.
func add_mirror(spot: Vector2, size: Vector3) -> MapMirror:
	var mirror := MapMirror.new()
	mirror.position = terrain.ground(spot) + Vector3.UP * 3.0
	mirror.size = size
	add_child(mirror)
	return mirror


## An unseen barrier along a line, so nobody falls off a cliff.
func add_fence(path: PackedVector2Array) -> void:
	var fence := StaticBody3D.new()
	fence.add_to_group(&"unseen") # The DM's mouse reaches through it.
	add_child(fence)
	for index in path.size() - 1:
		var from := Vector3(path[index].x, 0.0, path[index].y)
		var to := Vector3(path[index + 1].x, 0.0, path[index + 1].y)
		var shape := BoxShape3D.new()
		shape.size = Vector3(from.distance_to(to) + 0.6, 120.0, 0.6)
		var turn := Basis(Vector3.UP, -atan2(to.z - from.z, to.x - from.x))
		PaintKit.add_shape(fence, shape, Transform3D(turn, (from + to) * 0.5))


## The ground is drawn in tiles this wide, and the land around it in larger ones.
const TILE: float = 44.0
const FAR_TILE: float = 190.0


func _build_ground() -> void:
	_shore.lay(terrain)
	var settings: Dictionary[StringName, Variant] = {
		&"rim_amount": 0.12, &"surface_kind": ground_surface, &"blends_ground": true, &"earth_color": colors.earth_color, &"bank_kind": bank_surface, &"moss_amount": moss_amount}
	if building_style != null and building_style.paving >= 0:
		settings[&"bare_kind"] = building_style.paving
		settings[&"earth_color"] = building_style.paving_color
	if calm_meadow:
		settings[&"rim_amount"] = 0.0
		settings.merge(colors.patches())
		settings[&"wave_strength"] = wave_strength
		settings[&"painted_fields"] = painted_fields
		settings[&"field_picture"] = PaintKit.FIELD
		if broken_rock: # Steep bare ground breaks like the cliffs beside it.
			settings.merge({&"crag_form": RockForm.FORM, &"crag_lean": RockForm.LEAN, &"crag_kind": rock_kind, &"crag_dip": rock_dip,
				&"crag_loose": true, &"crag_size": RockForm.WALL_SIZE, &"moss_color": colors.moss_color})
	if sandy_ground:
		settings.merge({&"surfaces": PaintKit.SURFACES, &"bumps": PaintKit.BUMPS})
	var look := PaintKit.material(PaintKit.CALM_GROUND if calm_meadow else (SAND_GROUND if sandy_ground else PaintKit.PAINT), settings)
	ground_look = look
	if terrain.grid > 1.0:
		var mirrored := _mirrored_ground(settings, terrain.lake.plane()) if terrain.lake != null else null
		add_child(WideGround.build(self, look, mirrored))
		if terrain.far_radius > 0.0:
			for tile in PaintKit.in_tiles(terrain.build_far_mesh(colors), FAR_TILE):
				var far := PaintKit.add_mesh(self, tile, look)
				if mirrored != null:
					far.layers = WaterMirror.UNREFLECTED
					WideGround.reflect(self, tile, mirrored)
		return
	var heights := terrain.sample_heights()
	var shape := HeightMapShape3D.new()
	shape.map_width = terrain.size_x * terrain.fine + 1
	shape.map_depth = terrain.size_z * terrain.fine + 1
	var measured := heights.duplicate()
	if terrain.fine > 1: # The shape's points are always a metre apart, so it is measured large and then scaled down.
		for index in measured.size():
			measured[index] *= terrain.fine
	shape.map_data = measured
	var body := StaticBody3D.new()
	body.name = "Ground"
	var near := terrain.build_near_mesh(heights, colors)
	var tiles := PaintKit.in_tiles(near, TILE)
	for tile in tiles:
		PaintKit.add_mesh(body, tile, look).layers = WaterMirror.UNREFLECTED
	if terrain.river != null:
		# Reflections get their own copy of the ground, cut off at the water.
		var cut := _mirrored_ground(settings, terrain.river.plane())
		for tile in tiles:
			WideGround.reflect(body, tile, cut)
	PaintKit.add_shape(body, shape, Transform3D(Basis.from_scale(Vector3.ONE / terrain.fine), Vector3.ZERO))
	add_child(body)
	if terrain.far_radius > 0.0:
		for tile in PaintKit.in_tiles(terrain.build_far_mesh(colors), FAR_TILE):
			PaintKit.add_mesh(self, tile, look)


func _mirrored_ground(settings: Dictionary[StringName, Variant], surface: Plane) -> ShaderMaterial:
	var cut := PaintKit.material(PaintKit.CALM_GROUND_MIRRORED if calm_meadow else PaintKit.PAINT_MIRRORED, settings)
	cut.set_shader_parameter(&"water_plane", Vector4(surface.normal.x, surface.normal.y, surface.normal.z, surface.d))
	return cut


func _build_lakes() -> void:
	if is_nan(terrain.lake_level) or terrain.lake != null: # A lake of the map's own reaches the horizon itself.
		return
	var lakes := PlaneMesh.new()
	lakes.size = Vector2(5000.0, 5000.0)
	var look := PaintKit.material(PaintKit.WATER, {
		&"rim_amount": 0.0, &"flows_along_uv": false, &"ripple_scale": 0.006, &"flow_speed": 0.006})
	PaintKit.add_mesh(self, lakes, look, Transform3D(Basis(), Vector3.UP * terrain.lake_level)).layers = WaterMirror.UNREFLECTED
