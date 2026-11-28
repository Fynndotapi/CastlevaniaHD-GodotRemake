# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcdeath_render.gd -- <out prefix>
# DLL_FCdeath (docs/enemies/DLL_FCdeath.md) on the 00_10 hit map: blink-in, live, jump, scythes (warning flicker, shown), pop, death flame; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcdeath/fcdeath"
var f := 0
var b: EnemyDllFcDeath
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllfcdeath"
var hit: StageHit

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(8000, 4000)
	bg.position = Vector2(0, 0)
	bg.z_index = -4000
	stage.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-3848 * 3 + 640, -938 * 3 + 420)
	root.add_child(stage)
	hit = StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	t.position = Vector2(3968 - 100, 938)
	stage.add_child(t)
	b = EnemyDllFcDeath.new()
	b.position = Vector2(3968, 938)
	b.hit = hit
	b.is_solid = hit.point
	b.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	stage.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCdeath")}, t, false)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		60: _snap("hidden")
		100: _snap("blink0")
		130: _snap("blink1")
		230: _snap("live")   # after the 1.5 s blink-in (~122..212)
		300: _snap("jump")
		420: _snap("scythes0")
		430: t.position = Vector2(4300, 938)
		470: _snap("faceR")
		560: _snap("scythes1")
		700: b.kill()
		704: _snap("dead0")
		712: _snap("dead1")
		724: _snap("dead2")
		1200:
			var left := stage.get_children().filter(func(c): return (c is EnemyDllFcDeath and not c.removed) or (c is DllShotSoulFcDeath and not c.dead))
			print("left: ", left.size(), " scythes seen ", b.shot_nodes.size())
			return true
	return false
