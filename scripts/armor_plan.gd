class_name ArmorPlan
extends Resource
## What SuitUp must know about a suit of armor whose plates can fly: its groups of plates, numbered as in the armor's second
## UV layer. Written by art/characters/yuna/battle/game_rig.py.

## Every group. Number 0 is the body underneath, which never flies.
@export var titles: PackedStringArray
## The bone each group follows most, and its middle on the resting mesh.
@export var bones: PackedStringArray
@export var middles: PackedVector3Array
## Moves the sword, as modeled in the hand, to where it sits in its scabbard on the resting body.
@export var sheathed: Transform3D
