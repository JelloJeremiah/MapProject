class_name Gun
extends Node3D
## A gun a character can summon. Its middle is where the hand holds it, and the barrel points along -Z.
## The models come from art/characters/jericho/gun/export_game.py. [GunPose] puts it in the hand.

const GUN: Shader = preload("res://shaders/ink_gun.gdshader")
const ENERGY: Shader = preload("res://shaders/gun_energy.gdshader")
const GEM: Shader = preload("res://shaders/gun_gem.gdshader")
const GLASS: Shader = preload("res://vehicles/motorcycle/lamp_glass.gdshader")

@export var model: PackedScene
## 1 is the size it was modeled at.
@export_range(0.5, 1.5, 0.01) var size: float = 0.85
@export_group("Look")
## Brightens the metal so it reads clearly in the painted world.
@export_range(0.5, 4.0, 0.05) var brightness: float = 1.35
## Color strength. 1 is as made.
@export_range(0.0, 1.5, 0.05) var vividness: float = 0.95
## How strongly the metal mirrors the sky and catches the light.
@export_range(0.0, 1.5, 0.05) var metal_shine: float = 1.0
## Brightness of the energy in the barrel.
@export_range(0.0, 4.0, 0.05) var energy: float = 1.15
## Brightness of the crystals in the drum.
@export_range(0.0, 3.0, 0.05) var crystals: float = 0.75
@export_group("Hands")
## Where the right wrist is.
@export var wrist: Vector3 = Vector3(0.035, -0.003, 0.083)
## How far the right hand points down along the grip, in degrees.
@export_range(0.0, 45.0, 1.0) var hand_tilt: float = 25.0


func _ready() -> void:
	var body := model.instantiate() as Node3D
	body.scale = Vector3.ONE * size
	add_child(body)
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			part.set_surface_override_material(surface, _look(part.mesh.surface_get_material(surface).resource_name))


func _look(part: String) -> Material:
	match part:
		"GamePhase":
			return PaintKit.bare_material(ENERGY, {&"noise": PaintKit.NOISE, &"power": energy})
		"GameGem":
			return PaintKit.bare_material(GEM, {&"power": crystals})
		"GameGlow":
			return PaintKit.bare_material(GEM, {&"power": 1.0, &"clear": 0.0})
		"GameGlass":
			return PaintKit.bare_material(GLASS)
	return PaintKit.material(GUN, {
		&"picture_brightness": brightness, &"picture_lift": 0.9, &"hatch_amount": 0.0, &"metal_shine": metal_shine, &"cel": 1.0,
		&"vividness": 1.1 if part == "GameStrip" else vividness, &"shadow_hue": Color(0.86, 0.82, 0.86), &"shadow_light": 0.42, &"shadow_richness": 0.35, &"rim_amount": 0.7,
		&"hangs": 1.0 if part == "GameStrip" else 0.0})
