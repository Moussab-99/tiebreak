extends "res://scripts/match/arena.gd"
## Training centre: short lessons against a ball machine, with tips after each ball.

const MACHINE := Vector3(0, 1.05, -12.4)

## feed: which balls the machine sends. want: shots that count. zone: where they must land
## (x from, x to, depth from, depth to).
const LESSONS := [
	{"title": "1  Timing and topspin", "want": ["topspin"], "feed": "easy", "goal": 5,
		"zone": [-4.115, 4.115, 0.0, 11.885], "key": "topspin",
		"text": "Hold %s when the machine shoots. A ring closes in above you.\nLet go when it meets the small circle.\nTopspin dips into the court. It is your safe, everyday shot."},
	{"title": "2  Aiming the flat shot", "want": ["flat"], "feed": "easy", "goal": 5,
		"zone": [1.6, 4.115, 0.0, 11.885], "key": "flat",
		"text": "Hold %s for a flat shot: fast, low over the net, less forgiving.\nHold a direction as you let go to aim.\nHit the marked side. It changes after every success."},
	{"title": "3  Slice", "want": ["slice"], "feed": "normal", "goal": 5,
		"zone": [-4.115, 4.115, 5.0, 11.885], "key": "slice",
		"text": "Hold %s to slice. Backspin makes it slow and very low after the bounce.\nUse it when you are stretched, or to make opponents dig.\nLand it deep, in the marked zone."},
	{"title": "4  Lob", "want": ["lob", "topspin_lob"], "feed": "normal", "goal": 4,
		"zone": [-4.115, 4.115, 7.5, 11.885], "key": "lob",
		"text": "Hold %s to lob. It goes over an opponent who is at the net.\nFill the power ring past 70%% for a topspin lob: lower, and it runs away.\nLand it deep, in the marked zone."},
	{"title": "5  Drop shot", "want": ["drop"], "feed": "short", "goal": 4,
		"zone": [-4.115, 4.115, 0.0, 4.2], "key": "drop",
		"text": "Hold %s for a drop shot. It should die just over the net.\nBest when you are inside the court and your opponent is far back.\nLand it in the marked zone."},
	{"title": "6  Volleys and smashes", "want": ["volley", "drop_volley", "smash"], "feed": "net", "goal": 6,
		"zone": [-4.115, 4.115, 0.0, 11.885], "key": "topspin",
		"text": "At the net you hit the ball before it bounces.\nThe same keys (%s and the others) become volleys automatically,\nand high balls become smashes."},
	{"title": "7  Serving", "want": ["serve_flat", "serve_slice", "serve_kick", "serve_under"], "feed": "serve", "goal": 6,
		"zone": [], "key": "flat",
		"text": "Hold a key to toss, let go when the ring meets the circle.\n%s flat (fast), then slice (curves), kick (bounces high), underarm (surprise).\nLeft / right aims. Up hits harder, down is safer."},
	{"title": "Free practice", "want": [], "feed": "mixed", "goal": 0,
		"zone": [], "key": "flat",
		"text": "Try anything: %s and every other shot, no goals.\nThe machine sends a mix of balls all over the court."},
]

var number := 0
var progress := 0
var hits := 0
var last_result := ""

var _next_ball := 2.0
var _struck_ball := false
var _settled := true
var _bounces := 0
var _shot := {}
var _zone: MeshInstance3D
var _zone_now := []
var _done_wait := 0.0
var _count := 0
var _deuce := true
var _seen_changes := 0


func _ready() -> void:
	super()
	(near as Human).help_moving = config.get("help", true)
	near.struck.connect(_on_struck)
	_machine()
	_zone = MeshInstance3D.new()
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(1.0, 0.88, 0.25, 0.28)
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_zone.material_override = look
	_zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_zone)
	start_lesson(config.get("lesson", 0))


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _machine() -> void:
	var parts := [[Vector3(0.6, 0.95, 0.5), Vector3(0, 0.475, -0.35), Color(0.85, 0.32, 0.18)],
			[Vector3(0.16, 0.16, 0.5), Vector3(0, 1.02, -0.2), Color(0.12, 0.12, 0.14)]]
	for part in parts:
		var node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		box.material = Stadium.material(part[2])
		node.mesh = box
		node.position = Vector3(MACHINE.x, 0, MACHINE.z) + part[1]
		add_child(node)


func start_lesson(which: int) -> void:
	number = which % LESSONS.size()
	progress = 0
	_count = 0
	_done_wait = 0.0
	_settled = true
	_next_ball = 2.2
	ball.stop()
	var lesson: Dictionary = LESSONS[number]
	_set_zone(lesson.zone)
	_stand()
	var serve: bool = lesson.feed == "serve"
	hud.keys = Controls.serve_keys() if serve else Controls.rally_keys()
	if not Settings.values.keys:
		hud.keys = []
	hud.keys_title = "Serves" if serve else "Shots"
	_show()


func _stand() -> void:
	var feed: String = LESSONS[number].feed
	var z: float = {"net": 3.6, "short": 10.5}.get(feed, 13.0)
	near.place(Vector3(0, 0, z))
	if feed == "serve":
		var half := 1.0 if _deuce else -1.0
		near.place(Vector3(half * 0.9, 0, 12.15))
		near.begin_serve(half)
		_set_zone([-4.115, 0.0, 0.0, 6.4] if _deuce else [0.0, 4.115, 0.0, 6.4])


func _show() -> void:
	_seen_changes = Controls.changes
	var ps := Controls.pad == "ps"
	hud.hint = "%s move and aim    %s sprint    %s next lesson    %s slow motion    %s menu" % [
			Controls.move_keys(), Controls.label("sprint") if Controls.pad else "Shift", Controls.label("next_lesson"),
			Controls.label("slow_motion"), ("Options" if ps else "Menu") if Controls.pad else "Esc"]
	var lesson: Dictionary = LESSONS[number]
	hud.lesson = {"title": lesson.title, "text": lesson.text % Controls.label(lesson.key),
			"progress": progress, "goal": lesson.goal}


func _set_zone(zone: Array) -> void:
	_zone_now = zone
	_zone.visible = not zone.is_empty()
	if zone:
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(zone[1] - zone[0], zone[3] - zone[2])
		_zone.mesh = mesh
		_zone.position = Vector3((zone[0] + zone[1]) / 2, 0.010, -(zone[2] + zone[3]) / 2)


func _process(delta: float) -> void:
	super(delta)
	if _seen_changes != Controls.changes:  # switched between keyboard and controller
		_show()
	if Input.is_action_just_pressed("next_lesson"):
		start_lesson(number + 1)
	if Input.is_action_just_pressed("slow_motion"):
		Engine.time_scale = 1.0 if Engine.time_scale < 1.0 else 0.6
		hud.say("Slow motion on" if Engine.time_scale < 1.0 else "Normal speed")


func _physics_process(delta: float) -> void:
	super(delta)
	if _done_wait > 0.0:
		_done_wait -= delta
		if _done_wait <= 0.0:
			start_lesson(number + 1)
		return
	if not _settled and ball.live and (absf(ball.position.z) > 21.0 or absf(ball.position.x) > 12.0):
		_result(false, "Out" if _struck_ball else "Missed")
	if _settled:
		_next_ball -= delta
		if LESSONS[number].feed in ["net", "short"] and _next_ball < 1.2 and not near.swinging:
			near.walk_to = Vector3(0, 0, 3.6 if LESSONS[number].feed == "net" else 10.5)
		if _next_ball <= 0.0:
			if LESSONS[number].feed == "serve":
				if not near.serving:
					_deuce = not _deuce
					_stand()
				_settled = not near.serving
			else:
				_feed()


func _feed() -> void:
	var type := "feed"
	var power := rng.randf_range(0.6, 1.0)
	var x := rng.randf_range(-2.9, 2.9)
	var z := rng.randf_range(7.6, 9.6)
	var kind: String = LESSONS[number].feed
	if kind == "mixed":
		kind = ["easy", "normal", "wide", "short"][rng.randi() % 4]
	match kind:
		"easy":
			x = [-1.4, 1.4][_count % 2] + rng.randf_range(-0.4, 0.4)
			power = 0.5
		"wide":
			x = [-3.7, 3.7][rng.randi() % 2]
		"short":
			z = rng.randf_range(5.2, 6.2)
			x *= 0.7
			power = 0.4
		"net":
			x = rng.randf_range(-2.0, 2.0)
			z = 9.0
			power = 0.8
			type = "feed_net"
			if _count % 3 == 2:
				type = "feed_high"
				z = 7.5
	_count += 1
	near.walk_to = Vector3.INF
	near.can_play = true
	near.returning = false
	ball.launch(Shots.solve(MACHINE, Vector3(x, 0, z), type, power))
	sounds.play("hit", 0.3)
	_struck_ball = false
	_settled = false
	_bounces = 0


func _on_struck(_who: Athlete, info: Dictionary) -> void:
	_shot = info
	_struck_ball = true
	_settled = false
	_bounces = 0
	hits += 1
	ball.launch(info.shot)
	sounds.play("hit", lerpf(0.45, 1.0, info.power * info.rating.quality))
	hud.show_speed("%s  %d km/h" % [Shots.TYPES[info.type].name, roundi(info.shot.vel.length() * 3.6)])


func _ball_touched(event: int, at: Vector3) -> void:
	super(event, at)
	if _settled or event != Physics.BOUNCE:
		return
	_bounces += 1
	if not _struck_ball:
		if _bounces >= 2:
			_result(false, "Missed")
		return
	var lesson: Dictionary = LESSONS[number]
	if _shot.serve:
		var in_box := Court.in_service_box(at, -1.0, -near.serve_half)
		_result(in_box, "In" if in_box else ("Net" if at.z > 0.0 else "Fault"))
	elif not Court.is_in(at, -1.0):
		_result(false, "Net" if at.z > 0.0 else "Out")
	elif lesson.want and _shot.type not in lesson.want:
		_result(false, "In, but that was a " + Shots.TYPES[_shot.type].name.to_lower())
	elif _zone_now and (at.x < _zone_now[0] - 0.05 or at.x > _zone_now[1] + 0.05
			or -at.z < _zone_now[2] or -at.z > _zone_now[3] + 0.05):
		_result(false, "In, but outside the zone")
	else:
		_result(true, "Good!" if lesson.goal else "In")


func _tip(good: bool) -> String:
	if not _struck_ball:
		return "Hold a shot button before the ball reaches you, then let go"
	var error: float = _shot.rating.error
	if _shot.rating.quality < 0.9:
		var way := "early: wait a little longer" if error < 0.0 else "late: let go sooner"
		return "You let go %.2f s %s" % [absf(error), way]
	if good:
		return ""
	if _shot.strain > 0.35:
		return "Good timing, but you were stretched. Get to the ball earlier"
	return "Good timing. Check your aim, and ease off the lines"


func _result(good: bool, text: String) -> void:
	_settled = true
	last_result = text
	near.can_play = false
	_next_ball = 1.6
	hud.say(text, Hud.GREEN if good else Hud.RED, _tip(good))
	if not good:
		return
	progress += 1
	if number == 1:  # swap sides
		_set_zone([-_zone_now[1], -_zone_now[0], 0.0, 11.885])
	var goal: int = LESSONS[number].goal
	if goal > 0:
		sounds.play("target", 0.5)
	if goal > 0 and progress >= goal:
		hud.say("Lesson complete!", Hud.GREEN, "Next: " + LESSONS[(number + 1) % LESSONS.size()].title.lstrip("1234567 "))
		sounds.play("applause", 0.8)
		stadium.cheer(1.2)
		_done_wait = 3.0
	_show()
