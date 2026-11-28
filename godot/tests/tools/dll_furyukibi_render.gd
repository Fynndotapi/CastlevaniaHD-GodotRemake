# Debug render (not headless): godot --path godot --script res://tests/tools/dll_furyukibi_render.gd -- <out prefix>
# DLL_FuRyukibi (docs/enemies/DLL_FuRyukibi.md): both facings, the turn over (squash, flip), wall fan, wall dash, both souls arriving, death flicker + effects; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_ryukibi/ryukibi"
class Comp extends Node2D:
	var pub_dead := false
	var pub_pos := Vector2.ZERO
var f := 0
var es: Array = []
var stage := Node2D.new()
var tgt := Node2D.new()
var comps := {}
var pre := "user://dllfuryukibi"
var snapped := {}

func _find(n: String, _pt: Vector2, _me: Node) -> Node2D:
	return comps.get(n, null)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.new()
	hit.w = 60
	hit.h = 20
	hit.data.resize(60 * 20 * 2)
	for y in 20:
		for x in 60:
			hit.data[(y * 60 + x) * 2] = 1
	for x in 41:   # arena: floor row 13 (y 208), ceiling row 2, walls at columns 2 and 40
		hit.set_type(x, 13, 3)
		hit.set_type(x, 2, 3)
	for y in range(2, 14):
		hit.set_type(2, y, 3)
		hit.set_type(40, y, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.35, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.7, 1.7)
	stage.position = Vector2(0, 40)
	root.add_child(stage)
	tgt.position = Vector2(350, 208)
	stage.add_child(tgt)
	for n in ["DLL_FuKyokotsu", "DLL_FuDokugan"]:
		var c := Comp.new()
		c.position = Vector2(120, 180) if n == "DLL_FuDokugan" else Vector2(560, 180)
		c.pub_pos = c.position
		stage.add_child(c)
		comps[n] = c
	for i in 2:
		var e := EnemyDllFuRyukibi.new()
		e.position = Vector2(260 + 200 * i, 120)
		e.hit = hit
		e.is_solid = hit.point
		e.hard = i == 1
		e.facing = 1 if i == 0 else -1
		e.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		e.find_enemy = _find
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuRyukibi")}, tgt, i == 1)
		es.append(e)

func _snap(n: String) -> void:
	if snapped.has(n):
		return
	snapped[n] = true
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _force(e: EnemyDllFuRyukibi, st: int) -> void:
	e.state = st
	e.entered = false
	e.vel = Vector2.ZERO

func _hold(e: EnemyDllFuRyukibi) -> void:
	e.hold_dur = 1.0e9
	e._hold(EnemyDllFuRyukibi.S_PICK)

func _physics_process(_d: float) -> bool:
	f += 1
	if f % 120 == 0 and f < 3600: print(f, " ", es.map(func(e): return [e.state, e.sub, e.souls, e.position.snapped(Vector2(1, 1)), e.spr.animation, e.vflip, e.scale_y, e.shot_log.size()]))
	var e0: EnemyDllFuRyukibi = es[0]
	var e1: EnemyDllFuRyukibi = es[1]
	match f:
		250:
			_hold(e0)
			_hold(e1)
		270:
			_snap("both_facings")
			_force(e1, EnemyDllFuRyukibi.S_TURN)
		700:
			e0.hold_dur = 1.5
			_force(e0, EnemyDllFuRyukibi.S_FAN)
			e0.side = false
		1400:
			_force(e0, EnemyDllFuRyukibi.S_DASH)
			e0.side = true
		1800:
			(comps["DLL_FuDokugan"] as Comp).pub_dead = true
		2100:
			(comps["DLL_FuKyokotsu"] as Comp).pub_dead = true
		2650:
			_snap("souls_arrived")
			print("souls ", e0.souls, e1.souls, " vis ", e0.soul_vis, " pos ", e0.soul_pos)
		2700:
			for e in es:
				e.kill()
		2703: _snap("dead0")
		2740: _snap("dead1")
		3100:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuRyukibi and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("bodies left: ", left.size(), " effects left: ", fx.size(), " states: ", es.map(func(e): return e.state), " effects made ", es.map(func(e): return e.effects_made))
			return true
	if e1.state == EnemyDllFuRyukibi.S_TURN and f > 270:
		if e1.sub == 1 and e1.scale_y < 0.65 and e1.scale_y > 0.45:
			_snap("turn_squash")
		if e1.sub == 3 and e1.vflip and e1.scale_y > 0.45 and e1.scale_y < 0.75:
			_snap("turn_regrow")
		if e1.sub == 5:
			_snap("turned_over")
	if f > 700 and e0.state == EnemyDllFuRyukibi.S_FAN and e0.sub == 3 and e0.fan_n == 6:
		_snap("fan")
	if f > 1400 and e0.state == EnemyDllFuRyukibi.S_DASH and e0.sub == 3 and e0.position.x < 460.0:
		_snap("dash")
	return false
