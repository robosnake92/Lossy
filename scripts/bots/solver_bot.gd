class_name SolverBot
extends RefCounted
## Plays a floor's authored `solver_route` through the same SimInput a keyboard produces.
##
## Ops: move {to: [x, y] tile units, crouch}, wait {s}, wait_alarm_below {v},
## sabotage {jbox}, hide, unhide, wait_guard_away {guard, tiles}.

var _route: Array[Dictionary]
var _index: int = 0
var _op_ticks: int = 0
var _crouch: bool = false


func _init(route: Array[Dictionary]) -> void:
	_route = route


func finished() -> bool:
	return _index >= _route.size()


func next_input(sim: FloorSim) -> SimInput:
	var input := SimInput.new()
	if finished():
		input.crouch = _crouch
		return input
	var op := _route[_index]
	var done := false
	if op.has("crouch"):
		_crouch = bool(op["crouch"])
	input.crouch = _crouch
	match String(op["op"]):
		"move":
			done = _move(op, sim, input)
		"wait":
			done = _op_ticks >= roundi(float(op["s"]) * 60.0)
		"wait_alarm_below":
			done = sim.alarm < float(op["v"])
		"sabotage":
			done = _sabotage(op, sim, input)
		"hide":
			done = sim.hidden
			input.interact_pressed = not done
		"unhide":
			done = not sim.hidden
			input.interact_pressed = not done
		"wait_guard_away":
			done = _guard_away(op, sim)
	_op_ticks += 1
	if done:
		_index += 1
		_op_ticks = 0
	return input


func _move(op: Dictionary, sim: FloorSim, input: SimInput) -> bool:
	var to: Array = op["to"]
	var target := Vector2(float(to[0]), float(to[1])) * FloorGrid.TILE
	var gap := target - sim.pos
	var speed := sim.balance.speed_crouch if sim.crouched else sim.balance.speed_stand
	var reach := speed * FloorSim.DT
	if gap.length() <= 0.001:
		return true
	input.move = gap / reach if gap.length() < reach else gap.normalized()
	return false


func _sabotage(op: Dictionary, sim: FloorSim, input: SimInput) -> bool:
	for i in sim.def.junctions.size():
		if sim.def.junctions[i].id == String(op["jbox"]):
			input.interact_held = not sim.junction_spent[i]
			return sim.junction_spent[i]
	return true


func _guard_away(op: Dictionary, sim: FloorSim) -> bool:
	for guard in sim.guards:
		if guard.id == String(op["guard"]):
			var far := guard.pos.distance_to(sim.pos) > float(op["tiles"]) * FloorGrid.TILE
			return guard.mode == GuardSim.Mode.PATROL and far
	return true
