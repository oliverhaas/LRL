class_name Settings
## What the player chose in the menu, kept in `user://settings.cfg`. Headless runs and screenshot runs
## neither read nor write it, so they always look the same.

static var path := "user://settings.cfg"
static var _file: ConfigFile


static func kept() -> bool:
	return DisplayServer.get_name() != "headless" and not Args.has("shots")


static func value(key: String, default: Variant) -> Variant:
	return _open().get_value("game", key, default)


static func store(key: String, to: Variant) -> void:
	_open().set_value("game", key, to)
	if kept():
		_file.save(path)


static func _open() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		if kept():
			_file.load(path)  # a missing file leaves it empty
	return _file
