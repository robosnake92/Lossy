class_name FloorDef
extends RefCounted
## A parsed floor file. `errors` holds every validation problem found while loading.

var id: String = ""
var rows: PackedStringArray = PackedStringArray()
var width: int = 0
var height: int = 0
var spawn_surface: String = ""
var cameras: Array[CameraDef] = []
var junctions: Array[JunctionDef] = []
var guards: Array[GuardDef] = []
var solver_route: Array[Dictionary] = []
var errors: PackedStringArray = PackedStringArray()


func camera_by_id(camera_id: String) -> CameraDef:
	for camera in cameras:
		if camera.id == camera_id:
			return camera
	return null


class CameraDef extends RefCounted:
	var id: String = ""
	## Tile units: x and y are multiples of 0.5, w and h are even.
	var rect: Rect2 = Rect2()
	var quality: int = 50


class JunctionDef extends RefCounted:
	var id: String = ""
	var tile: Vector2i = Vector2i.ZERO
	var camera: String = ""


class GuardDef extends RefCounted:
	var id: String = ""
	var waypoints: Array[Vector2i] = []
