class_name Args
## Command-line options after `--`, e.g. `--mute --demo=punish --at=2,5`.

static var _parsed: Dictionary = {}
static var _done := false


static func get_all() -> Dictionary:
	if not _done:
		_done = true
		for a in OS.get_cmdline_user_args():
			if not a.begins_with("--"):
				continue
			var kv := a.substr(2).split("=", true, 1)
			_parsed[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return _parsed


static func has(key: String) -> bool:
	return get_all().has(key)


static func value(key: String, default := "") -> String:
	return get_all().get(key, default)
