class_name FloorSim
extends RefCounted
## The whole game state of one floor and its fixed-step update. Node-free and
## deterministic: the same floor, balance and input sequence give the same state.

enum Outcome { RUNNING, CLEARED, FAILED_ALARM, FAILED_CAUGHT }

const DT := 1.0 / 60.0

var def: FloorDef
var grid: FloorGrid
var balance: Balance
var tick: int = 0
var outcome: Outcome = Outcome.RUNNING
## Player centre in world px.
var pos: Vector2 = Vector2.ZERO
var crouched: bool = false


func _init(floor_def: FloorDef, floor_balance: Balance) -> void:
	def = floor_def
	balance = floor_balance
	grid = FloorGrid.from_def(def)
	pos = FloorGrid.tile_center(grid.spawn_tile)


func time_seconds() -> float:
	return tick * DT


## Half the side length of the player's body in its current posture.
func player_half() -> float:
	return (balance.player_size_crouch if crouched else balance.player_size_stand) * 0.5


func step(input: SimInput) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	if outcome != Outcome.RUNNING:
		return events
	_update_posture(input.crouch)
	_move(input.move)
	tick += 1
	return events


func _update_posture(want_crouch: bool) -> void:
	if want_crouch:
		crouched = true
	elif crouched and not _overlaps_solid(pos, balance.player_size_stand * 0.5):
		crouched = false


func _move(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	var speed := balance.speed_crouch if crouched else balance.speed_stand
	var delta := direction * speed * DT
	var half := player_half()
	if delta.x != 0.0:
		pos.x = _slide_x(pos.x + delta.x, delta.x, half)
	if delta.y != 0.0:
		pos.y = _slide_y(pos.y + delta.y, delta.y, half)


## Resolves a move along x. The body is flush against a wall when it stops.
func _slide_x(new_x: float, dx: float, half: float) -> float:
	if not _overlaps_solid(Vector2(new_x, pos.y), half):
		return new_x
	var tile := float(FloorGrid.TILE)
	if dx > 0.0:
		return ceilf((pos.x + half) / tile) * tile - half
	return floorf((pos.x - half) / tile) * tile + half


func _slide_y(new_y: float, dy: float, half: float) -> float:
	if not _overlaps_solid(Vector2(pos.x, new_y), half):
		return new_y
	var tile := float(FloorGrid.TILE)
	if dy > 0.0:
		return ceilf((pos.y + half) / tile) * tile - half
	return floorf((pos.y - half) / tile) * tile + half


## True when the square of half-size `half` around `center` overlaps a solid tile.
func _overlaps_solid(center: Vector2, half: float) -> bool:
	var tile := float(FloorGrid.TILE)
	var tx0 := floori((center.x - half) / tile)
	var tx1 := ceili((center.x + half) / tile) - 1
	var ty0 := floori((center.y - half) / tile)
	var ty1 := ceili((center.y + half) / tile) - 1
	for ty in range(ty0, ty1 + 1):
		for tx in range(tx0, tx1 + 1):
			if grid.is_solid(tx, ty):
				return true
	return false
