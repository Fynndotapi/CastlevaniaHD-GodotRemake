# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcfishman_render.gd -- <out prefix>
# DLL_FCfishman (docs/enemies/DLL_FCfishman.md) in the real 00_10 water pit under the bridge (tiles drawn from the hit grid: dark = solid, blue = water): fish A (left, normal)
# and fish B (right, Hard) wait hidden, jump out toward a player on the bridge with the splash drops, rise through the bridge, fall (Hard: fireball), land on the bridge,
# chase, shoot; then a fall back into the pit (dive), and a death (FCcommon anim 3 flame). Nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcfishman/fcfishman"
var f := 0
var fish: Array = []
var t := [Node2D.new(), Node2D.new()]
var stage := Node2D.new()
var pre := "user://dllfishman"
var hit: StageHit

class TileView extends Node2D:
	var hit: StageHit
	func _draw() -> void:
		for ty in range(3200 >> 4, 3440 >> 4):
			for tx in range(3300 >> 4, 3620 >> 4):
				var ty_ := hit.type_at(tx, ty)
				var c := Color(0, 0, 0, 0)
				if ty_ & 8:
					c = Color(0.2, 0.45, 0.9, 0.7)
				elif ty_ == 4:
					c = Color(0.15, 0.3, 0.7, 0.7)
				elif ty_ == 3 or (ty_ & 1):
					c = Color(0.25, 0.22, 0.2)
				if c.a > 0.0:
					draw_rect(Rect2(tx * 16, ty * 16, 16, 16), c)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	hit = StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	var bg := ColorRect.new()
	bg.color = Color(0.55, 0.55, 0.6)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-3300 * 3 + 40, -3220 * 3 + 20)
	root.add_child(stage)
	var tv := TileView.new()
	tv.hit = hit
	tv.z_index = -100
	stage.add_child(tv)
	for i in 2:
		stage.add_child(t[i])
		t[i].position = Vector2(9000, 9000)
		var e := EnemyDllFcFishman.new()
		e.position = Vector2(3425.0 + 75.0 * i, 3392.0)
		e.facing = 1 if i == 0 else -1
		e.hit = hit
		e.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCfishman")}, t[i], i == 1)
		e.is_solid = func(p: Vector2) -> bool: return hit.solid(int(p.x), int(p.y))
		fish.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		6: _snap("hidden")
		8:
			t[0].position = Vector2(3425 + 135, 3300)   # right of A, on the bridge level
			t[1].position = Vector2(3500 - 135, 3300)   # left of B
		16: _snap("rise0")
		24: _snap("rise1")
		34: _snap("rise2")
		46: _snap("apex")
		56: _snap("fall0")
		68: _snap("fall1")
		80: _snap("land")
		120: _snap("chase")
		150: _snap("shoot0")
		175: _snap("shoot1")
		215: _snap("shoot2")
		260: _snap("walk")
		300:
			for e in fish:   # fall back toward the pit: the water re-entry
				e.position = Vector2(e.position.x, 3392.0 - 90.0)
				e.state = EnemyDllFcFishman.S_JUMP
				e.entered = true
				e.rect_reg = false
				e.spr.visible = true
				e.terrain.clear()
				e.set_gravity(false)
				e.vel = Vector2(0.0, 100.0)
				e.p_floor = true
				e.p_ceil = true
		312: _snap("dive0")
		330: _snap("dive1")
		560: _snap("hidden2")
		600:
			for e in fish: e.kill()
		604: _snap("dead0")
		612: _snap("dead1")
		624: _snap("dead2")
		900: _snap("late")
		960:
			var left := stage.get_children().filter(func(c): return (c is EnemyDllFcFishman and not c.removed) or c is DllShotFireball or c is FishmanDrop)
			print("left: ", left.size())
			return true
	return false
