class_name MapColors
extends Resource
## The colors a map is painted with. Save one as a .tres file to share it between maps.

@export_group("Color plan")
## How far everything that grows, and the rock, is drawn toward the three colors below. 0 leaves all colors as they are.
## A place looks designed when large areas share one family of color and a second one is rare.
@export_range(0.0, 1.0, 0.05) var plan: float = 0.0
## What most of the land is: grass, leaves, bushes, ferns, moss.
@export var plan_main: Color = Color("7cc043")
## The rare one, which draws the eye: autumn trees and flowers.
@export var plan_accent: Color = Color("f2a03c")
## Rock and far mountains.
@export var plan_rock: Color = Color("9a86a0")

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


## These colors, drawn toward the plan. GameMap calls it before anything is built.
func planned() -> MapColors:
	if plan <= 0.0:
		return self
	var result := duplicate() as MapColors
	for key: StringName in [&"grass_color", &"dry_grass_color", &"bright_patch_color", &"middle_patch_color", &"deep_patch_color", &"moss_color", &"ivy_color", &"fern_color", &"pine_color"]:
		result.set(key, _drawn(get(key), plan_main))
	for key: StringName in [&"cliff_color", &"stone_color", &"far_stone_color", &"far_mountain_color"]:
		result.set(key, _drawn(get(key), plan_rock))
	for key: StringName in [&"leaf_colors", &"bush_colors"]:
		var mixed: Array[Color] = []
		for color: Color in get(key):
			var near_main := absf(angle_difference(color.h * TAU, plan_main.h * TAU)) <= absf(angle_difference(color.h * TAU, plan_accent.h * TAU))
			mixed.append(_drawn(color, plan_main if near_main else plan_accent))
		result.set(key, mixed)
	# Flowers are pale or in the rare color, never every color at once.
	var petals: Array[Color] = []
	for index in flower_colors.size():
		petals.append(flower_colors[index].lerp(plan_accent if index % 2 == 1 else plan_accent.lerp(Color.WHITE, 0.82), plan))
	result.flower_colors = petals
	return result


## Takes most of the other's hue and part of its strength, and keeps its own lightness.
func _drawn(color: Color, toward: Color) -> Color:
	var turn := angle_difference(color.h * TAU, toward.h * TAU) / TAU
	return Color.from_hsv(fposmod(color.h + turn * 0.8 * plan, 1.0), lerpf(color.s, toward.s, 0.6 * plan), color.v)


## For shaders with a calm meadow: how each patch differs from `grass_color`, which the ground is painted with.
func patches() -> Dictionary[StringName, Variant]:
	var base := grass_color.srgb_to_linear()
	var result: Dictionary[StringName, Variant] = {}
	for patch: Array in [[&"bright_patch", bright_patch_color], [&"middle_patch", middle_patch_color], [&"deep_patch", deep_patch_color]]:
		var tone := (patch[1] as Color).srgb_to_linear()
		result[patch[0]] = Vector3(tone.r / base.r, tone.g / base.g, tone.b / base.b)
	return result
