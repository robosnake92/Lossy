class_name SimEvent
extends RefCounted
## A record emitted by FloorSim.step() for views, audio and tests.

enum Type {
	SEEN_TICK, ALERT, SABOTAGE_PROGRESS, SABOTAGE_DONE, HIDE, UNHIDE,
	GUARD_RESPOND, CLEARED, FAILED,
}

var type: Type = Type.SEEN_TICK
var camera_id: String = ""
var point: Vector2 = Vector2.ZERO
var reason: String = ""
var block_rect: Rect2i = Rect2i()
var jbox_id: String = ""
var guard_id: String = ""
var value: float = 0.0
## FAILED: the strongest camera's last frame and the block that gave the player away.
var block: Vector2i = Vector2i(-1, -1)
var frame_rgb: PackedByteArray = PackedByteArray()
var frame_size: Vector2i = Vector2i.ZERO
