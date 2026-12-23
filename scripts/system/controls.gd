extends RefCounted
## Key bindings. Keys are bound by position, and labels show what is printed on
## the player's own keyboard, so AZERTY and QWERTZ layouts read correctly.

const KEYS := {
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "sprint": [KEY_SHIFT],
	"flat": [KEY_J], "topspin": [KEY_K, KEY_SPACE], "slice": [KEY_L], "lob": [KEY_I], "drop": [KEY_U],
	"next_lesson": [KEY_N], "slow_motion": [KEY_T], "help": [KEY_H], "camera": [KEY_C],
}
const PADS := {
	"flat": JOY_BUTTON_A, "topspin": JOY_BUTTON_B, "slice": JOY_BUTTON_X, "lob": JOY_BUTTON_Y,
	"drop": JOY_BUTTON_RIGHT_SHOULDER, "sprint": JOY_BUTTON_LEFT_SHOULDER,
	"next_lesson": JOY_BUTTON_BACK, "slow_motion": JOY_BUTTON_LEFT_STICK, "camera": JOY_BUTTON_RIGHT_STICK,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"ui_accept": JOY_BUTTON_A,
}
## What is printed on the buttons. The four PlayStation shapes are drawn by the HUD.
const PAD_NAMES := {
	"ps": {JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
		JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_BACK: "Create", JOY_BUTTON_START: "Options",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3"},
	"xbox": {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS"},
}
const STICKS := {
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
	"sprint": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}
const ANY_DEVICE := -1

static var pad := ""         # "" for the keyboard, else "ps" or "xbox": whatever was used last
static var device := 0
static var changes := 0      # goes up when `pad` changes, so texts can be refreshed


## Which family of controller this is, from its maker or its name.
static func family(id: int) -> String:
	var title := Input.get_joy_name(id).to_lower()
	for word in ["ps5", "ps4", "dualsense", "dualshock", "sony", "playstation"]:
		if word in title:
			return "ps"
	return "ps" if int(Input.get_joy_info(id).get("vendor_id", 0)) == 0x054C else "xbox"


## Follows what the player is using. Returns true when that has changed.
static func notice(event: InputEvent) -> bool:
	var now := pad
	if event is InputEventKey and event.pressed:
		now = ""
	elif (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		device = event.device
		now = family(device)
	if now == pad:
		return false
	pad = now
	changes += 1
	return true


static func bind() -> void:
	var select := InputEventJoypadButton.new()  # Godot has no controller button for this by default
	select.button_index = PADS.ui_accept
	select.device = ANY_DEVICE
	InputMap.action_add_event("ui_accept", select)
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
			pad.device = ANY_DEVICE
			InputMap.action_add_event(action, pad)
		if STICKS.has(action):
			var axis := InputEventJoypadMotion.new()
			axis.axis = STICKS[action][0]
			axis.device = ANY_DEVICE
			axis.axis_value = STICKS[action][1]
			InputMap.action_add_event(action, axis)


static func label(action: String) -> String:
	if pad and PADS.has(action):
		return PAD_NAMES[pad][PADS[action]]
	var code: Key = KEYS[action][0]
	if DisplayServer.get_name() != "headless":
		var shown := DisplayServer.keyboard_get_label_from_physical(code)
		if shown != KEY_NONE:
			code = shown
	return OS.get_keycode_string(code)


static func move_keys() -> String:
	if pad:
		return "Left stick"
	return label("up") + label("left") + label("down") + label("right")


## Pairs of [action, what it does]. Use label() for the name of the key.
static func rally_keys() -> Array:
	return [["flat", "Flat"], ["topspin", "Topspin"], ["slice", "Slice"],
			["lob", "Lob"], ["drop", "Drop shot"]]


static func serve_keys() -> Array:
	return [["flat", "Flat serve"], ["slice", "Slice serve"],
			["topspin", "Kick serve"], ["drop", "Underarm"]]
