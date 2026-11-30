extends Node
## Scene changes and the shared balance resource.

const BALANCE_PATH := "res://data/balance.tres"
const FLOOR_SCENE := "res://scenes/floor.tscn"
const DEFAULT_FLOOR := "floor_00_test"

var balance: Balance = load(BALANCE_PATH)
var current_floor_id: String = DEFAULT_FLOOR


func start_floor(floor_id: String) -> void:
	current_floor_id = floor_id
	get_tree().change_scene_to_file(FLOOR_SCENE)
