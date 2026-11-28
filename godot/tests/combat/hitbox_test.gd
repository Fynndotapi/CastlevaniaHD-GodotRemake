# Headless test: godot --headless --path godot --script res://tests/combat/hitbox_test.gd
# Soma body box 8x39 (low posture 8x15), OPD box 0 body / box 1 attack, enemy single box = body + contact (roadmap M1/09).
extends SceneTree
class TwoBox extends EnemyBase:
	var bs: Array = []
	func boxes() -> Array:
		return bs
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((480 >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = 480.0; p.on_ground = true
	root.add_child(p)
	for i in 3: await physics_frame
	var r := p.body_rect()
	_check("stand body 8x39", r.size == Vector2(8, 39) and r.position == Vector2(316, 440), str(r))
	p.script_in = Vector3(0, 0, 1)
	for i in 4: await physics_frame
	r = p.body_rect()
	_check("crouch body 8x15", p.crouching and r.size == Vector2(8, 15) and r.position == Vector2(316, 464), str(r))
	p.script_in = Vector3.ZERO
	for i in 4: await physics_frame
	# OPD box 0 body / box 1 attack on a slide frame (anim 22 frame 111: body -8,-16,16,12, attack 16,-12,16,11)
	var sf: SpriteFrames = p.spr.sprite_frames
	var found := -1
	for i in sf.get_frame_count("a022"):
		if int(sf.get_meta("steps")["a022"][i]) == 111:
			found = i
	p.spr.animation = "a022"; p.spr.frame = found; p.facing = 1
	var b := p.body_rect()
	var a = p.attack_rect()
	_check("slide frame box 0 = body", b == Rect2(312, 464, 16, 12), str(b))
	_check("slide frame box 1 = attack", a != null and a == Rect2(336, 468, 16, 11), str(a))
	p.facing = -1
	b = p.body_rect(); a = p.attack_rect()
	_check("boxes mirror with facing", b == Rect2(312, 464, 16, 12) and a == Rect2(320 - 32, 468, 16, 11), str(b) + str(a))
	# enemy rule
	var e := TwoBox.new()
	e.position = Vector2(100, 100)
	e.bs = [Rect2(90, 60, 20, 40)]
	_check("1 box = body and contact", e.hurt_boxes() == e.bs and e.contact_boxes() == e.bs)
	e.bs = [Rect2(90, 60, 20, 40), Rect2(110, 70, 10, 10), Rect2(0, 0, 5, 5)]
	_check("2+ boxes: box 0 body only", e.hurt_boxes() == [e.bs[0]], str(e.hurt_boxes()))
	_check("2+ boxes: box 1 contact only", e.contact_boxes() == [e.bs[1]], str(e.contact_boxes()))
	e.atk = 10.0
	e.visible = true
	_check("touching only the body box does no contact damage", e.contact_damage(Rect2(92, 62, 8, 39), 2.5, 5.0, 300.0) == 0.0)
	_check("touching the contact box damages", e.contact_damage(Rect2(108, 68, 8, 39), 2.5, 5.0, 300.0) > 0.0)
	# HC-E1: the exe pair test is inclusive; a rect with no area never hits
	_check("HC-E1 shared vertical edge overlaps", HitCheck.overlap(Rect2(0, 0, 8, 8), Rect2(8, 0, 8, 8)))
	_check("HC-E1 a gap of 0.001 does not", not HitCheck.overlap(Rect2(0, 0, 8, 8), Rect2(8.001, 0, 8, 8)))
	_check("HC-E1 shared horizontal edge overlaps", HitCheck.overlap(Rect2(0, 0, 8, 8), Rect2(4, 8, 8, 8)))
	_check("HC-E1 Rect2() never hits", not HitCheck.overlap(Rect2(), Rect2(-1, -1, 2, 2)) and not HitCheck.overlap(Rect2(-1, -1, 2, 2), Rect2()))
	print("FAILS=", fails)
	quit(1 if fails > 0 else 0)
