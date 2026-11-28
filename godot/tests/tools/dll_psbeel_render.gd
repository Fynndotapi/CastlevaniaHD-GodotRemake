# Debug render (not headless): godot --path godot --script res://tests/tools/dll_psbeel_render.gd -- <out prefix>
# DLL_PsBeel (docs/enemies/DLL_PsBeel.md) on the 00_09 hit map: intact, limbs detaching, fly launch + orbit, a fly killed, death; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/01/dll_psbeel/bel"
const AT := Vector2(3356, 810)
var f := 0
var b: EnemyDllPsBeel
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllpsbeel"
var hit: StageHit

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(8000, 4000)
	bg.z_index = -4000
	stage.add_child(bg)
	stage.scale = Vector2(2, 2)
	stage.position = Vector2(-AT.x * 2 + 640, -AT.y * 2 + 360)
	root.add_child(stage)
	hit = StageHit.load_bin("res://assets/stage00_09/stage00_09_hit.bin")
	t.position = AT + Vector2(-150, 100)
	stage.add_child(t)
	b = EnemyDllPsBeel.new()
	b.position = AT
	b.param = 0x140c0004
	b.hit = hit
	b.is_solid = hit.point
	b.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	stage.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PsBeel")}, t, false)
	b.players = [t]

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("intact")
		40: b.hp = b.max_hp * 0.4; b._check_detach()
		50: _snap("limbs0")
		90: _snap("limbs1")
		100:
			b.awake = true
			b.pick_t = 0.0
		200: _snap("fly0")
		300: _snap("fly1")
		420: _snap("fly2")
		430:
			for n in b.shot_nodes:
				if is_instance_valid(n) and not n.dead:
					n.take_player_hit(9999.0, 0x40000009, Vector2.ZERO)
					break
		440: _snap("flykill")
		500: b.kill()
		510: _snap("dead0")
		560: _snap("dead1")
		700: _snap("dead2")
		1000:
			var left := stage.get_children().filter(func(c): return c is DllShotPsBeelFly)
			print("left flies: ", left.size(), " shots ", b.shots.size(), " lost ", b.lost, " finished ", b.finished)
			return true
	return false
