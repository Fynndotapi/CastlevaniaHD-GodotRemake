# Debug render (not headless): godot --path godot --script res://tests/tools/skeleton_gunman_render.gd -- <out prefix>
# Skeleton Gunman (docs/enemies/fu_sg.md): two copies (facing right / left, the set.dat flip) on a floor line with the player 200 px ahead: the watch pose,
# the shoot mode (aim, flash + bullet at the exe point, crouch), back-walk, the reload (shell / load cues), forward walk, the guard stand, and
# the death (SE + sparks + fade); nothing may be left 5 s after. A third pair (params 1 / 2) starts in the reload / guard modes.
extends SceneTree
const FLOOR := 300.0
var f := 0
var ks: Array = []
var ts: Array = []
var stage := Node2D.new()
var pre := "user://gunman"
var hit: StageHit
var fire_f := -1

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
	var fl := ColorRect.new()
	fl.color = Color(0.3, 0.3, 0.3)
	fl.size = Vector2(4000, 40)
	fl.position = Vector2(-2000, FLOOR)
	fl.z_index = -3999
	stage.add_child(fl)
	stage.scale = Vector2(2, 2)
	stage.position = Vector2(-20 * 2, -180 * 2)
	root.add_child(stage)
	hit = StageHit.new()
	hit.w = 400
	hit.h = 40
	hit.data.resize(400 * 40 * 2)
	for x in 400:
		for y in 40:
			hit.data[(y * 400 + x) * 2 + 1] = 3 if y >= int(FLOOR) / 16 else 0
	for i in 2:
		_add(i, 100 + 440 * i, 1 if i == 0 else -1, 0)

func _add(i: int, x: float, face: int, par: int) -> void:
	var t := Node2D.new()
	stage.add_child(t)
	ts.append(t)
	var k := EnemySkeletonGunman.new()
	k.position = Vector2(x, FLOOR)
	k.facing = face
	k.param = par
	k.hit = hit
	k.is_solid = hit.point
	k.spawn_shot = func(b) -> void:
		stage.add_child(b)
	stage.add_child(k)
	k.setup("res://assets/enemies/fu_sg", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/fu_sg/enemy.json")), t)
	ks.append(k)
	t.position = k._pt() + Vector2(5000, 0)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 24:
		for i in 2:
			ts[i].position = ks[i]._pt() + Vector2(200 * ks[i].facing, 0)
	if fire_f < 0 and ks[0].shots == 1:
		fire_f = f
	if fire_f > 0 and f in [fire_f + 1, fire_f + 2, fire_f + 8]:
		_snap("shot%d" % (f - fire_f))
	if f in [20, 60, 76, 78, 90, 150, 190, 230, 330, 400, 520, 620, 700, 760, 800, 900, 960]:
		_snap("f%d" % f)
	if f == 1000:
		for k in ks:
			k.receive_hit(9999.0)
	if f in [1006, 1030, 1060, 1085]:
		_snap("dead%d" % f)
	if f == 1500:
		var left := stage.get_children().filter(func(c): return c is FxSprite or c is EnemyGunmanBullet or (c is EnemySkeletonGunman and not c.removed) or c is AnimatedSprite2D)
		print("left: ", left.size())
		return true
	return false
