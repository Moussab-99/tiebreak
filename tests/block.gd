extends SceneTree
## Taps a shot key early instead of timing it: every ball should come back as a safe block.
## godot --headless --fixed-fps 120 --path . -s tests/block.gd

var main: Node
var held := 0
var waiting := false
var results := {}
var labels := {}
var clock := 0.0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _key(on: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = on
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _physics_process(delta: float) -> bool:
	clock += delta
	if not main.game:
		main.start_training({"you": 0, "court": 0, "lesson": 7, "help": true})
		main.game.near.released.connect(func(r: Dictionary) -> void: labels[r.label] = labels.get(r.label, 0) + 1)
		return false
	var p: Node = main.game.near
	if held > 0:
		held -= 1
		if held == 0:
			_key(false)
	elif p.contact and p.button == "" and not p.swinging and p.contact.time < 0.7 and p.contact.time > 0.5:
		_key(true)
		held = 8
	if main.game.last_result:
		results[main.game.last_result] = results.get(main.game.last_result, 0) + 1
		main.game.last_result = ""
	if clock > 120.0:
		print("called: %s   landed: %s" % [labels, results])
		return true
	return false
