class_name Surroundings
extends Resource
## What kind of place a map is, and so how much of the sky, sun and weather reaches it.
## It adjusts whatever mood and weather are chosen, so all of them work in any place.
## Ready-made: surroundings/outdoors.tres, meadow.tres (outdoors with sky light and cloud shadows), sheltered.tres and underground.tres.

@export_group("Light from the sky")
## Share of the sun or moon that gets in. Roofs and walls still cast their own shadows.
@export_range(0.0, 1.0) var sun: float = 1.0
## Share of the soft light from the sky that fills the shadows.
@export_range(0.0, 1.0) var daylight: float = 1.0
## Gives shade real form: it takes the sky's color from above, the sun's glow from its side and `ground_light` from below.
## At 0, shade is one flat color from every side.
@export_range(0.0, 1.0, 0.05) var sky_light: float = 0.0
## The color that sunlit ground throws back up, for `sky_light`: green over grass, sandy over desert.
@export var ground_light: Color = Color(0.45, 0.5, 0.3)
## One recipe for sunlight on everything: ground, grass, rocks, trees and painted clothes. At 0 they keep older, separate ones.
@export_range(0.0, 1.0, 0.05) var one_sun: float = 0.0
## Soft shade where things touch: under bushes and rocks, around trunks and feet, in corners.
@export_range(0.0, 1.0, 0.05) var contact_shadows: float = 0.0
## Sunlight thrown back by the ground onto whatever stands on it, and by sunlit cliffs onto the ground.
@export_range(0.0, 2.0, 0.05) var bounced_light: float = 0.0
## Lets sunlit things get truly bright and colorful instead of milky.
@export_range(0.0, 1.0, 0.05) var clear_highlights: float = 0.0
## Keeps bright colors pure, instead of letting them fade toward gray as film does. The moods are tuned for this.
@export var pure_color: bool = false
## Gives the shaded sides of buildings and props a rich tone of their own, warm for brick and teal for green copper,
## instead of the gray or blue of the sky. Shade stays as dark as it was. Which way each material leans is in shaders/own_shade.gdshaderinc.
@export_range(0.0, 1.0, 0.05) var colored_shade: float = 0.0
## No drawn outlines on rock, soil and trunks: only people, animals and things people made keep theirs.
@export var quiet_land: bool = false
## Light that is always there, whatever the mood, so a cave is dim rather than black.
@export var own_light: Color = Color(0.35, 0.45, 0.7)
@export_range(0.0, 2.0) var own_light_strength: float = 0.0

@export_group("A look of its own")
## A sky and light that replace everything `Atmosphere` paints: moods, weather, outlines, bloom and the look sliders do nothing here.
## For the crud valley, which keeps the look of the first day. Leave empty everywhere else.
@export var own_environment: Environment
@export var own_sun_color: Color = Color.WHITE
@export_range(0.0, 4.0, 0.05) var own_sun_energy: float = 1.0
@export_range(0.0, 90.0, 1.0) var own_sun_height: float = 45.0
@export_range(-180.0, 180.0, 1.0) var own_sun_side: float = 0.0

@export_group("Weather")
## How far rain, snow, puddles, settled snow and fog banks get in.
@export_range(0.0, 1.0) var falling: float = 1.0
## How far clouds and storms darken the place.
@export_range(0.0, 1.0) var clouds: float = 1.0
@export_range(0.0, 1.0) var wind: float = 1.0
## Soft shadows of single clouds that drift over the land with the wind. At 0 they are huge and barely seen.
@export_range(0.0, 1.0, 0.05) var cloud_shadows: float = 0.0

## Clouds in the sky made of clear, round puffs with bright tops and shaded undersides, like the leaves of graphic trees.
@export_range(0.0, 1.0, 0.05) var puffy_clouds: float = 0.0

## Single clouds at two heights, from specks at the horizon to great ones overhead. They drift past each other and make the sky deep.
@export_range(0.0, 1.0, 0.05) var cloud_flocks: float = 0.0
## Gives the heaped clouds different builds: some rise into towers, some lie flat.
@export_range(0.0, 1.0, 0.05) var cloud_towers: float = 0.0
## High, thin clouds drawn out and curled by the wind.
@export_range(0.0, 1.0, 0.05) var cloud_streaks: float = 0.0
## Dirty air that hangs over a city or its works, lit from below.
@export_range(0.0, 1.0, 0.05) var smog: float = 0.0
@export var smog_color: Color = Color(0.72, 0.48, 0.32)

@export_group("Life")
@export_range(0.0, 1.0) var birds: float = 1.0
@export_range(0.0, 1.0) var leaves: float = 1.0
@export_range(0.0, 1.0) var fireflies: float = 1.0

@export_group("Sound")
## How much sounds ring here. 0 is open land, 0.3 a narrow street, 1 a great cave.
@export_range(0.0, 1.0) var echo: float = 0.0
## Crickets at night and in the evening.
@export_range(0.0, 1.0) var insects: float = 1.0
## Long sounds that are always there, whatever the weather: a name from sounds/beds, and how loud from 0 to 1.
@export var own_sounds: Dictionary[String, float] = {}
## Short sounds heard far away every now and then: folders in sounds/, such as "work/creak".
@export var far_sounds: Array[String] = []

@export_group("Color")
## The place's own tint of dark, middling and light tones, added to the mood's. Middle gray changes nothing.
@export var grade_shadows: Color = Color(0.5, 0.5, 0.5)
@export var grade_middle: Color = Color(0.5, 0.5, 0.5)
@export var grade_lights: Color = Color(0.5, 0.5, 0.5)
## Multiplies how strong colors are.
@export_range(0.0, 1.5) var saturation: float = 1.0

@export_group("Air")
## The place's own air color, and how far it replaces the mood's.
@export var air_color: Color = Color(0.12, 0.15, 0.22)
@export_range(0.0, 1.0) var air_color_share: float = 0.0
## Multiplies the mist close by, which makes light beams and torch glow visible.
@export_range(0.0, 10.0) var mist: float = 1.0
## Mist that lies on the land in thin sheets, one behind the other, instead of a fog that fills the whole air.
@export_range(0.0, 1.0, 0.05) var layered_mist: float = 0.0
## Air that thickens in clear steps between 300 and 1200 m, so far things turn into outlines and no foot of theirs shows.
## The Mist slider can add to it but never takes it away.
@export_range(0.0, 1.5, 0.05) var distance_mist: float = 0.0
## Height of the ground that all this mist lies on.
@export var mist_level: float = 0.0
## Far lights are small, clear points instead of wide smudges.
@export_range(0.0, 1.0, 0.05) var clean_lights: float = 0.0
## Height under which a sea of mist gathers, in clear weather and in thick fog.
@export var low_mist_height: float = -48.0
@export var low_mist_height_in_fog: float = -20.0
