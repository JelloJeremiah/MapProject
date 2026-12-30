class_name ShotElement
extends Resource
## What a gun can shoot: fire, earth, ice, air, lightning, light, dark or poison. Each is a file in elements/, and everything about
## how it feels is set there. Its looks are effects/gun/<key>_muzzle and _impact, with a streak between them (ShotBolt), its sounds sounds/gun/<key>_shot and so on.

## Which body flies along inside the effect.
enum Slug { NONE, ROCK, ICE }
## What grows out of the spot that was hit.
enum Growth { NONE, ROCKS, CRYSTALS }

@export var title: String = "Fire"
## The first half of the names of its effects and sounds.
@export var key: StringName = &"fire"
@export var color: Color = Color(1.0, 0.45, 0.1)
## Which crystal in the drum turns to the barrel for it: fire, ice, storm, wind, earth, void. It takes on [member color].
@export_range(0, 5) var crystal: int = 0
@export_group("Flight")
## Metres per second. 0 is there at once, like lightning.
## Shots are bullets and lasers: always straight, never slower than about 200.
@export_range(0.0, 400.0, 5.0) var speed: float = 240.0
@export var slug: Slug = Slug.NONE
## Half the thickness of the streak at its tip, in metres.
@export_range(0.02, 0.5, 0.01) var bolt_width: float = 0.16
## Length of its hot tip, in metres.
@export_range(0.5, 20.0, 0.5) var bolt_length: float = 5.0
## How much of the trail is smoke, dust or fumes. 0 is a clean line of light.
@export_range(0.0, 1.0, 0.05) var trail_smoke: float = 0.3
@export var trail_color: Color = Color(0.4, 0.37, 0.36)
## Seconds the trail hangs in the air.
@export_range(0.05, 2.0, 0.05) var trail_life: float = 0.5
## A black middle that swallows light, for dark.
@export var swallows: bool = false
@export_group("Weight")
## How hard the gun kicks. 1 is a hand cannon.
@export_range(0.0, 2.0, 0.05) var kick: float = 1.0
## How hard the ground shakes where it hits.
@export_range(0.0, 2.0, 0.05) var quake: float = 1.0
## Seconds until the next shot.
@export_range(0.1, 3.0, 0.05) var pause: float = 0.8
## Seconds from touching something until it breaks loose, for elements that gather first.
@export_range(0.0, 2.0, 0.01) var hold: float = 0.0
@export_group("Light")
@export_range(0.0, 30.0, 0.5) var brightness: float = 9.0
@export_range(1.0, 30.0, 0.5) var reach: float = 11.0
## Seconds the light of the impact takes to die.
@export_range(0.05, 4.0, 0.05) var fading: float = 0.6
@export_group("Afterward")
## Size of the mark it leaves, in metres. 0 is none.
@export_range(0.0, 8.0, 0.1) var mark: float = 3.0
@export var growth: Growth = Growth.NONE
## Seconds until marks and growths begin to go.
@export_range(0.0, 30.0, 0.5) var stays: float = 7.0
## Whether effects/gun/<key>_rest plays on the spot, such as lingering flames.
@export var lingers: bool = false
## Seconds after the impact that its last sound begins, such as falling rubble.
@export_range(0.0, 3.0, 0.05) var after: float = 0.25

const FOLDER: String = "res://elements/"
const ORDER: Array[String] = ["fire", "earth", "ice", "air", "lightning", "light", "dark", "poison"]

static var _all: Array[ShotElement] = []


static func all() -> Array[ShotElement]:
	if _all.is_empty():
		for each in ORDER:
			_all.append(load(FOLDER + each + ".tres"))
	return _all
