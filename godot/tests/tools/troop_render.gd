# Debug render (not headless): godot --path godot --script res://tests/tools/troop_render.gd -- <out prefix>
# Gurkha Master (docs/enemies/troop.md): two copies (facing left / right of their player) held in every jnt anim 0..6, then the hand-up throw,
# the boomerang (one bouncing off a wall), death with the boomerang hand away (it hangs until the pieces are gone, then falls and fades);
# nothing may be left 5 s after.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://troop"
const FLOOR := 300.0
const WALL_X := 760.0   # copy 1 throws toward this wall
var _t_pieces := -1
var _t_gone := -1

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.25, 0.3)
	fl.position = Vector2(-200, FLOOR)
	fl.size = Vector2(1400, 200)
	stage.add_child(fl)
	var wl := ColorRect.new()
	wl.color = Color(0.25, 0.25, 0.3)
	wl.position = Vector2(WALL_X, 0)
	wl.size = Vector2(40, FLOOR)
	stage.add_child(wl)
	var cam := Camera2D.new()
	cam.position = Vector2(420, 220)
	cam.zoom = Vector2(1.5, 1.5)
	stage.add_child(cam)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(300 + 360 * i + (-90 if i == 0 else 90), FLOOR)
		stage.add_child(t)
		ps.append(t)
		var m := EnemyGurkhaMaster.new()
		m.position = Vector2(300 + 360 * i, FLOOR)
		m.facing = -1 if i == 0 else 1
		m.is_solid = func(q: Vector2) -> bool: return q.y >= FLOOR or q.x >= WALL_X
		stage.add_child(m)
		m.setup("res://assets/enemies/troop", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/troop/enemy.json")), t)
		ms.append(m)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(anim: int, step: int) -> void:   # both copies: a still pose of the anim
	for i in 2:
		var m: EnemyGurkhaMaster = ms[i]
		m.state = EnemyGurkhaMaster.S_IDLE
		m.t = -100.0
		m.position = Vector2(300 + 360 * i, FLOOR)
		m.jp.play(anim, false, step)
		m.jp.speed = 0.0

func _physics_process(_d: float) -> bool:
	f += 1
	# anims 0..6, two steps each (first and middle step), 20 frames apart
	if f >= 20 and f < 20 + 14 * 20:
		var k := (f - 20) / 20
		var anim := k / 2
		var st: int = 0 if k % 2 == 0 else ms[0].jp.sk.anims[anim].steps.size() / 2
		if (f - 20) % 20 == 0:
			_hold(anim, st)
		if (f - 20) % 20 == 10:
			_snap("anim%d_step%d" % [anim, st])
	var m0: EnemyGurkhaMaster = ms[0]
	if m0.state == EnemyGurkhaMaster.S_PIECES and _t_pieces < 0: _t_pieces = f
	if m0.state == EnemyGurkhaMaster.S_GONE and _t_gone < 0: _t_gone = f
	if _t_pieces > 0 and f == _t_pieces + 70: _snap("pieces_fly")
	if _t_pieces > 0 and f == _t_pieces + 95: _snap("pieces_land")
	if _t_gone > 0 and f == _t_gone + 12: _snap("dead_hand_fall")
	if _t_gone > 0 and f == _t_gone + 40: _snap("dead_hand_fade")
	match f:
		10: _snap("idle")
		310:
			for m in ms:
				m.jp.speed = 1.0
				m.awake = true
				m._enter(EnemyGurkhaMaster.S_THROW_UP)
		345: _snap("handup_rise")
		360: _snap("handup_top")
		420:
			for m in ms: m._enter(EnemyGurkhaMaster.S_THROW)
		500: _snap("boomerang_out")
		540: _snap("boomerang_far")
		590: _snap("boomerang_back")
		700:
			for m in ms: m._enter(EnemyGurkhaMaster.S_SLASH)
		730: _snap("slash")
		800:
			for m in ms: m._enter(EnemyGurkhaMaster.S_THROW)
		940:
			for m in ms: m.kill()   # the hand is away (released at step 6): it hangs during the death
		980: _snap("death_anim")
		1050: _snap("death_end")
		1700:   # 5 s after the body is gone: nothing may be left
			_snap("gone")
			print("left: ", stage.get_children().filter(func(c): return c is FxSprite or c is HitSpark or (c is EnemyGurkhaMaster and not c.removed)).size())
			return true
	return false
