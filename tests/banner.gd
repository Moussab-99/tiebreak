extends SceneTree
## Saves the picture at the top of the README.
## godot --path . --disable-vsync --resolution 1600x500 -s tests/banner.gd -- media/banner.png

var frames := 0


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var back: Control = load("res://scripts/interface/backdrop.gd").new("page")
	root.add_child(back)
	var logo: Control = load("res://scripts/interface/logo.gd").new(230, false)
	root.add_child(logo)
	logo.position = Vector2(150, 95)
	var line: Label = load("res://scripts/interface/ui.gd").label("Dead level. Someone has to break.", 44)
	root.add_child(line)
	line.position = Vector2(152, 345)


func _process(_delta: float) -> bool:
	frames += 1
	if frames < 10:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return true
