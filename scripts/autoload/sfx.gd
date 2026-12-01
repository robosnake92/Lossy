extends Node
## Plays the generated sounds: the music drone, the floor hum, cues from sim events and
## menu feedback. Audio never carries information the screen does not.

const MIXER_DRAIN_MS := 100
const AUDIO_DIR := "res://assets/audio/"
const LOOPING := ["sfx_hum", "sfx_sabotage_loop", "mus_drone"]
const SOUND_IDS: Array[String] = [
	"sfx_hum", "sfx_seen_tick", "sfx_glitch", "sfx_alarm_fail", "sfx_caught",
	"sfx_sabotage_loop", "sfx_sabotage_done", "sfx_hide", "sfx_clear",
	"sfx_ui_move", "sfx_ui_select", "mus_drone",
]

var _players: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in SOUND_IDS:
		var player := AudioStreamPlayer.new()
		var stream: AudioStreamWAV = load("%s%s.wav" % [AUDIO_DIR, id])
		if LOOPING.has(id):
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = stream.data.size() / 2
		player.stream = stream
		player.bus = &"Music" if id.begins_with("mus_") else &"SFX"
		add_child(player)
		_players[id] = player
	play("mus_drone")


## Stops every player and gives the mixer a moment to drop its playbacks, so the engine
## exits without reporting leaked audio resources.
func _exit_tree() -> void:
	for id in _players:
		(_players[id] as AudioStreamPlayer).stop()
	OS.delay_msec(MIXER_DRAIN_MS)
	for id in _players:
		(_players[id] as AudioStreamPlayer).free()
	_players.clear()


func play(id: String) -> void:
	(_players[id] as AudioStreamPlayer).play()


func stop(id: String) -> void:
	(_players[id] as AudioStreamPlayer).stop()


func is_playing(id: String) -> bool:
	return (_players[id] as AudioStreamPlayer).playing


func floor_started() -> void:
	play("sfx_hum")


func pause_floor_loops() -> void:
	stop("sfx_hum")
	stop("sfx_sabotage_loop")


func floor_ended() -> void:
	stop("sfx_hum")
	stop("sfx_sabotage_loop")


func ui_move() -> void:
	play("sfx_ui_move")


func ui_select() -> void:
	play("sfx_ui_select")


## Cues for one sim step's events. Call it every step, including steps with no events.
func play_events(events: Array[SimEvent]) -> void:
	var sabotaging := false
	for event in events:
		match event.type:
			SimEvent.Type.SEEN_TICK:
				play("sfx_seen_tick")
			SimEvent.Type.ALERT:
				play("sfx_glitch")
			SimEvent.Type.SABOTAGE_PROGRESS:
				sabotaging = true
			SimEvent.Type.SABOTAGE_DONE:
				play("sfx_sabotage_done")
			SimEvent.Type.HIDE, SimEvent.Type.UNHIDE:
				play("sfx_hide")
			SimEvent.Type.CLEARED:
				play("sfx_clear")
			SimEvent.Type.FAILED:
				play("sfx_caught" if event.reason == "caught" else "sfx_alarm_fail")
	if sabotaging and not is_playing("sfx_sabotage_loop"):
		play("sfx_sabotage_loop")
	elif not sabotaging and is_playing("sfx_sabotage_loop"):
		stop("sfx_sabotage_loop")
