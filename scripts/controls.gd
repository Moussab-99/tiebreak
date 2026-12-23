extends RefCounted
## Key bindings. Keys are bound by position, and labels show what is printed on
## the player's own keyboard, so AZERTY and QWERTZ layouts read correctly.

const KEYS := {
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "sprint": [KEY_SHIFT],
	"flat": [KEY_J], "topspin": [KEY_K], "slice": [KEY_L], "lob": [KEY_I], "drop": [KEY_U],
	"next_lesson": [KEY_N], "slow_motion": [KEY_T], "help": [KEY_H], "camera": [KEY_C],
}
const PADS := {
	"flat": JOY_BUTTON_A, "topspin": JOY_BUTTON_B, "slice": JOY_BUTTON_X, "lob": JOY_BUTTON_Y,
	"drop": JOY_BUTTON_RIGHT_SHOULDER, "sprint": JOY_BUTTON_LEFT_SHOULDER,
	"next_lesson": JOY_BUTTON_BACK,
}
const STICKS := {
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
}


static func bind() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		for code in KEYS[action]:
			var press := InputEventKey.new()
			press.physical_keycode = code
			InputMap.action_add_event(action, press)
		if PADS.has(action):
			var pad := InputEventJoypadButton.new()
			pad.button_index = PADS[action]
			InputMap.action_add_event(action, pad)
		if STICKS.has(action):
			var axis := InputEventJoypadMotion.new()
			axis.axis = STICKS[action][0]
			axis.axis_value = STICKS[action][1]
			InputMap.action_add_event(action, axis)


static func label(action: String) -> String:
	var code: Key = KEYS[action][0]
	if DisplayServer.get_name() != "headless":
		var shown := DisplayServer.keyboard_get_label_from_physical(code)
		if shown != KEY_NONE:
			code = shown
	return OS.get_keycode_string(code)


static func move_keys() -> String:
	return label("up") + label("left") + label("down") + label("right")


static func rally_keys() -> Array:
	return [[label("flat"), "Flat"], [label("topspin"), "Topspin"], [label("slice"), "Slice"],
			[label("lob"), "Lob"], [label("drop"), "Drop shot"]]


static func serve_keys() -> Array:
	return [[label("flat"), "Flat serve"], [label("slice"), "Slice serve"],
			[label("topspin"), "Kick serve"], [label("drop"), "Underarm"]]
