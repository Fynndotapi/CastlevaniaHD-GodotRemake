# Headless test: godot --headless --path godot --script res://tests/enemies/last_bomb_test.gd
# LastBomb (docs/enemies/LastBomb.md, RE complete 2026-11-12): creation values, launch only from state 1, the Think states 0..12 with the exe timings (driven one
# update at a time), the 20 x 20 box in states 4..9, power given by Menace, one hit kills (Normal), death bursts + fade (19 x SE 0xab), reuse, Menace's death flag,
# effects free themselves.
extends SceneTree
var fails := 0
const DIR := "res://assets/enemies/last"
const DT := 1.0 / 60.0
const STUB := """extends Node2D
func target_point() -> Vector2: return position
"""
var tgt: Node2D

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(hard: bool, drive := true) -> EnemyLastBomb:
	var e := EnemyLastBomb.new()
	e.position = EnemyLastBomb.HOME_POINT   # Menace creates them at (-100, -100)
	root.add_child(e)
	e.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), null, hard)
	if drive:
		e.set_physics_process(false)   # the test runs the updates itself
		e._ensure_init()
	return e

func _upd(e: EnemyLastBomb, n := 1) -> void:   # one base update: Think, then the base Move
	for i in n:
		e._think(DT)
		e.position += e.vel * DT

# updates until the state is `s` (returns the count, -1 on timeout)
func _until(e: EnemyLastBomb, s: int, max_n := 600) -> int:
	for i in max_n:
		if e.state == s:
			return i
		_upd(e)
	return -1

func _init() -> void:
	SePlayer.enabled = false
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	tgt = gs.new()
	root.add_child(tgt)
	tgt.position = Vector2(100, 200)

	# creation (Menace 0x8229ddb0: HP only; no EnemyParam record for "LastBomb": no stat setup)
	var e := _make(false)
	_check("Menace's HP override: normal 1", e.max_hp == 1.0 and e.hp == 1.0, str(e.max_hp))
	_check("no stat setup: ATK 0, DEF 0, no record (no drops / bestiary)", e.atk == 0.0 and e.def == 0.0 and e.stats.is_empty())
	_check("Load plays anim 5 (frame 37)", e.spr.animation == &"a005", str(e.spr.animation))
	_check("sprite frame is the 32 x 32 'bom' frame", e.sf.get_frame_texture(&"a005", 0).get_size() == Vector2(32, 32))
	_check("draw layer 5 (front)", e.z_index == DrawOrder.FRONT, str(e.z_index))
	var h := _make(true)
	_check("hard HP 20", h.max_hp == 20.0 and h.hp == 20.0, str(h.max_hp))
	_check("launch refused before state 1", not e.launch(Vector2(5, 5), tgt) and e.state == EnemyLastBomb.S_INIT)
	_upd(e)
	_check("state 0 -> 1 (waiting in slot)", e.state == EnemyLastBomb.S_READY, "state=%d" % e.state)
	_check("state 0: velocity = (frand(10, 20), frand(10, 20)), rand factor 0.90..1.09", e.vel.x >= 10.0 and e.vel.x <= 20.0 and e.vel.y >= 10.0 and e.vel.y <= 20.0 and e.speed_k >= 0.9 and e.speed_k < 1.1, str(e.vel, e.speed_k))
	_check("hidden, no box while waiting", not e.visible and e.boxes().is_empty())

	# launch (0x822d7eb0)
	var v0 := e.vel
	_check("launch accepted in state 1", e.launch(Vector2(300, 200), tgt))
	_check("launch: state 2, point, scale 0, visible, HP max, velocity kept, colour white", e.state == EnemyLastBomb.S_APPEAR and e.position == Vector2(300, 200) and e.scale_k == 0.0 and e.visible and e.hp == e.max_hp and e.vel == v0 and e.tint == Color.WHITE)
	_check("launch refused while flying", not e.launch(Vector2(1, 1), tgt))

	# state 2 swell, 3 open (anim 6 after the swell, left after 20 ticks), 4 chase
	var n2 := _until(e, EnemyLastBomb.S_OPEN, 200)
	_check("state 2 lasts while scale < 1 or timer <= 1.0 s (about 61 updates)", n2 >= 60 and n2 <= 63, str(n2))
	_check("swell reaches scale 1", e.scale_k >= 1.0, str(e.scale_k))
	_check("anim 6 (open)", e.spr.animation == &"a006", str(e.spr.animation))
	_check("no box in states 0..3", e.boxes().is_empty())
	var n3 := _until(e, EnemyLastBomb.S_CHASE, 100)
	_check("state 3 -> 4 after > 19 ticks (20 updates)", n3 >= 19 and n3 <= 21, str(n3))
	_check("anim 7 (fly), speed 5, heading = angle to the player", e.spr.animation == &"a007" and e.spd == 5.0 and is_equal_approx(e.heading, e._ang(e.target_pt)), str(e.spr.animation, " ", e.spd))
	_check("box 20 x 20 centred on the bomb in state 4", e.boxes().size() == 1 and e.boxes()[0].size == Vector2(20, 20) and e.boxes()[0].get_center() == e.position)

	# chase: speed grows by dt x 400 up to 50, the bomb homes straight (target on the left of a left-facing bomb)
	_upd(e, 3)
	_check("chase: speed += dt x 400 (5 + 3 x 6.67 = 25)", absf(e.spd - 25.0) < 0.1 and e.state == EnemyLastBomb.S_CHASE, str(e.spd))
	_check("chase: velocity = (cos, sin)(angle to T) x speed (homes straight at the player)", e.vel.normalized().distance_to((tgt.position - e.position).normalized()) < 0.02, str(e.vel))
	var n4 := _until(e, EnemyLastBomb.S_HOVER, 600)
	_check("chase ends in hover when closer than k x 150 at speed >= 50", n4 >= 0 and e.spd >= 50.0 and e.position.distance_to(tgt.position) < e.speed_k * 150.0 + 60.0, str(n4, " ", e.spd, " ", e.position.distance_to(tgt.position)))
	_check("hover: boxes still registered", e.boxes().size() == 1)

	# hover -> swoop start (one update) -> swoop -> brake -> hover / chase
	var nh := _until(e, EnemyLastBomb.S_SWOOP, 400)
	_check("hover waits 60..80 ticks, then swoops", nh >= 59 and nh <= 82, str(nh))
	_check("swoop start: speed 50, heading = angle to T + pi / 2, point frozen", e.spd >= 50.0 and e.swoop_pt == e.target_pt)
	var s8 := e.heading
	_upd(e, 3)
	_check("swoop turns 0.06 rad per update toward the swoop point and speeds up", absf(e.heading - s8) <= 3.0 * 0.06 + 1e-4 and e.spd > 50.0, str(e.heading - s8, " ", e.spd))
	var n8 := _until(e, EnemyLastBomb.S_BRAKE, 200)
	_check("swoop ends when < 60 px from the point or after 1 s", n8 >= 0 and n8 <= 62, str(n8))
	var vb := e.vel.length()
	_upd(e, 5)
	_check("brake: velocity x 0.96 per update", absf(e.vel.length() - vb * pow(0.96, 5)) < vb * 0.001, str(e.vel.length(), " ", vb))
	var n9 := -1
	for i in 400:
		if e.state != EnemyLastBomb.S_BRAKE:
			n9 = i
			break
		_upd(e)
	_check("brake lasts k x 150 ticks, then hover (T within 150) or chase", n9 >= 130 and e.state in [EnemyLastBomb.S_HOVER, EnemyLastBomb.S_CHASE], str(n9, " state ", e.state))

	# the target behind -> turn (state 5), flips after the 45-tick anim is left (> 30 ticks)
	e.state = EnemyLastBomb.S_CHASE
	e.flip = 0
	e.position = Vector2(300, 200)
	tgt.position = Vector2(500, 200)   # right of a left-facing bomb
	var bw := false
	for i in 20:
		_upd(e)
		if e.state == EnemyLastBomb.S_TURN:
			bw = true
			break
	_check("target behind a left-facing bomb -> turn (anim 8, state 5)", bw and e.spr.animation == &"a008")
	var n5 := _until(e, EnemyLastBomb.S_CHASE, 200)
	_check("turn: leaves after > 30 ticks, flip 0 -> 2, anim 7, speed 5", n5 >= 30 and n5 <= 33 and e.flip == 2 and e.spr.animation == &"a007" and e.spd == 5.0, str(n5, " ", e.flip))
	_check("mirrored sprite when flip is 2", e.spr.flip_h)
	tgt.position = Vector2(100, 200)   # now behind the right-facing bomb
	bw = false
	for i in 20:
		_upd(e)
		if e.state == EnemyLastBomb.S_TURN:
			bw = true
			break
	_check("flip 2 and the target on the left -> turn again", bw)

	# contact power = the int Menace gave
	e.state = EnemyLastBomb.S_CHASE
	e.position = Vector2(300, 200)
	e.power = 7
	var dmg := e.contact_damage(Rect2(290, 190, 20, 20), 0.0, 0.0, 1000.0)
	_check("contact power comes from Menace (int power), not the bomb's ATK 0", dmg > 0.0, str(dmg))
	e.state = EnemyLastBomb.S_APPEAR
	_check("no contact damage in state 2", e.contact_damage(Rect2(290, 190, 20, 20), 0.0, 0.0, 1000.0) == 0.0)

	# Hard values: speed cap 75, damping 0.9 in 5 / 6, hover wait base 20, brake wait 150 flat
	var hb := _make(true)
	_upd(hb)
	hb.launch(Vector2(300, 200), tgt)
	hb.state = EnemyLastBomb.S_CHASE
	hb.position = Vector2(300, 200)
	tgt.position = Vector2(-2000, 200)
	hb.spd = 74.0
	_upd(hb)
	_check("Hard speed cap 75: still accelerates below it", hb.spd > 74.0 and hb.spd <= 75.0 + 400.0 * DT, str(hb.spd))
	hb.state = EnemyLastBomb.S_HOVER
	hb.t = 0.0
	hb.vel = Vector2(100, 0)
	_upd(hb)
	_check("Hard hover damping 0.9 per update", absf(hb.vel.x - 90.0) < 0.01, str(hb.vel))
	var nhh := _until(hb, EnemyLastBomb.S_SWOOP_START, 200)
	_check("Hard hover wait 20..40 ticks", nhh >= 19 and nhh <= 42, str(nhh))
	hb.state = EnemyLastBomb.S_BRAKE
	hb.t = 0.0
	var nb := _until(hb, EnemyLastBomb.S_CHASE, 400)
	_check("Hard brake waits 150 ticks flat", nb >= 149 and nb <= 152 or hb.state == EnemyLastBomb.S_HOVER, str(nb))

	# one hit kills in Normal; Hard has 20 HP
	var k := _make(false, false)
	k.set_physics_process(false)
	k._ensure_init()
	_upd(k)
	k.launch(Vector2(300, 200), tgt)
	k.state = EnemyLastBomb.S_CHASE
	var d := k.receive_hit(30.0)
	_check("any damaging hit kills it in Normal (DEF 0, HP 1)", d > 0.0 and k.hp <= 0.0 and k.state == EnemyLastBomb.S_DYING, str(d, " ", k.hp, " ", k.state))
	_check("no died signal path / drops (stats empty)", k.stats.is_empty() and not k.killed)
	_check("hard bomb survives a 1 power hit", (func() -> bool:
		var hh := _make(true)
		_upd(hh)
		hh.launch(Vector2(300, 200), tgt)
		hh.state = EnemyLastBomb.S_CHASE
		hh.receive_hit(1.0)
		return hh.hp > 0.0).call())

	# death: bursts at the object point, fade with SE 0xab 19 times, hide, state 0 -> 1, relaunch
	k.se_log.clear()
	_upd(k)
	_check("state 10 -> 0xc, one burst pair at the point", k.state == EnemyLastBomb.S_FADE and k.bursts == 1)
	var fx := 0
	for c in root.get_children():
		if c is FxBurst:
			fx += 1
	_check("fire + smoke emitters started (FxBurst x 2)", fx == 2, str(fx))
	_upd(k)   # one fade update already ran in the line above? (state 10 sets 0xc; the fade body starts next update)
	var nf := 0
	while k.state == EnemyLastBomb.S_FADE and nf < 400:
		_upd(k)
		nf += 1
	_check("fade lasts about 128 updates (timer += dt x 120 from 255)", nf >= 125 and nf <= 130, str(nf))
	_check("SE 0xab 19 times (int(timer x 0.5) % 7 == 0, before the timer step)", k.se_log.count(EnemyLastBomb.SE_FIRE_OUT) == 19, str(k.se_log.count(EnemyLastBomb.SE_FIRE_OUT)))
	_check("faded: part hidden, velocity 0, back to state 0", not k.spr.visible and k.vel == Vector2.ZERO)
	_upd(k)
	_check("reset: state 1 again, scale 0, ready for the next launch", k.state == EnemyLastBomb.S_READY and k.scale_k == 0.0)
	_check("relaunch after the fade", k.launch(Vector2(50, 50), tgt) and k.spr.visible and k.state == EnemyLastBomb.S_APPEAR)

	# Menace's death flag (+0xf3fc): the fade without bursts, boxes off, never launched again by the class
	var m := _make(false)
	_upd(m)
	m.launch(Vector2(300, 200), tgt)
	m.state = EnemyLastBomb.S_CHASE
	m.death_flag = true
	var b0 := m.bursts
	_upd(m)
	_check("Menace dead: fade without the bursts, +0x1d2 set (no boxes)", m.state == EnemyLastBomb.S_FADE and m.gone and m.bursts == b0 and m.boxes().is_empty())
	_check("OnDeath keeps the fade when the flag is set", (func() -> bool:
		m.state = EnemyLastBomb.S_FADE
		m._on_death()
		return m.state == EnemyLastBomb.S_FADE).call())

	# the effects free themselves
	await create_timer(2.6).timeout
	var left := 0
	for c in root.get_children():
		if c is FxBurst or c is FxSprite:
			left += 1
	_check("burst emitters and their objects free themselves (rule 10)", left == 0, str(left))

	for n in [e, h, hb, k, m]:
		n.queue_free()
	tgt.queue_free()
	await physics_frame
	_check("frees", not is_instance_valid(e))
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
