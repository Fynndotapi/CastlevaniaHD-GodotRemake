# Headless test: godot --headless --path godot --script res://tests/enemies/asyu_exe_test.gd   (docs/enemies/asyu.md, roadmap M7)
# Exe values of Astarte (asyu): DLC EnemyParam row (HP 3000, ATK 70, DEF 20), wait -> idle -> 1 s delay -> intro 1.05 s -> hub, picker shares (30 % charm,
# never twice in a row), the leap (150 px back, apex 96 px, triangle bolts), swing B (sweep box + 5 whirl pieces one per 0.1 s), the charm (7 + 3 hearts,
# Hard 13 + 7; a caught player's input is replaced and freed after 15 + 5.96 s; a Charlotte-type player is immune), boxes (box 0 hurt + contact,
# box 1 contact only), death chain (0.33 + 1.05 + 5.5 + 1.0 + 1.7 + 3.0 s) and the effects free themselves with the owner.
# Stage C (docs/enemies/asyu.md): cape layer passes (layer 0 behind, layer 1 in front; whole cape behind in swing B 3 / 4), heart grow + 80 px burst +
# pause + fly back + burst past the wave x (no end on a catch), the charm effect on the caught player, death wipe / statue reveal, strips landing on B
# after 1 s, the wall break into frame 2's 34 cells with chips, release table 0x821dd7a8.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0
const DIR := "res://assets/enemies/boss_asyu"
const STUB := """extends Node2D
var dead := false
var possessed_by = null
var held_by = null
var forced_dir := 0
var def = null
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
"""
const DEFSRC := """extends RefCounted
var slide_se2 := false
"""

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _stub(pos: Vector2, female := false) -> Node2D:
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var p: Node2D = gs.new()
	p.position = pos
	var gd := GDScript.new()
	gd.source_code = DEFSRC
	gd.reload()
	p.def = gd.new()
	p.def.slide_se2 = female
	root.add_child(p)
	return p

func _make(target: Node2D, hard := false) -> EnemyAsyu:
	var m := EnemyAsyu.new()
	m.position = Vector2(500, 299)
	m.facing = 1
	root.add_child(m)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 300.0
	m.players = [target]
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), target, hard)
	m._ensure_init()
	return m

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _until(cond: Callable, n: int) -> bool:
	for i in n:
		await physics_frame
		if cond.call(): return true
	return false

func _kids(cls) -> Array:
	return root.get_children().filter(func(c): return is_instance_of(c, cls))

func _init() -> void:
	SePlayer.enabled = false
	var p := _stub(Vector2(900, 300))
	var m := _make(p)
	await _frames(2)
	for cue in ["SE_BS_ASH_AIR_AGE", "SE_BS_ASH_JUMP", "SE_BS_ASH_CHAKUTI", "SE_BS_ASH_SODE_FURI", "SE_BS_ASH_AIR_FURI", "SE_BS_ASH_OUT", "SE_GM_KABE_KOWARERU"]:
		_check("cue %s has a sound" % cue, SePlayer.stream(cue) != null)
	for cue in ["VX_ASH_DAM", "VX_ASH_WAZA_D", "VX_ASH_TEMP", "VX_ASH_WARAI", "VX_ASH_ATK1", "VX_ASH_ATK2", "VX_ASH_OUT"]:
		_check("cue %s has a sound" % cue, SePlayer.stream(cue) != null)
	_check("hp 3000 / atk 70 / def 20 (boss, solo)", m.max_hp >= 3000.0 and absf(m.atk - 70.0) < 1.0 and absf(m.def - 20.0) < 1.0, str(m.max_hp, " ", m.atk, " ", m.def))
	_check("waits until a player is near", m.state == EnemyAsyu.S_WAIT)
	_check("floor drop kept the feet on the floor (y 299 -> 300)", is_equal_approx(m.position.y, 300.0), str(m.position))
	# vt+0x30 0x82261958: a hit counts only from a player in her room (room at her (x, y - 16)); rooms here: x < 700 = 1, else 2
	m.room_at = func(q: Vector2) -> int: return 1 if q.x < 700.0 else 2
	_check("hit filter: a player in another room cannot hit her", not m.hittable_by(p))
	p.position = Vector2(650, 300)
	_check("hit filter: a player in her room can", m.hittable_by(p))
	m.room_at = Callable()
	p.position = Vector2(900, 300)
	# wait -> idle -> delay 1 s -> intro 1.05 s -> hub
	p.position = Vector2(600, 300)
	_check("idle once a player is near", await _until(func(): return m.state == EnemyAsyu.S_IDLE0, 10))
	_check("intro follows a 1 s delay", await _until(func(): return m.state == EnemyAsyu.S_INTRO, 100))
	_check("hub after 1.05 s of intro", await _until(func(): return m.state == EnemyAsyu.S_HUB or m.state == EnemyAsyu.S_DELAY, 90))
	# boxes
	m.pair(10, true)
	await _frames(2)
	_check("wait pose: one box 12 x 56 = hurt + contact", m.hurt_boxes().size() == 1 and m.contact_boxes().size() == 1 and m.hurt_boxes()[0].size == Vector2(12, 56), str(m.hurt_boxes()))
	m.pair(50, false)
	await _frames(2)
	_check("swing frame: 2 boxes, box 0 hurt, both contact", m.hurt_boxes().size() == 1 and m.contact_boxes().size() == 2, str(m.contact_boxes()))
	# cape layer passes (C1)
	m.pair(12, true)
	m.spr2.pause()
	m.spr2.frame = 4   # frame 67 "walk  mant": cells of layer 0 and 1 (63..66 have layer 0 only)
	m._place_cape()
	_check("walk: cape layer 0 behind (z -1) and layer 1 in front (z +1), the whole-frame cape hidden",
		m.cape0.visible and m.cape1.visible and m.cape0.texture != null and m.cape1.texture != null and m.cape0.z_index == -1 and m.cape1.z_index == 1 and not m.spr2.visible,
		str(m.cape0.visible, m.cape1.visible, m.spr2.visible))
	_check("layer images are the frame's own split (different textures)", m.cape0.texture != m.cape1.texture and m.cape0.texture.get_size() == m.cape1.texture.get_size())
	var st0: int = m.state
	m.state = EnemyAsyu.S_SWB3
	m.pair(50, false)
	m._place_cape()
	_check("swing B 3: the whole cape behind, no layer passes", m.spr2.visible and not m.cape0.visible and not m.cape1.visible and m.spr2.z_index == -1)
	m.state = st0
	m.pair(12, true)
	m.spr2.pause()
	m.spr2.frame = 0
	m._place_cape()
	_check("a single-layer cape frame (63, layer 0) goes behind only", m.cape0.visible and not m.cape1.visible)
	m.pair(10, true)
	_check("wall objects in the BG layer behind the fg tiles (depth 15000 / 15000.001)", not m.wall0.z_as_relative and m.wall0.z_index > DrawOrder.STAGE_BG and m.wall0.z_index < DrawOrder.STAGE_FG and m.wall1.z_index == m.wall0.z_index + 1)
	# heart (C6): grow, 80 px burst, pause, fly toward the target, burst past the wave x
	var hh := AsyuHeart.make(Vector2(3000, 200), Vector2(-1, 0), Vector2(3020, 220), 35.0, m)
	root.add_child(hh)
	hh.release()
	_check("heart starts at scale 0 (grows, not fades)", hh.scale.x < 0.001 and hh.state == AsyuHeart.GROW_S)
	await _frames(6)
	_check("heart scale = 5 t while growing", absf(hh.scale.x - 5.0 * hh.t) < 0.02, str(hh.scale.x, " ", hh.t))
	await _until(func(): return hh.state != AsyuHeart.GROW_S, 30)
	_check("burst ends 80 px out at rest", hh.position.distance_to(Vector2(2920, 200)) < 0.5 and hh.vel == Vector2.ZERO and hh.scale == Vector2.ONE, str(hh.position))
	_check("then a 0.1 s pause", hh.state == AsyuHeart.PAUSE_S)
	await _until(func(): return hh.state == AsyuHeart.FLY, 12)
	_check("fly heads for the target point", hh.fly_dir.x > 0.0 and absf(hh.fly_dir.angle() - (Vector2(3020, 220) - Vector2(2920, 200)).angle()) < 0.01)
	var last := hh.position
	var hit_dead := false
	for i in 120:
		await physics_frame
		if not is_instance_valid(hh) or hh.dead:
			hit_dead = true
			break
		last = hh.position
	_check("heart bursts once it passes the wave x moving outward (no 3 s life)", hit_dead and last.x > 2995.0 and last.x < 3015.0, str(last))
	_check("burst = 5 kirakira sparkles", root.get_children().filter(func(c): return c is FxSprite and absf(c.life - 0.5) < 0.001).size() == 5)
	var hw := AsyuHeart.make(Vector2(3000, 200), Vector2(1, 0), Vector2(2950, 220), 35.0, m)
	root.add_child(hw)
	hw.state = AsyuHeart.FLY
	hw.position = Vector2(3064, 215)
	hw.fly_dir = Vector2(-1, 0)
	var catcher := _stub(Vector2(3060, 230))
	m.players = [p, catcher]
	await _frames(4)
	_check("a heart that catches a player keeps flying", catcher.possessed_by == m and not hw.dead and hw.state == AsyuHeart.FLY)
	var charm_fx := root.get_children().filter(func(c): return c is AsyuCharm and c.player == catcher)
	_check("the caught player gets the charm effect (anim 3 heart at the point + (0, -32))", charm_fx.size() == 1 and charm_fx[0].global_position.distance_to(catcher.position + Vector2(0, -32)) < 0.5 and absf(charm_fx[0].life - (m.hold_s + 5.96)) < 0.01)
	hw.queue_free()   # the heart would catch the player again
	await _frames(1)
	m.release_all()
	await _frames(2)
	_check("the charm effect is freed when the hold ends", root.get_children().filter(func(c): return c is AsyuCharm and is_instance_valid(c) and not c.is_queued_for_deletion()).is_empty())
	m.players = [p]
	catcher.queue_free()
	# picker: 30 % charm, never twice in a row, queue semantics
	var charm := 0
	var n := 2000
	m.rng.seed = 7
	for i in n:
		m.last_move = 0
		m._pick()
		if m.last_move == 6: charm += 1
		m.next_state = -1; m.after_walk = -1; m.after_turn = -1
	_check("charm share about 30 %", charm > n * 0.25 and charm < n * 0.35, str(charm))
	var any6 := false
	for i in 200:
		m.last_move = 6
		m._pick()
		if m.last_move == 6: any6 = true
		m.next_state = -1; m.after_walk = -1; m.after_turn = -1
	_check("never charm after charm", not any6)
	m.state = EnemyAsyu.S_HUB
	p.position = Vector2(1200, 300)
	m.tgt = p
	m.facing = 1
	m.last_move = 6
	m.rng.seed = 3
	m._pick()
	_check("far target queues walk before the attack", m.next_state == EnemyAsyu.S_WALK and m.after_walk >= 0, str(m.next_state, " ", m.after_walk))
	m.after_walk = -1; m.after_turn = -1; m.next_state = -1
	p.position = Vector2(100, 300)
	m.last_move = 6
	m._pick()
	_check("target behind queues the turn first", m.next_state == EnemyAsyu.S_TURN, str(m.next_state))
	# leap: 150 px back, apex 96 px, triangle bolts
	m.after_walk = -1; m.after_turn = -1; m.next_state = -1
	m.position = Vector2(500, 300)
	m.facing = 1
	m.vel = Vector2.ZERO
	m._go(EnemyAsyu.S_LEAP1)
	var top := 300.0
	var landed := false
	for i in 400:
		await physics_frame
		top = minf(top, m.position.y)
		if m.state == EnemyAsyu.S_LAND:
			landed = true
			break
	var tri: int = m.tri_count
	_check("leap lands", landed)
	_check("leap goes backwards, lands about 105..120 px away (vx0 x 0.44 + the reversed tail)", m.position.x < 500.0 and absf(m.position.x - 500.0) > 80.0 and absf(m.position.x - 500.0) < 140.0, str(m.position.x))
	_check("leap apex about 96 px", absf((300.0 - top) - 96.0) < 12.0, str(300.0 - top))
	_check("triangle bolts fired during the leap", tri >= 6, str(tri))
	_check("triangle power = her ATK, flags 0x40000002", tri > 0 and absf(_kids(AsyuTriangle)[0].atk - m.atk) < 0.01 and _kids(AsyuTriangle)[0].flags == 0x40000002)
	for c in _kids(AsyuTriangle): c.queue_free()
	# swing B: sweep box, 5 whirl pieces released 0.1 s apart
	await _until(func(): return m.state == EnemyAsyu.S_HUB, 120)
	m.position = Vector2(500, 300)
	m.facing = 1
	m._go(EnemyAsyu.S_SWB1)
	_check("swing B reaches the swing", await _until(func(): return m.state == EnemyAsyu.S_SWB3, 120))
	await _frames(2)
	var sweep := false
	for r in m.contact_boxes():
		if r.size == Vector2(64, 12): sweep = true
	_check("sweep box 64 x 12 live in the swing, strong flags", sweep and m.contact_flags() == 0x40020009)
	var rel := _kids(AsyuWhirl).filter(func(c): return not c.waiting).size()
	_check("whirl pieces wait for the spawner clock", rel <= 1, str(rel))
	await _frames(40)
	rel = _kids(AsyuWhirl).filter(func(c): return not c.waiting).size()
	_check("all five whirl pieces released within 0.5 s", rel == 5, str(rel))
	_check("whirl power = ATK x 1.25", absf(_kids(AsyuWhirl)[0].atk - m.atk * 1.25) < 0.01)
	await _until(func(): return m.state == EnemyAsyu.S_HUB, 200)
	_check("sweep box off after the swing", m.contact_flags() == 0x40000009)
	for c in _kids(AsyuWhirl): c.queue_free()
	# charm: 7 + 3 hearts, caught male (input replaced), hold 15 + 5.96 s, immune female
	m.position = Vector2(500, 300)
	m.facing = 1
	p.position = Vector2(535, 300)
	m._go(EnemyAsyu.S_CH1)
	_check("charm kiss", await _until(func(): return m.state == EnemyAsyu.S_CH2, 150))
	await _frames(3)
	var hearts := _kids(AsyuHeart).size()
	_check("10 hearts (7 behind + 3 in front), created at charm 1", hearts == 10, str(hearts))
	var caught := await _until(func(): return p.possessed_by == m, 240)
	_check("a hit male is caught: input replaced", caught and p.forced_dir == 0)
	_check("hold lasts 15 + 5.96 s", not m.held.is_empty() and absf(m.held[0].timer - 20.96) < 1.5, str(m.held.size()))
	_check("charm 4 ends in the grab", await _until(func(): return m.state == EnemyAsyu.S_GRAB1, 400))
	_check("grab, laugh, then one chase attack", await _until(func(): return m.state == EnemyAsyu.S_GRAB2, 120) and await _until(func(): return m.state != EnemyAsyu.S_GRAB2, 120))
	m.held[0].timer = 0.01
	await _frames(3)
	_check("released when the timer runs out", p.possessed_by == null and m.held.is_empty())
	var f := _stub(Vector2(560, 300), true)
	_check("a Charlotte-type player cannot be caught", not m.catchable(f))
	for c in _kids(AsyuHeart): c.queue_free()
	f.queue_free()
	# Hard: 13 + 7
	var hm := _make(p, true)
	hm.position = Vector2(2000, 300)
	hm.facing = 1
	hm.wave = {"pos": hm.position, "side": 1, "at": hm.position}
	hm._wave_start()
	hearts = _kids(AsyuHeart).filter(func(c): return c.owner_boss == hm).size()
	_check("Hard: 20 hearts (13 + 7)", hearts == 20, str(hearts))
	hm.removed = true
	await _frames(3)
	_check("hearts free themselves when the owner is removed", _kids(AsyuHeart).filter(func(c): return c.owner_boss == hm and not c.dead).is_empty())
	hm.queue_free()
	# death chain
	m.position = Vector2(500, 300)
	m.kill()
	_check("death starts (state D0)", m.state == EnemyAsyu.S_D0)
	var frames := 0
	var done := false
	var kira := 0
	var wipe_ok := false
	var reveal_ok := false
	var strip_ok := false
	var strip_seen := false
	var strip_track = null
	var strip_done := false
	var broke := false
	var released_order := []
	for i in 1500:
		await physics_frame
		frames += 1
		if m.state == EnemyAsyu.S_D1:
			kira = m.get_children().filter(func(c): return c is FxSprite and absf(c.life - 0.7) < 0.001).size()
		if m.state == EnemyAsyu.S_D2 and m._gb != null and absf(m.t - 1.5) < 0.01:
			var hgt := float(m._gb.texture.get_height())
			wipe_ok = absf(m._gb.region_rect.position.y - 0.5 * hgt) < 1.0 and m._gb.position.y > m._gb_pos.y
		if m.state == EnemyAsyu.S_D2 and absf(m._reveal - 1.5) < 0.01:
			reveal_ok = m.wall1.region_enabled and absf(m.wall1.region_rect.size.y - 0.5 * float(m.wall1.texture.get_height())) < 1.0
		if m.state == EnemyAsyu.S_D2 and strip_track == null and not m._strips.is_empty():
			strip_track = m._strips[0]
		if strip_track != null and not strip_seen and not strip_done:
			strip_seen = true
			var b: Vector2 = strip_track.n.get_meta("b")
			var a0: Vector2 = strip_track.n.get_meta("a")
			strip_ok = (a0 + strip_track.n.get_meta("v0") + 0.5 * strip_track.n.accel).distance_to(b) < 0.01
		if strip_track != null and strip_seen and not strip_done and not is_instance_valid(strip_track.n):
			strip_ok = strip_ok and strip_track.t >= 1.0 and strip_track.t < 1.0 + DT * 1.5
			strip_done = true
		if m.state == EnemyAsyu.S_D3 and not broke:
			broke = true
			_check("wall break: frame 2's 34 cells + 34 chips, her point on the wall point", m._shards.size() == 34 and m._chips.size() == 34 and m.position == m._home + Vector2(0, 2), str(m._shards.size(), " ", m._chips.size()))
			_check("wall + statue hidden at the break", not m.wall0.visible and not m.wall1.visible)
		if m.state == EnemyAsyu.S_D4:
			for k in m._shards.size():
				if m._shards[k].go and not released_order.has(k):
					released_order.append(k)
		if m.removed:
			done = true
			break
	_check("die2: kirakira every 0.1 s (life 0.7 s)", kira >= 6 and kira <= 8, str(kira))
	_check("body wiped from the top (t = 1.5 s: half cut away)", wipe_ok)
	_check("statue revealed from the top (+0xf4c0 = 1.5: half shown)", reveal_ok)
	_check("a strip lands on its end point B after 1 s (a = 2 (B - A - v0), life 1 s)", strip_done and strip_ok)
	_check("cells released in the order of 0x821dd7a8", released_order == EnemyAsyu.RELEASE, str(released_order))
	_check("removed after the whole chain (0.33 + 1.05 + 5.5 + 1.0 + 1.7 + 3.0 s)", done and absf(float(frames) * DT - 12.58) < 0.4, str(float(frames) * DT))
	print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails > 0 else 0)
