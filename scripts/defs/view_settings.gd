class_name ViewSettings
extends RefCounted
## Player-adjustable presentation state: whether the block-verdict overlay is drawn.

## Value the overlay takes at the start of every floor.
var overlay_default: bool = true
var overlay_on: bool = true


func toggle_overlay() -> void:
	overlay_on = not overlay_on


func reset_overlay() -> void:
	overlay_on = overlay_default
