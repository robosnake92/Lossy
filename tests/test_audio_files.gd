extends "res://tests/test_case.gd"
## Reads the generated WAVs as bytes: format, peak, RMS targets and loop seams.

const DIR := "res://assets/audio/"
const RATE := 44100
const PEAK_CEILING_DB := -1.0
const RMS_TOLERANCE_DB := 4.0
const SEAM_LIMIT := 0.02
## RMS targets in dBFS from the art direction; sounds without one are checked for peak only.
const RMS_TARGETS := {
	"sfx_hum": -24.0, "sfx_seen_tick": -14.0, "sfx_glitch": -12.0, "sfx_alarm_fail": -10.0,
	"mus_drone": -22.0,
}
const CATALOG_IDS: Array[String] = [
	"sfx_hum", "sfx_seen_tick", "sfx_glitch", "sfx_alarm_fail", "sfx_caught",
	"sfx_sabotage_loop", "sfx_sabotage_done", "sfx_hide", "sfx_clear",
	"sfx_ui_move", "sfx_ui_select", "mus_drone",
]
const LOOPS := ["sfx_hum", "sfx_sabotage_loop", "mus_drone"]


func run() -> void:
	for id in CATALOG_IDS:
		_check_sound(id)


func _check_sound(id: String) -> void:
	var path := "%s%s.wav" % [DIR, id]
	check(FileAccess.file_exists(path), "%s exists" % path)
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44:
		check(false, "%s is too short to be a WAV" % id)
		return
	check_eq(bytes.slice(0, 4).get_string_from_ascii(), "RIFF", id + " has a RIFF header")
	check_eq(bytes.slice(8, 12).get_string_from_ascii(), "WAVE", id + " is a WAVE file")
	check_eq(bytes.decode_u16(20), 1, id + " is PCM")
	check_eq(bytes.decode_u16(22), 1, id + " is mono")
	check_eq(bytes.decode_u32(24), RATE, id + " is 44.1 kHz")
	check_eq(bytes.decode_u16(34), 16, id + " is 16-bit")
	var data_at := _data_offset(bytes)
	check(data_at > 0, id + " has a data chunk")
	if data_at < 0:
		return
	var count := (bytes.size() - data_at) / 2
	var peak := 0.0
	var energy := 0.0
	for i in count:
		var sample := bytes.decode_s16(data_at + i * 2) / 32768.0
		peak = maxf(peak, absf(sample))
		energy += sample * sample
	var peak_db := 20.0 * log(peak) / log(10.0)
	var rms_db := 10.0 * log(energy / count) / log(10.0)
	check(peak_db <= PEAK_CEILING_DB, "%s peaks at %.1f dBFS (limit %.1f)" % [id, peak_db, PEAK_CEILING_DB])
	if RMS_TARGETS.has(id):
		check_near(rms_db, RMS_TARGETS[id], RMS_TOLERANCE_DB, id + " RMS in dBFS")
	if LOOPS.has(id):
		var first := bytes.decode_s16(data_at) / 32768.0
		var last := bytes.decode_s16(data_at + (count - 1) * 2) / 32768.0
		check(absf(last - first) <= SEAM_LIMIT, "%s loop seam jumps %.4f (limit %.2f)" % [id, absf(last - first), SEAM_LIMIT])
	var seconds := float(count) / RATE
	check(seconds > 0.01, "%s lasts %.3f s" % [id, seconds])


## Byte offset of the first sample, or -1 when there is no data chunk.
func _data_offset(bytes: PackedByteArray) -> int:
	var at := 12
	while at + 8 <= bytes.size():
		var name := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		if name == "data":
			return at + 8
		at += 8 + size + (size % 2)
	return -1
