class_name Hud
extends Node2D
## Alarm bar, floor name, timer and the hint strip. Reads sim state only.

const BACKGROUND := Color8(14, 16, 22)
const PANEL := Color8(36, 40, 52)
const TEXT := Color8(220, 224, 232)
const DIM_TEXT := Color8(130, 136, 150)
const ALARM_FILL := Color8(230, 60, 60)
const ALARM_HIGH := Color8(255, 90, 90)
const ALARM_HIGH_FROM := 75.0
const ALARM_PULSE_TICKS := 30
const ALARM_PULSE_DIM := Color8(190, 40, 40)
const BAR_RECT := Rect2(120, 22, 440, 20)
const HINT_RECT := Rect2(0, 600, 800, 120)

var _sim: FloorSim
var _mono: Font = load("res://assets/fonts/SpaceMono-Regular.ttf")
var _retro: Font = load("res://assets/fonts/VT323-Regular.ttf")
var _hints: PackedStringArray = PackedStringArray()


func setup(sim: FloorSim, hints: PackedStringArray) -> void:
	_sim = sim
	_hints = hints


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), BACKGROUND)
	draw_rect(Rect2(0, 0, 1280, 64), PANEL)
	if _sim == null:
		return
	_draw_alarm()
	draw_string(_mono, Vector2(600, 38), Strings.floor_name(_sim.def.id), HORIZONTAL_ALIGNMENT_LEFT, 380, 20, TEXT)
	var seconds := int(_sim.time_seconds())
	draw_string(_mono, Vector2(1050, 38), "time %02d:%02d" % [seconds / 60, seconds % 60],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TEXT)
	_draw_hints()


func _draw_alarm() -> void:
	draw_string(_retro, Vector2(24, 40), Strings.ALARM_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, TEXT)
	draw_rect(BAR_RECT, BACKGROUND)
	var fraction := clampf(_sim.alarm / _sim.balance.alarm_max, 0.0, 1.0)
	var color := ALARM_FILL
	if _sim.alarm > ALARM_HIGH_FROM:
		var phase := float(_sim.tick % ALARM_PULSE_TICKS) / ALARM_PULSE_TICKS
		color = ALARM_PULSE_DIM.lerp(ALARM_HIGH, 0.5 + 0.5 * sin(phase * TAU))
	draw_rect(Rect2(BAR_RECT.position, Vector2(BAR_RECT.size.x * fraction, BAR_RECT.size.y)), color)
	draw_rect(BAR_RECT, DIM_TEXT, false, 1.0)


func _draw_hints() -> void:
	var y := HINT_RECT.position.y + 24.0
	for line in _hints:
		draw_string(_mono, Vector2(16, y), line, HORIZONTAL_ALIGNMENT_LEFT, 768, 16, TEXT)
		y += 24.0
	draw_string(_mono, Vector2(16, HINT_RECT.end.y - 20.0), Strings.HINT_CONTROLS,
			HORIZONTAL_ALIGNMENT_LEFT, 768, 16, DIM_TEXT)
