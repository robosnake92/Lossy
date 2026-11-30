class_name CliArgs
extends RefCounted
## Parses user command-line arguments (after `--`) into a dictionary:
## `--key value` maps key to value, a bare `--flag` maps flag to true.


static func parse(raw: PackedStringArray = OS.get_cmdline_user_args()) -> Dictionary:
	var parsed: Dictionary = {}
	var i := 0
	while i < raw.size():
		var arg := raw[i]
		if arg.begins_with("--"):
			var key := arg.trim_prefix("--")
			if i + 1 < raw.size() and not raw[i + 1].begins_with("--"):
				parsed[key] = raw[i + 1]
				i += 1
			else:
				parsed[key] = true
		i += 1
	return parsed
