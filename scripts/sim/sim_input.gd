class_name SimInput
extends RefCounted
## One tick of player intent. Keyboards, gamepads and bots all produce this.

var move: Vector2 = Vector2.ZERO
var crouch: bool = false
var interact_held: bool = false
var interact_pressed: bool = false
var restart: bool = false
