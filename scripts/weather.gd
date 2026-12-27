class_name Weather
extends Resource
## One kind of weather. It changes whatever mood is chosen, so any weather works with any mood.

const BLENDED: Array[StringName] = [
	&"rain", &"snow", &"fog_banks", &"lightning", &"wetness", &"snow_cover", &"overcast", &"darkness",
	&"sunlight", &"wind", &"haze", &"valley_fog", &"leaves", &"birds",
]

@export var title: String = "Clear"

@export_group("Falling")
@export_range(0.0, 1.0) var rain: float = 0.0
@export_range(0.0, 1.0) var snow: float = 0.0
@export_range(0.0, 1.0) var lightning: float = 0.0

@export_group("On surfaces")
@export_range(0.0, 1.0) var wetness: float = 0.0
@export_range(0.0, 1.0) var snow_cover: float = 0.0

@export_group("Sky and light")
## How far a gray cloud ceiling covers the sky.
@export_range(0.0, 1.0) var overcast: float = 0.0
@export_range(0.0, 1.0) var darkness: float = 0.0
## Share of the mood's sunlight that gets through.
@export_range(0.0, 1.0) var sunlight: float = 1.0

@export_group("Air")
## Multiplies the mood's wind.
@export_range(0.0, 3.0) var wind: float = 1.0
## Multiplies the mood's distant haze.
@export_range(0.0, 6.0) var haze: float = 1.0
## Drifting banks of fog near the ground.
@export_range(0.0, 1.0) var fog_banks: float = 0.0
## Fills the lowland below the cliff with a sea of mist.
@export_range(0.0, 1.0) var valley_fog: float = 0.0

@export_group("Life")
@export_range(0.0, 2.0) var leaves: float = 1.0
@export_range(0.0, 1.0) var birds: float = 1.0
