# Debug render (not headless): godot --path godot --script res://tests/tools/dll_shot_fuma_dokugan_render.gd -- <out prefix>
# DllShotFumaDokugan (dllshotSoulFumaDokugan, id 0x56): a head (mode 0) firing aimed balls (0x21: fragments + a fire pillar on the wall / floor), a plain ball (sub 0: only the explosion),
# a sub 1 ball (fragments), rain skulls (mode 4, splash); every shot is gone after 9 s.
extends SceneTree
var f := 0
var stage := Node2D.new()
var pre := "user://shotdoku"
var made: Array = []
const WALL_X := 330.0
const FLOOR_Y := 190.0

class View extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, FLOOR_Y, 360, 20), Color(0.25, 0.22, 0.2))
		draw_rect(Rect2(WALL_X, 0, 30, 210), Color(0.25, 0.22, 0.2))

func _solid(p: Vector2) -> bool:
	return p.x >= WALL_X or p.y >= FLOOR_Y

func _add(spec: Dictionary, _owner_at := Vector2.INF) -> DllShotFumaDokugan:
	var s := DllShotFumaDokugan.make(spec, RandomNumberGenerator.new())
	s.is_solid = _solid
	s.spawn_shot = func(c) -> void:
		stage.add_child(c)
		made.append(c)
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
			_add({"pos": Vector2(300, 120), "vel": Vector2(-3, 1), "mode": 0, "flags": 0x40001102, "power": 10.0})
			_add({"pos": Vector2(20, 100), "vel": Vector2(1, 0), "mode": 0x21, "flags": 0x40001102, "power": 10.0})
			_add({"pos": Vector2(20, 140), "vel": Vector2(1, 0), "mode": 0x01, "flags": 0x40001102, "power": 10.0})
			_add({"pos": Vector2(20, 60), "vel": Vector2(1, 0), "mode": 0x11, "flags": 0x40001102, "power": 10.0})
			_add({"pos": Vector2(120, 20), "vel": Vector2(0, 40), "mode": 4, "flags": 0x40001042, "power": 10.0})
			_add({"pos": Vector2(150, 20), "vel": Vector2(0, 40), "mode": 4, "flags": 0x40001042, "power": 10.0})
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
