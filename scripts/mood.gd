class_name Mood
extends Resource
## One lighting mood: sun, sky, air and color. Every value blends smoothly into the next mood.

@export var title: String = "Mood"

@export_group("Sun or moon")
@export var sun_color: Color = Color.WHITE
@export var sun_energy: float = 1.5
## Degrees above the horizon.
@export_range(2.0, 90.0) var sun_height: float = 14.0
## Degrees to the left of north.
@export_range(-180.0, 180.0) var sun_side: float = 15.0
@export var sun_size: float = 1.0
@export var sun_glow: float = 1.0
@export var sun_glow_color: Color = Color.WHITE

@export_group("Sky")
@export var sky_top: Color = Color.BLUE
@export var sky_middle: Color = Color.PINK
@export var sky_horizon: Color = Color.ORANGE
@export var cloud_light: Color = Color.WHITE
@export var cloud_shadow: Color = Color.GRAY
@export_range(0.0, 1.0) var cloud_cover: float = 0.5
@export var cloud_speed: float = 1.0
@export var stars: float = 0.0

@export_group("Air")
## Color and strength of the light that fills the shadows.
@export var shadow_tint: Color = Color(0.5, 0.5, 0.8)
@export var shadow_fill: float = 0.6
@export var haze_color: Color = Color.ORANGE
## Haze over far distances.
@export var haze: float = 0.0005
## Mist close by, which makes god rays visible.
@export var mist: float = 0.003
@export var wind: float = 1.0
@export var mote_color: Color = Color(1.0, 0.8, 0.5)
## How strongly shafts of sunlight show through gaps.
@export var god_rays: float = 1.0

@export_group("Life")
@export_range(0.0, 1.0) var fireflies: float = 0.0
@export_range(0.0, 1.0) var birds: float = 1.0

@export_group("Picture")
@export var exposure: float = 1.0
## How much brighter shade is in places where the sky lights it (`sky_light` in Surroundings). For moods that turn too dark there.
@export_range(0.5, 3.0, 0.05) var shade_lift: float = 1.0
@export var contrast: float = 1.0
@export var saturation: float = 1.1
## Strength of the bloom around glowing things: runes, fireflies, lightning, the sun.
@export var glow: float = 0.6
## How bright something must be to bloom. Raise it if a bright sky turns hazy.
@export_range(0.5, 8.0) var glow_start: float = 1.15

@export_group("Color grade")
## Tints for the dark, middle and bright parts of the picture. Middle gray (128, 128, 128) changes nothing.
@export var grade_shadows: Color = Color(0.5, 0.5, 0.5)
@export var grade_middle: Color = Color(0.5, 0.5, 0.5)
@export var grade_lights: Color = Color(0.5, 0.5, 0.5)
