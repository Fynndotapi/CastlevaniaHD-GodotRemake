# Debug render (not headless): godot --path godot --script res://tests/tools/dll_region_render.gd -- <out prefix>
# DLL_Region (docs/enemies/DLL_Region.md) on the 00_03 hit map: idle, jet sweep, laser ring, single laser, single jet, region breaks, human ring, death; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/04/dll_region/region"
const AT := Vector2(832, 2248)
var f := 0
var b: EnemyDllRegion
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllregion"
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
	stage.position = Vector2(-AT.x * 3 + 640, -AT.y * 3 + 420)
	root.add_child(stage)
	hit = StageHit.load_bin("res://assets/stage00_03/stage00_03_hit.bin")
	t.position = AT + Vector2(0, 120)
	stage.add_child(t)
	b = EnemyDllRegion.new()
	b.position = AT
	b.param = 0x25025
	b.hit = hit
	b.is_solid = hit.point
	b.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	stage.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_Region")}, t, false)
	b.players = [t]

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("idle")
		6: b.awake = true; b.idle_t = 0.0; b.toggle = 0; b._start(EnemyDllRegion.S_JETS)
		150: _snap("jets_open")
		320: _snap("jets_sweep")
		330: b._start(EnemyDllRegion.S_RING)
		460: _snap("ring")
		700: b.state = EnemyDllRegion.S_IDLE; b.ext_mask = 0; b.ret_mask = 0; b.chosen = 2; b._start(EnemyDllRegion.S_LASER_B)
		800:
			_snap("laser")
			for s in stage.get_children():
				if s is DllShotRegionLaser: print("laser sat ", s.sat, " origin ", s.origin, " aim ", s.aim, " len ", s.length, " t ", s.t)
		806: _snap("laser2")
		812: _snap("laser3")
		900: b.state = EnemyDllRegion.S_IDLE; b.chosen = 4; b._start(EnemyDllRegion.S_JET)
		1100: _snap("jet")
		1200:
			b.state = EnemyDllRegion.S_IDLE
			b.regions_dead |= 0x0f
		1205: _snap("break0")
		1230: _snap("break1")
		1250: b.state = EnemyDllRegion.S_IDLE; b.chosen = 5; b._start(EnemyDllRegion.S_HUMANS)
		1330: _snap("humans")
		1380: b.regions_dead |= 0x1ff
		1390: _snap("allbroken")
		1500: b.kill()
		1505: _snap("dead0")
		1560: _snap("dead1")
		1620: _snap("dead2")
		1700: _snap("dead3")
		2000:
			var left := stage.get_children().filter(func(c): return c is DllShotRegionHuman or c is DllShotRegionFire or c is DllShotRegionLaser)
			print("left: ", left.size(), " shots seen ", b.shots.size(), " decor ", b._decor.size(), " children ", b.get_child_count())
			return true
	return false
