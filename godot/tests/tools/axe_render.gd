# Debug render (not headless): godot --path godot --script res://tests/tools/axe_render.gd -- <out prefix>
# Axe Knight (docs/enemies/axe_am.md): two copies (facing right / left, guard up) on a floor line, forced through the low throw (pick 0, axe type 2),
# high throw (pick 1, type 1), lob (pick 2, type 0), a blocked hit (GUARD text + spark), the guard break (shield falls), the charge (crouch, dash,
# dust), the close swing (pick 4, frame 17 drawn by its own pivot) and the death (sparks, flame blobs, darkening fade); nothing may be left 5 s after.
extends SceneTree
const FLOOR := 300.0
var f := 0
var ks: Array = []
var ts: Array = []
var stage := Node2D.new()
var pre := "user://axe"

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
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-140 * 3, -150 * 3)
	root.add_child(stage)
	for i in 2:
		var t := Node2D.new()
		stage.add_child(t)
		ts.append(t)
		var k := EnemyAxeKnight.new()
		k.position = Vector2(220 + 200 * i, FLOOR)
		k.facing = 1 if i == 0 else -1
		k.on_ground = func() -> bool: return true
		k.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR
		k.spawn_bone = func(b) -> void:
			b.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR
			b.type_at = func(p: Vector2) -> int: return 3 if p.y >= FLOOR else 0
			stage.add_child(b)
		stage.add_child(k)
		k.setup("res://assets/enemies/axe_am", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/axe_am/enemy.json")), t)
		ks.append(k)
	_place_targets(5000.0)

func _place_targets(d: float) -> void:
	for i in ks.size():
		ts[i].position = ks[i].part0() + Vector2(d * ks[i].facing, 0)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _pick(r: int, d: float) -> void:
	for i in ks.size():
		var k: EnemyAxeKnight = ks[i]
		k.facing = 1 if i == 0 else -1
		k.position.x = 220 + 200 * i
		k.state = EnemyAxeKnight.S_ATTACK
		k.sub = 0
		k.at = 0.0
		k.forced_pick = r
	_place_targets(d)

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		6: _snap("patrol")
		10: _pick(0, 100.0)
		40: _snap("throw_low")
		58: _snap("throw_low_axe")
		100: _snap("axe_fly")
		140: _pick(1, 100.0)
		165: _snap("throw_high")
		200: _snap("axe_high_fly")
		280: _pick(2, 100.0)
		300: _snap("lob")
		330: _snap("lob_fly")
		360:
			_place_targets(5000.0)
			for k in ks:
				k.forced_pick = -1
				k.state = EnemyAxeKnight.S_APPROACH
				k.hit_part = 0
				k.receive_hit(1.0)
		366: _snap("guard_text")
		380:
			for k in ks:
				while k.guard:
					k.guard_cd = false
					k.hit_part = 0
					k.receive_hit(50.0)
		386: _snap("shield_falls")
		400: _snap("shield_falls2")
		420: _snap("shield_falls3")
		460: _pick(3, 100.0)
		490: _snap("crouch")
		522: _snap("dash")
		540: _snap("dash2")
		600: _pick(4, 20.0)
		612: _snap("swing")
		626: _snap("swing_frame17")
		700:
			for k in ks: k.kill()
		706: _snap("dead_sparks")
		730: _snap("dead_flames")
		760: _snap("dead_fade")
		790: _snap("dead_gone")
		1100:   # 5 s after the death: nothing may be left
			var left := stage.get_children().filter(func(c): return c is EnemyAxe or c is FxBurst or c is FxBlob or c is FxSprite or c is GuardText or (c is EnemyAxeKnight and not c.removed))
			print("left: ", left.size())
			return true
	return false
