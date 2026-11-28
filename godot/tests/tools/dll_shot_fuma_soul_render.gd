# Debug render (not headless): godot --path godot --script res://tests/tools/dll_shot_fuma_soul_render.gd -- <out prefix>
# DllShotFumaSoul (dllshotSoulFumaRyukibi, id 0x59): a Ryukotsu-style head (mode 0) breathing two jet pairs to the left, a jet (0x11) that bursts on the wall into two fragments,
# a falling jet (0x121) that bursts on the floor into two sparks, a fan ball (6), a wisp (4) homing to an owner point, and a flash (5). Everything must be gone after 9 s.
extends SceneTree
var f := 0
var stage := Node2D.new()
var pre := "user://shotsoul"
var made: Array = []
const WALL_X := 330.0
const FLOOR_Y := 190.0

class View extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, FLOOR_Y, 360, 20), Color(0.25, 0.22, 0.2))
		draw_rect(Rect2(WALL_X, 0, 30, 210), Color(0.25, 0.22, 0.2))

func _solid(p: Vector2) -> bool:
	return p.x >= WALL_X or p.y >= FLOOR_Y

func _add(spec: Dictionary, owner_at := Vector2.INF) -> DllShotFumaSoul:
	var s := DllShotFumaSoul.make(spec, RandomNumberGenerator.new())
	s.is_solid = _solid
	s.spawn_shot = func(c) -> void:
		stage.add_child(c)
		made.append(c)
	if owner_at != Vector2.INF:
		s.owner_pos = func() -> Vector2: return owner_at
	stage.add_child(s)
	made.append(s)
	return s

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.5, 0.6)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(20, 20)
	root.add_child(stage)
	var v := View.new()
	v.z_index = -100
	stage.add_child(v)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		2:
			_add({"pos": Vector2(300, 120), "vel": Vector2(-1, 1), "mode": 0, "flags": 0x4000010a, "power": 10.0})
			_add({"pos": Vector2(20, 120), "vel": Vector2(1, 0), "mode": 0x11, "flags": 0x40001042, "power": 10.0})
			_add({"pos": Vector2(60, 40), "vel": Vector2(1, 0), "mode": 0x121, "flags": 0x40001042, "power": 10.0})
			_add({"pos": Vector2(20, 170), "vel": Vector2(1, -0.1), "mode": 6, "flags": 0x40001042, "power": 10.0})
			_add({"pos": Vector2(40, 150), "vel": Vector2(0, -1), "mode": 4, "flags": 0x40000042, "power": 0.0}, Vector2(200, 150))
			_add({"pos": Vector2(160, 60), "vel": Vector2.ZERO, "mode": 5, "flags": 0x40000042, "power": 0.0})
		20: _snap("a")
		45: _snap("b")
		75: _snap("c")
		110: _snap("d")
		150: _snap("e")
		190: _snap("f")
		520:
			var left := made.filter(func(c): return is_instance_valid(c) and not c.dead)
			print("left alive at 8.7 s: ", left.size(), " ", left.map(func(c): return "mode %d state %d pos %s" % [c.mode, c.state, c.position]))
			_snap("late")
			return true
	return false
