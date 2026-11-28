# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcdracula_render.gd -- <out prefix>
# DLL_FcDracula (docs/enemies/DLL_FcDracula.md) on the 00_10 hit map: appear, cape attack fan, teleport, head fling at 60 %, transform, hops, spiral, leap, cast, death; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcdracula/fcdracula"
const AT := Vector2(368, 560)
var f := 0
var b: EnemyDllFcDracula
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllfcdracula"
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
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-AT.x * 3 + 640, -AT.y * 3 + 520)
	root.add_child(stage)
	hit = StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	t.position = AT + Vector2(120, 0)
	stage.add_child(t)
	b = EnemyDllFcDracula.new()
	b.position = AT
	b.facing = 1
	b.hit = hit
	b.is_solid = hit.point
	b.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	stage.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FcDracula")}, t, false)
	b.players = [t]

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		120:
			_snap("rise")
			print("dbg state ", b.state, " awake ", b.awake, " running ", b.running, " form ", b.form, " rooms ", b._room(b.position), " ", b._room(t.position), " head ", b.head_off, " bottom ", b.bottom, " cols ", b.cols)
		330: _snap("blink")
		420: _snap("cape")
		520: b.pick_t = 0.0
		560: _snap("fan")
		900: _snap("teleport_or_fan2")
		1000:
			b.hp = b.max_hp * 0.6 + 1.0
			b.receive_hit(30.0, 0x40000009)
		1010: _snap("fling0")
		1100: _snap("fling1")
		1400: _snap("transform")
		1600: _snap("demon")
		1700: b.state = EnemyDllFcDracula.S_HOPS; b.running = false; b._go(EnemyDllFcDracula.S_HOPS)
		1760: _snap("hop")
		1900: b._go(EnemyDllFcDracula.S_SPIRAL)
		2050: _snap("spiral")
		2300: b._go(EnemyDllFcDracula.S_LEAP)
		2330: _snap("leap")
		2500: b.kill()
		2510: _snap("dead0")
		2570: _snap("dead1")
		3100:
			var left := stage.get_children().filter(func(c): return c is DllShotFcDraFire or c is DllShotFcDraMaku)
			print("left shots: ", left.size(), " seen ", b.shots.size(), " state ", b.state, " form ", b.form, " removed ", b.removed)
			return true
	return false
