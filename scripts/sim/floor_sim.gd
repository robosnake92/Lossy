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
## A hidden player is not part of any camera frame.
var hidden: bool = false
## Tile of the locker the player is in while hidden.
var locker_tile: Vector2i = Vector2i.ZERO
var feeds: Array[CodecFeed] = []
var guards: Array[GuardSim] = []
## Per junction in `def.junctions`: true once its box has been used up.
var junction_spent: Array[bool] = []
var alarm: float = 0.0
var peak_alarm: float = 0.0
## Number of detection passes run so far; views refresh when it changes.
var detections: int = 0
## The FAILED event once the floor has been lost, for result screens.
var failure: SimEvent = null

var _seen_ticks: PackedInt32Array = PackedInt32Array()
var _since_alert_ticks: PackedInt32Array = PackedInt32Array()
var _unseen_ticks: int = 1 << 30
var _entry_tile: Vector2i = Vector2i.ZERO
var _exit_requested: bool = false
var _sabotage_junction: int = -1
var _sabotage_ticks: int = 0


func _init(floor_def: FloorDef, floor_balance: Balance) -> void:
	def = floor_def
	balance = floor_balance
	grid = FloorGrid.from_def(def)
	pos = FloorGrid.tile_center(grid.spawn_tile)
	for camera in def.cameras:
		feeds.append(CodecFeed.new(camera, grid, balance))
	for guard in def.guards:
		guards.append(GuardSim.new(guard, grid, balance))
	junction_spent.resize(def.junctions.size())
	junction_spent.fill(false)
	_seen_ticks.resize(feeds.size())
	_since_alert_ticks.resize(feeds.size())


func time_seconds() -> float:
	return tick * DT


## Half the side length of the player's body in its current posture.
func player_half() -> float:
	return (balance.player_size_crouch if crouched else balance.player_size_stand) * 0.5


func step(input: SimInput) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	if outcome != Outcome.RUNNING:
		return events
	var hide_changed := _update_hiding(input, events)
	if not hidden:
		_update_posture(input.crouch)
		_move(input.move)
	var feed_changed := _update_sabotage(input, events)
	for guard in guards:
		guard.step()
	if hide_changed or feed_changed or tick % _detect_period() == 0:
		_detect(events)
	var before := events.size()
	_update_alarm(events)
	for i in range(before, events.size()):
		if events[i].type == SimEvent.Type.ALERT:
			_dispatch_alert(events[i], events)
	_update_flow(events)
	tick += 1
	return events


## Enters or leaves a locker on an interact press. Returns true when the hidden state changed.
## Leaving waits while a guard stands on the entry tile; the request stays live until then.
func _update_hiding(input: SimInput, events: Array[SimEvent]) -> bool:
	var event := SimEvent.new()
	if hidden:
		if input.interact_pressed:
			_exit_requested = true
		if not _exit_requested or _guard_overlaps(FloorGrid.tile_center(_entry_tile), player_half()):
			return false
		_exit_requested = false
		hidden = false
		pos = FloorGrid.tile_center(_entry_tile)
		event.type = SimEvent.Type.UNHIDE
	else:
		if not input.interact_pressed or _prop_in_range(FloorGrid.Prop.JUNCTION).x >= 0:
			return false
		var tile := _prop_in_range(FloorGrid.Prop.LOCKER)
		if tile.x < 0:
			return false
		_entry_tile = Vector2i(floori(pos.x / FloorGrid.TILE), floori(pos.y / FloorGrid.TILE))
		locker_tile = tile
		hidden = true
		_exit_requested = false
		pos = FloorGrid.tile_center(tile)
		event.type = SimEvent.Type.HIDE
	event.point = pos
	events.append(event)
	return true


func _guard_overlaps(center: Vector2, half: float) -> bool:
	for guard in guards:
		if guard.overlaps(center, half):
			return true
	return false


## Nearest prop tile of `kind` whose edge is within interact_range of the player's body,
## or (-1, -1). A spent junction box is not interactive.
func _prop_in_range(kind: int) -> Vector2i:
	var tile := float(FloorGrid.TILE)
	var half := player_half()
	var reach := half + balance.interact_range
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for ty in range(floori((pos.y - reach) / tile), floori((pos.y + reach) / tile) + 1):
		for tx in range(floori((pos.x - reach) / tile), floori((pos.x + reach) / tile) + 1):
			if not grid.in_bounds(tx, ty) or grid.prop_at(tx, ty) != kind:
				continue
			if kind == FloorGrid.Prop.JUNCTION and grid.spent.has(Vector2i(tx, ty)):
				continue
			var gap_x := maxf(maxf(tx * tile - (pos.x + half), (pos.x - half) - (tx + 1) * tile), 0.0)
			var gap_y := maxf(maxf(ty * tile - (pos.y + half), (pos.y - half) - (ty + 1) * tile), 0.0)
			if gap_x > balance.interact_range or gap_y > balance.interact_range:
				continue
			var distance := pos.distance_to(FloorGrid.tile_center(Vector2i(tx, ty)))
			if distance < best_distance:
				best_distance = distance
				best = Vector2i(tx, ty)
	return best


func _detect_period() -> int:
	return maxi(1, roundi(60.0 / balance.detect_hz))


func _ticks(seconds: float) -> int:
	return roundi(seconds * 60.0)


func seeing_count() -> int:
	var count := 0
	for feed in feeds:
		if feed.signal_value >= feed.threshold():
			count += 1
	return count


func is_seen_by(feed: CodecFeed) -> bool:
	return feed.signal_value >= feed.threshold()


## Runs every camera's codec on the current frame and records who sees the player.
func _detect(events: Array[SimEvent]) -> void:
	detections += 1
	var rect := Rasterizer.square_raster_rect(pos, player_half(), balance.raster_scale)
	for i in feeds.size():
		var feed := feeds[i]
		feed.update(rect, not hidden)
		if is_seen_by(feed):
			var event := SimEvent.new()
			event.type = SimEvent.Type.SEEN_TICK
			event.camera_id = feed.id
			event.value = feed.signal_value
			events.append(event)
		else:
			_seen_ticks[i] = 0


func _update_alarm(events: Array[SimEvent]) -> void:
	var seeing := 0
	for i in feeds.size():
		if is_seen_by(feeds[i]):
			seeing += 1
			_seen_ticks[i] += 1
			_since_alert_ticks[i] += 1
			if _seen_ticks[i] == _ticks(balance.alert_after) \
					or (_seen_ticks[i] > _ticks(balance.alert_after)
					and _since_alert_ticks[i] >= _ticks(balance.alert_repeat)):
				_since_alert_ticks[i] = 0
				events.append(_alert_event(feeds[i]))
		else:
			_since_alert_ticks[i] = 0
	if seeing > 0:
		_unseen_ticks = 0
		alarm += balance.alarm_fill * seeing * DT
	else:
		_unseen_ticks += 1
		if _unseen_ticks > _ticks(balance.alarm_drain_delay):
			alarm = maxf(0.0, alarm - balance.alarm_drain * DT)
	peak_alarm = maxf(peak_alarm, alarm)
	if alarm >= balance.alarm_max:
		alarm = balance.alarm_max
		outcome = Outcome.FAILED_ALARM
		events.append(_failed_event("alarm", _strongest_feed()))


func _alert_event(feed: CodecFeed) -> SimEvent:
	var event := SimEvent.new()
	event.type = SimEvent.Type.ALERT
	event.camera_id = feed.id
	event.point = block_center(feed, feed.max_block)
	event.block_rect = block_world_rect(feed, feed.max_block)
	return event


func _failed_event(reason: String, feed: CodecFeed) -> SimEvent:
	var event := SimEvent.new()
	event.type = SimEvent.Type.FAILED
	event.reason = reason
	if feed != null:
		event.camera_id = feed.id
		event.frame_rgb = feed.display_rgb.duplicate()
		event.frame_size = Vector2i(feed.width, feed.height)
		if feed.max_block.x >= 0:
			event.block = feed.max_block
			event.block_rect = block_world_rect(feed, feed.max_block)
	failure = event
	return event


## The camera with the highest signal, or null when none is above zero.
func _strongest_feed() -> CodecFeed:
	var best: CodecFeed = null
	for feed in feeds:
		if feed.signal_value > 0.0 and (best == null or feed.signal_value > best.signal_value):
			best = feed
	return best


## World-pixel rectangle of a camera-local luma block.
func block_world_rect(feed: CodecFeed, block: Vector2i) -> Rect2i:
	var s := balance.raster_scale
	return Rect2i((feed.origin.x + block.x * 8) * s, (feed.origin.y + block.y * 8) * s, 8 * s, 8 * s)


func block_center(feed: CodecFeed, block: Vector2i) -> Vector2:
	return Vector2(block_world_rect(feed, block).get_center())


## Holding interact beside an unspent junction box sabotages it. Returns true when a
## camera's codec was rebuilt, so the caller must run a detection pass this tick.
func _update_sabotage(input: SimInput, events: Array[SimEvent]) -> bool:
	var target := -1
	if input.interact_held and not hidden:
		target = _junction_index(_prop_in_range(FloorGrid.Prop.JUNCTION))
	var rebuilt := false
	if target != _sabotage_junction:
		if _sabotage_junction >= 0:
			var previous := _feed_by_id(def.junctions[_sabotage_junction].camera)
			previous.rebuild_background(previous.base_quality)
		if target >= 0:
			_feed_by_id(def.junctions[target].camera).rebuild_background(balance.quality_diagnostic)
		_sabotage_junction = target
		_sabotage_ticks = 0
		rebuilt = true
	if target < 0:
		return rebuilt
	_sabotage_ticks += 1
	var progress := SimEvent.new()
	progress.type = SimEvent.Type.SABOTAGE_PROGRESS
	progress.jbox_id = def.junctions[target].id
	progress.value = sabotage_fraction()
	events.append(progress)
	if _sabotage_ticks >= _ticks(balance.sabotage_time):
		events.append(_complete_sabotage(target))
		rebuilt = true
	return rebuilt


## Fraction (0-1) of the current sabotage hold, or 0 when none is in progress.
func sabotage_fraction() -> float:
	if _sabotage_junction < 0:
		return 0.0
	return minf(float(_sabotage_ticks) / _ticks(balance.sabotage_time), 1.0)


## Tile of the junction box being worked on, or (-1, -1).
func sabotage_tile() -> Vector2i:
	if _sabotage_junction < 0:
		return Vector2i(-1, -1)
	return def.junctions[_sabotage_junction].tile


func _complete_sabotage(index: int) -> SimEvent:
	var junction := def.junctions[index]
	var target := _feed_by_id(junction.camera)
	target.base_quality = maxi(target.base_quality - balance.sabotage_step, balance.quality_min)
	junction_spent[index] = true
	grid.spent[junction.tile] = true
	var tile_raster := Rect2i(junction.tile * FloorGrid.RASTER_PER_TILE, Vector2i.ONE * FloorGrid.RASTER_PER_TILE)
	for feed in feeds:
		if feed == target:
			feed.rebuild_background(feed.base_quality)
		elif tile_raster.intersects(Rect2i(feed.origin, Vector2i(feed.width, feed.height))):
			feed.rebuild_background(feed.quality)
	_sabotage_junction = -1
	_sabotage_ticks = 0
	var event := SimEvent.new()
	event.type = SimEvent.Type.SABOTAGE_DONE
	event.jbox_id = junction.id
	event.camera_id = junction.camera
	event.value = target.base_quality
	return event


func _junction_index(tile: Vector2i) -> int:
	if tile.x < 0:
		return -1
	for i in def.junctions.size():
		if def.junctions[i].tile == tile:
			return i
	return -1


func _feed_by_id(camera_id: String) -> CodecFeed:
	for feed in feeds:
		if feed.id == camera_id:
			return feed
	return null


## Sends one guard to an alert: the guard already responding if there is one, otherwise
## the nearest by tile path.
func _dispatch_alert(alert: SimEvent, events: Array[SimEvent]) -> void:
	var target := Pathfinder.nearest_walkable(grid, alert.point)
	if target.x < 0:
		return
	var chosen: GuardSim = null
	var chosen_length := 1 << 30
	for pass_responding in [true, false]:
		for guard in guards:
			if guard.is_responding() != pass_responding:
				continue
			var length := guard.path_length_to(target)
			if length >= 0 and length < chosen_length:
				chosen = guard
				chosen_length = length
		if chosen != null:
			break
	if chosen == null or not chosen.respond_to(target):
		return
	var event := SimEvent.new()
	event.type = SimEvent.Type.GUARD_RESPOND
	event.guard_id = chosen.id
	event.camera_id = alert.camera_id
	event.point = alert.point
	events.append(event)


## Clears the floor on the exit tile; a guard touching an exposed player fails it.
func _update_flow(events: Array[SimEvent]) -> void:
	if outcome != Outcome.RUNNING or hidden:
		return
	if Vector2i(floori(pos.x / FloorGrid.TILE), floori(pos.y / FloorGrid.TILE)) == grid.exit_tile:
		outcome = Outcome.CLEARED
		var cleared := SimEvent.new()
		cleared.type = SimEvent.Type.CLEARED
		cleared.value = time_seconds()
		events.append(cleared)
		return
	for guard in guards:
		if guard.overlaps(pos, player_half()):
			outcome = Outcome.FAILED_CAUGHT
			var caught := _failed_event("caught", _strongest_feed())
			caught.guard_id = guard.id
			events.append(caught)
			return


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
