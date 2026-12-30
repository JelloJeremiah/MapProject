class_name MapColors
extends Resource
## The colors a map is painted with. Save one as a .tres file to share it between maps.

@export_group("Ground")
@export var shore_color: Color = Color("8d8069")
@export var grass_color: Color = Color("6f9a4a")
@export var dry_grass_color: Color = Color("b9a855")
## Bare patches between the grass.
@export var earth_color: Color = Color("6b5644")
@export var cliff_color: Color = Color("86706c")
## Deep water of a lake.
@export var water_color: Color = Color("1d5c6b")

@export_group("Calm meadow")
## The three greens that flow through the grass, on maps with `calm_meadow`. They take the place of the grass colors above.
@export var bright_patch_color: Color = Color("8cb64c")
@export var middle_patch_color: Color = Color("6fae4a")
@export var deep_patch_color: Color = Color("4f924e")

@export_group("Plants")
@export var moss_color: Color = Color("6b8040")
@export var ivy_color: Color = Color("4f7d42")
@export var leaf_colors: Array[Color] = [Color("5f8f4a"), Color("c98a3a"), Color("b9543a"), Color("7fa04a")]
@export var bush_colors: Array[Color] = [Color("5d8a45"), Color("4c7a48"), Color("7f9a48"), Color("a8703a")]
@export var fern_color: Color = Color("5a8a48")
@export var pine_color: Color = Color("3f6650")
@export var trunk_color: Color = Color("5e4338")
@export var flower_colors: Array[Color] = [Color("f2e9d8"), Color("e8a0b0"), Color("f0c050"), Color("9a8ae0")]

@export_group("Stone and magic")
@export var stone_color: Color = Color("a09890")
@export var rune_color: Color = Color("5fe0e0")

@export_group("Far away")
@export var far_stone_color: Color = Color("6d6680")
@export var far_mountain_color: Color = Color("6a6a8c")
@export var snow_color: Color = Color("d8d4e0")


## For shaders with a calm meadow: how each patch differs from `grass_color`, which the ground is painted with.
func patches() -> Dictionary[StringName, Variant]:
	var base := grass_color.srgb_to_linear()
	var result: Dictionary[StringName, Variant] = {}
	for patch: Array in [[&"bright_patch", bright_patch_color], [&"middle_patch", middle_patch_color], [&"deep_patch", deep_patch_color]]:
		var tone := (patch[1] as Color).srgb_to_linear()
		result[patch[0]] = Vector3(tone.r / base.r, tone.g / base.g, tone.b / base.b)
	return result
