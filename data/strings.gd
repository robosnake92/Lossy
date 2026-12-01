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
const FAIL_ALARM := "SIGNAL LOCKED"
const FAIL_CAUGHT := "INTERCEPTED"
const FAIL_ALARM_DETAIL := "The alarm filled. The block that gave you away is outlined."
const FAIL_CAUGHT_DETAIL := "A guard reached you."
const FAIL_NO_FEED := "No camera had you in frame."
const RESULT_CLEARED := "FLOOR CLEARED"
const RESULT_TIME := "Time %s"
const RESULT_PEAK := "Peak alarm %d"
const UI_NEXT := "Next floor"
const UI_RETRY := "Retry"
const UI_FLOOR_SELECT := "Floor select"
const UI_RESUME := "Resume"
const UI_RESTART := "Restart"
const UI_SETTINGS := "Settings"
const UI_QUIT_TO_TITLE := "Quit to title"
const UI_BACK := "Back"
const UI_PAUSED := "PAUSED"
const UI_OVERLAY_DEFAULT := "Overlay on at floor start"
const UI_VOLUME := "Master volume"
const UI_FULLSCREEN := "Fullscreen"
const UI_START := "Start"
const UI_CONTINUE := "Continue"
const UI_QUIT := "Quit"
const UI_TITLE_SCREEN := "Title"
const UI_SELECT_HEADING := "FLOOR SELECT"
const UI_SETTINGS_HEADING := "SETTINGS"
const UI_LOCKED := "locked"
const UI_CLEARED_MARK := "cleared"
const END_CARD_HEADING := "BUILDING CLEARED"
const END_CARD_LINES: Array[String] = [
	"The uplink is down. Every feed went quiet.",
	"You were never in the picture.",
]

const HINTS := {
	"floor_01_lobby": [
		"The monitor on the right is what the guards see.",
		"Hold Shift to crouch. On the grey rug, you vanish from the feed.",
	],
	"floor_02_corridor": [
		"Red looks like you. The camera disagrees.",
		"Match how bright you are, not your colour.",
	],
	"floor_03_mosaic": [
		"Each square on the floor is one block the camera sends.",
		"Split yourself across the lines. Small pieces get thrown away.",
	],
	"floor_04_archive": [
		"Seen? A guard comes to check the block that gave you away.",
		"Press E next to a locker to hide. Guards can't find you inside.",
	],
	"floor_05_server": [
		"Hold E at a junction box to drop its camera's quality.",
		"While you work, the camera sees in full detail.",
	],
	"floor_06_twin_feeds": [
		"Two feeds, two verdicts. You need to vanish from both.",
		"A cheap camera can catch what a good one smooths over.",
	],
	"floor_07_vault": [
		"Everything you know, all at once.",
		"Red is still a trap.",
	],
	"floor_08_uplink": [
		"The uplink camera is the best in the building.",
		"Make it worse.",
	],
}


static func hints_for(floor_id: String) -> PackedStringArray:
	if HINTS.has(floor_id):
		return PackedStringArray(HINTS[floor_id])
	return PackedStringArray([HINT_DEFAULT])


static func floor_name(floor_id: String) -> String:
	return FLOOR_NAMES.get(floor_id, floor_id)


static func camera_label(camera_id: String, quality: int, diagnostic: bool) -> String:
	var tag := camera_id.trim_prefix("cam_").to_upper()
	return "CAM-%s %s" % [tag, "DIAG" if diagnostic else "Q%d" % quality]
