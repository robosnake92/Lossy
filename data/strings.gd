class_name Strings
extends RefCounted
## Player-facing text.

const TITLE := "LOSSY"

const FLOOR_NAMES := {
	"floor_00_test": "Test Floor",
	"floor_01_lobby": "Lobby",
	"floor_02_corridor": "Corridor",
	"floor_03_mosaic": "Mosaic",
	"floor_04_archive": "Archive",
	"floor_05_server": "Server Room",
	"floor_06_twin_feeds": "Twin Feeds",
	"floor_07_vault": "Vault",
	"floor_08_uplink": "Uplink",
}

const SIGNAL_SENT := "SENT"
const SIGNAL_QUIET := "QUIET"
const ALARM_LABEL := "ALARM"
const HINT_CONTROLS := "[Tab] overlay   [E] hide   [R] restart"
const HINT_DEFAULT := "The monitors on the right are what the guards see."


static func hints_for(_floor_id: String) -> PackedStringArray:
	return PackedStringArray([HINT_DEFAULT])


static func floor_name(floor_id: String) -> String:
	return FLOOR_NAMES.get(floor_id, floor_id)


static func camera_label(camera_id: String, quality: int, diagnostic: bool) -> String:
	var tag := camera_id.trim_prefix("cam_").to_upper()
	return "CAM-%s %s" % [tag, "DIAG" if diagnostic else "Q%d" % quality]
