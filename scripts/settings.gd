extends RefCounted
## Choices that are remembered between sessions, in user://settings.cfg.
## Test scripts run with the defaults and never touch the saved file.

const PATH := "user://settings.cfg"
const CAMERAS := ["Close", "Standard", "High"]

static var values := {
	"volume": 0.8, "crowd": 0.6, "camera": 1, "keys": true, "aim": true, "replays": true, "vibration": true, "quality": 0,
	"fullscreen": false, "played": false,
	"you": 0, "rival": 1, "level": 0, "court": 0, "length": 0, "help": true,
}


static func testing() -> bool:
	return Engine.get_main_loop().get_script() != null


static func restore() -> void:
	if testing():
		values.played = true
		return
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	for key in values:
		var saved: Variant = file.get_value("game", key, values[key])
		if typeof(saved) == typeof(values[key]):
			values[key] = saved


static func change(key: String, value: Variant) -> void:
	values[key] = value
	apply()
	store()


static func store() -> void:
	if testing():
		return
	var file := ConfigFile.new()
	for key in values:
		file.set_value("game", key, values[key])
	file.save(PATH)


static func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(values.volume, 0.0001)))
	if testing() or DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var now := DisplayServer.window_get_mode()
	if (now == DisplayServer.WINDOW_MODE_FULLSCREEN) != values.fullscreen:
		DisplayServer.window_set_mode(mode)
