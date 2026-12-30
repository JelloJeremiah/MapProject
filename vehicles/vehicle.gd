class_name Vehicle
extends CharacterBody3D
## Anything a player can ride or sail. It joins the group "interactable", reads its rider's wishes from [Player] and
## never the keyboard, and moves them along until it lets them go.

var rider: Player
var forward_speed: float = 0.0
var is_grounded: bool = true
## The part that leans and bobs. The rider sits in this frame.
var frame := Node3D.new()


## Its greatest speed, in metres per second. The view widens toward it.
func fastest() -> float:
	return 10.0


## What the screen offers when somebody stands beside it.
func prompt_for(_who: Player) -> String:
	return ""


func interact(_who: Player) -> void:
	pass


## Gives the rider's model its pose. Called again if they change who they look like.
func seat_rider() -> void:
	pass


## Lets go of the rider at once, for example when the map changes.
func release_rider() -> void:
	pass
