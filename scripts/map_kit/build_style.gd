class_name BuildStyle
extends Resource
## How people build in one place: what walls and roofs are made of, what hangs on them and what stands on them.
## A map names one in `building_style`, and `buildings.add_quarter` gives a part of the map another. The files are in
## styles/. A style never names a house: MapBuilding asks it, and wealth, purpose, water, cold and age choose within it.
## Lists called ladders go from the poorest house to the richest.

## What lies on roofs, and over the iron frame of IRON walls. The pieces are models in props/parts.
enum Covering { CORRUGATED, SEAMED, TILES, SLATES, SHAKES, THATCH, PLATES, PANELS }
enum Frame { WOOD, IRON, SMOOTH }
enum Purpose { HOME, SHOP, INN, WORKS, STORE, HALL }
## What a town far away looks like.
enum FarTown { OLD, STACKS, TOWERS }

@export var title: String = ""

@export_group("Whole models")
## A set in props/towns ("steam", "brass" or "future"). Houses, street furniture, bridges and the city on the horizon then come
## from it, each modeled whole, and streets are paved. Empty: houses are put together by the building kit, as below.
@export var town: String = ""
## What streets are paved with: a PaintKit.Surface, or -1 for bare earth.
@export var paving: int = -1
@export var paving_color := Color("8a8278")
## 0 is spotless, 1 sooty, dusty and crumbling.
@export_range(0.0, 1.0, 0.05) var grime: float = 0.5
## Large panes set straight into the wall, instead of wooden frames with bars.
@export var bare_glass: bool = false

@export_group("Walls")
## A ladder of MapBuilding.Style for houses that ask for LOCAL.
@export var walls: PackedInt32Array = [MapBuilding.Style.TIMBER]
## What is built here where a map asks for one of the kit's kinds by name, as MapBuilding.Style to MapBuilding.Style.
@export var instead: Dictionary[int, int] = {}
## Colors for each MapBuilding.Style. A house takes one.
@export var wall_colors: Dictionary[int, PackedColorArray] = {}
## A ladder of Covering for IRON walls.
@export var cladding: PackedInt32Array = [Covering.CORRUGATED]
## What stone walls are really built of.
@export var masonry: PaintKit.Surface = PaintKit.Surface.FIELDSTONE
@export var stone_color := Color("9a9288")
@export var frame: Frame = Frame.WOOD
@export var frame_color := Color("5a4232")
@export var door_colors: PackedColorArray = [Color("6a4a34")]
@export var door: String = "" ## A model in props/parts, or nothing for boards.
@export var shutters: bool = true

@export_group("Roofs")
@export var roofs: PackedInt32Array = [Covering.SHAKES] ## A ladder of Covering.
@export var roof_colors: Dictionary[int, PackedColorArray] = {} ## For each Covering.
## How many houses have a flat roof where nobody asked for a certain one.
@export_range(0.0, 1.0, 0.05) var flat_roofs: float = 0.0
@export_range(0.3, 1.6, 0.05) var steepness: float = 0.95
@export var battlements: bool = false
## The wealth from which roofs have gutters and downpipes. Above 1 nobody has any.
@export_range(0.0, 1.1, 0.05) var gutters_from: float = 1.1
@export var gutter_color := Color("6a6c70")
## Metal stacks above the roof instead of masonry.
@export var iron_stacks: bool = false
@export var stack_color := Color("5a5652")
@export var chimney_pots: bool = false

@export_group("Pieces")
## Names of models in props/parts, or nothing.
@export var hood: String = ""
@export var sill: String = ""
@export var door_hood: String = ""
@export var coping: String = "sill_stone"
@export var lamp: String = "lamp_old"
@export var lamp_color := Color("ffb861")
@export var sign: String = "sign_blade"
@export var trim_color := Color("9a9288") ## Hoods, sills and coping.
## What stands on roofs and hangs on walls, for each Purpose. HOME serves any that is missing.
@export var on_roof: Dictionary[int, PackedStringArray] = {}
@export var on_wall: Dictionary[int, PackedStringArray] = {}
## How much of that there is. 1 is about one thing for every 5 metres of wall.
@export_range(0.0, 3.0, 0.1) var amount: float = 1.0
## Pipes that climb the walls: 0 none, 1 on every workshop and some homes.
@export_range(0.0, 1.0, 0.05) var pipes: float = 0.0
@export var pipe_color := Color("8a6a4a")

@export_group("Age")
@export_range(0.0, 1.0, 0.05) var rust: float = 0.3
## How many sheets, tiles or slates have been replaced with others of another color.
@export_range(0.0, 1.0, 0.05) var patches: float = 0.1

@export_group("Around")
@export var fences: PackedInt32Array = [2, 1, 0] ## A ladder of MapLinks.Fence.
@export var fence_color := Color("8b7355")
@export var far_town: FarTown = FarTown.OLD


## The rung of a ladder that suits a wealth from 0 to 1. `luck` from 0 to 1 moves it a little.
static func rung(ladder: PackedInt32Array, wealth: float, luck: float) -> int:
	return ladder[clampi(floori((wealth + (luck - 0.5) * 0.3) * ladder.size()), 0, ladder.size() - 1)]


static func one_of(colors: PackedColorArray, luck: float, otherwise: Color) -> Color:
	return otherwise if colors.is_empty() else colors[mini(int(luck * colors.size()), colors.size() - 1)]


## What a house is really built as.
func kind_for(asked: int, wealth: float, luck: float) -> int:
	if asked == MapBuilding.Style.LOCAL:
		return rung(walls, wealth, luck)
	return instead.get(asked, asked)


func things(from: Dictionary[int, PackedStringArray], purpose: int) -> PackedStringArray:
	return from.get(purpose, from.get(Purpose.HOME, PackedStringArray()))
