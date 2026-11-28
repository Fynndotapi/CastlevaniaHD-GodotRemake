# Headless test: godot --headless --path godot --script res://tests/enemies/succubus_exe_test.gd   (docs/enemies/sakyu.md checklist 2026-11-02)
# Values read from the exe: cooldown counter, anim freeze / end windows, backstep anim speed 3, body box flags (0x8234bda8), wake hit rule (0x82348420),
# touch needs a 2nd box, wall probe (ledge segment + wall ray), kiss blood emitter, kiss snap ghost, death dissolve + petals, everything frees itself.
extends SceneTree
var fails := 0

const STUB := """extends Node2D
var held_by: Node = null
var dead := false
var max_hp := 100.0
var hp := 100.0
var damage = self
func defense() -> float: return 0.0
func magic_defense() -> float: return 0.0
func body_rect() -> Rect2: return Rect2(position - Vector2(8, 40), Vector2(16, 40))
func drain(d: float) -> bool:
	hp -= d
	return false
"""

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var p: Node2D = gs.new()
	p.position = Vector2(2000, 300)
	root.add_child(p)
	var stage := Node2D.new()
	root.add_child(stage)
	var s := EnemySuccubus.new()
	s.position = Vector2(400, 300)
	s.facing = 1
	stage.add_child(s)
	s.setup("res://assets/enemies/sakyu", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sakyu/enemy.json")), p)
	s.rng.seed = 7
	for i in 5: await physics_frame
	# set.dat param byte (vt+0x4c): 0 = disguised (anim 8), nonzero = waits (anim 1)
	_check("param 0: disguised", s.state == EnemySuccubus.HIDDEN)
	# body boxes: disguised -> box 0 hurt only, box 1 contact only; 1-box frames: hurt only
	var nb := s.boxes().size()
	_check("disguised hurt boxes = box 0 only", s.hurt_boxes().size() == 1)
	_check("disguised contact boxes: box 1 only (none for a 1-box frame)", s.contact_boxes().size() == (1 if nb >= 2 else 0), str(nb))
	# hit rule: wake with no damage; the first wake state ignores every hit
	var hp0 := s.hp
	s.receive_hit(5.0)
	_check("a hit wakes her, no damage", s.state == EnemySuccubus.WAKE and s.hp == hp0)
	s.receive_hit(5.0)
	_check("hits during the first wake state are ignored", s.hp == hp0 and s.state == EnemySuccubus.WAKE)
	for i in 120: await physics_frame
	_check("wake 0.8 s + 0.85 s then fly", s.state == EnemySuccubus.WAKE2 or s.state == EnemySuccubus.FLY, str(s.state))
	for i in 60: await physics_frame
	_check("flying", s.state == EnemySuccubus.FLY)
	# normal state: both boxes hurt + contact (0x40000009 / 0x40000029)
	s._go(EnemySuccubus.FLY, 1)
	s.mt = 0.0
	await physics_frame
	var nb2 := s.boxes().size()
	_check("flying: hurt boxes = all (<= 2)", s.hurt_boxes().size() == mini(nb2, 2))
	_check("flying: contact boxes = all (<= 2)", s.contact_boxes().size() == mini(nb2, 2))
	s.latching = true
	_check("latching: no contact boxes", s.contact_boxes().is_empty())
	_check("latching: hurt boxes stay", s.hurt_boxes().size() == mini(s.boxes().size(), 2))
	s.latching = false
	# cooldown counter: set -> 0 -> 1 (timer 0) -> counts > 2.0 -> 2 -> clear
	s.cool = true
	s.cool_idx = 0
	var n := 0
	while s.cool and n < 400:
		await physics_frame
		n += 1
	_check("cooldown lasts about 2.0 s + 2 frames", n >= 120 and n <= 130, str(n))
	# claw: freeze at anim time 0.65, leave when time is outside [0.65, 0.7), afterimage kind 2, cooldown after
	s.state = EnemySuccubus.FLY
	s.vel = Vector2.ZERO
	s._go(EnemySuccubus.CLAW, 2)
	var froze := false
	var trail_kind := ""
	var maxmt := 0.0
	for i in 150:
		await physics_frame
		if s.state != EnemySuccubus.CLAW:
			break
		if s.frozen:
			froze = true
		if s.trail.shown:
			trail_kind = String(s.trail.anim)
		maxmt = maxf(maxmt, s.mt)
	_check("claw: afterimage kind 2 while the lunge runs", trail_kind == "a002", trail_kind)
	_check("claw: anim paused during the lunge", froze)
	_check("claw: back to fly with the cooldown", s.state == EnemySuccubus.FLY and s.cool)
	_check("claw: trail hidden after", not s.trail.shown)
	# backstep: speed 3, freeze at 0.48, no cooldown
	s.cool = false
	s.cool_idx = 0
	s._go(EnemySuccubus.RETREAT, 5, 3.0)
	await physics_frame
	_check("backstep anim speed 3", is_equal_approx(s.spr.speed_scale, 3.0) or s.frozen)
	var bt := 0
	while s.state == EnemySuccubus.RETREAT and bt < 200:
		await physics_frame
		bt += 1
	_check("backstep ends without a cooldown", s.state == EnemySuccubus.FLY and not s.cool, "%d frames" % bt)
	_check("anim speed back to 1", is_equal_approx(s.spr.speed_scale, 1.0))
	# touch needs a frame with 2+ boxes
	p.position = s.position + Vector2(5, 0)
	s._go(EnemySuccubus.LATCH, 4)
	s.sub = 2
	await physics_frame
	var two := s.boxes().size() >= 2
	_check("touch is false on a 1-box frame", two or not s._touch_player(), str(s.boxes().size()))
	# kiss: blood emitter + ghost on a far snap; follows the player; cooldown after
	s.state = EnemySuccubus.FLY
	s.latching = false
	p.position = s.position + Vector2(300, 0)
	s._go(EnemySuccubus.KISS, 6)
	var ghosts_before := stage.get_child_count()
	for i in 4: await physics_frame
	_check("kiss holds the player", p.held_by == s)
	_check("kiss: her depth 25000 (in front of the held player)", s.z_index == DrawOrder.EFFECT_ORTHO, str(s.z_index))
	_check("kiss snaps beside the player (x -+ 15)", absf(s.position.x - (p.position.x - 15.0 * s.facing)) < 0.5, str(s.position))
	_check("a 300 px snap leaves a fading copy of her (her current anim, depth 9999)", stage.get_children().any(func(c): return c is AnimatedSprite2D and c.z_index == DrawOrder.layer_depth(3, 9999.0)))
	for i in 24: await physics_frame
	_check("kiss blood at her mouth, red", s.hearts != null and is_instance_valid(s.hearts) and s.hearts.color == Color8(255, 0, 0, 255) and s.hearts.speed == 100.0)
	_check("kiss blood centre angle (facing right -2.356)", is_equal_approx(s.hearts.center, -2.356194496154785))
	var guard := 0
	while s.state == EnemySuccubus.KISS and guard < 400:
		await physics_frame
		guard += 1
	_check("kiss over: player released, fly with cooldown", p.held_by == null and s.state == EnemySuccubus.FLY and s.cool)
	_check("after the push-off: depth 10000 (enemy band)", s.z_index == DrawOrder.ENEMY, str(s.z_index))
	# death: dissolve parts vanish in 0.24 s, petals spawn for 1.5 s, all free themselves
	s.cool = false
	s.kill()
	for i in 4: await physics_frame
	_check("death: dissolve node, body sprite hidden", s.dissolve != null and not s.spr.visible)
	# 0x8234bc68: 1 x 100 strips over the whole die frame, n = int(33.33 t), strips 0 .. n - 2 hidden: about a third erased after 1 s, all at 3 s
	for i in 56: await physics_frame
	var hs: int = s.dissolve.hidden_strips()
	_check("death dissolve: strips erased from the top at 33.3 / s (about 32 after 1 s), x squashed to 1 - t / 3", hs >= 28 and hs <= 36 and absf(s.dissolve.scale.x - (1.0 - s.dissolve.t / 3.0)) < 0.02, "hidden %d t %.2f" % [hs, s.dissolve.t])
	var petals := stage.get_children().filter(func(c): return c is SuccubusPetal)
	_check("death: petals spawn", petals.size() >= 3, str(petals.size()))
	# petal orbit (0x8234c908 listing): a horizontal ring seen from the side: scale 1 + 0.2 cos a, brightness 155 + 100 cos a, behind her (depth
	# 10000) when cos a < 0 else 25000; it rises (accel rand(-140, -80)) while it circles
	var pt: SuccubusPetal = petals[0]
	var ca := cos(pt.theta)
	var pz := DrawOrder.layer_depth(3, 10000.0 if ca < 0.0 else 25000.0)
	_check("petal ring: scale / brightness / depth from cos a, rising", absf(pt.scale.x - (1.0 + 0.2 * ca)) < 0.01 and absi(pt.bright - (155 + int(100.0 * ca))) <= 1 and pt.z_index == pz and pt.accel.y <= -80.0 and pt.accel.y >= -140.0, "a %.2f s %.3f c %d z %d acc %.0f" % [pt.theta, pt.scale.x, pt.bright, pt.z_index, pt.accel.y])
	s.queue_free()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6500:
		await physics_frame
	var left := stage.get_children().filter(func(c): return c is SuccubusPetal or c is Sprite2D or c is AnimatedSprite2D or c is BloodEffect or c is SuccubusDissolve)
	_check("effects free themselves after the owner is removed", left.is_empty(), str(left.size()))
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
