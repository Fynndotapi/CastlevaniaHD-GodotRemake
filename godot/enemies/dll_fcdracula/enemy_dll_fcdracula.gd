# DLL_FcDracula (Dracula, Extra Stage "Origins" final boss, set.dat 00_10), docs/enemies/DLL_FcDracula.md. DLL `Origins/dll/enemy/DLL_FcDracula.dll` (base 0x8bf00000, vtable
# 0x8bf01f30, object 0x45f8): Load 0x8bf11a00, Init 0x8bf11cb8, pump vt+0x14 0x8bf11e40, pre-think 0x8bf12268, Update 0x8bf12800, states 0x8bf12b08.. (0..11), picks 0x8bf149b8 (form 1) /
# 0x8bf14c58 (form 2), fan 0x8bf15328, spiral emitter 0x8bf125b8 / 0x8bf15558, head physics 0x8bf12380, HP trigger 0x8bf15068.
# The one host-flagged stage boss (+0x3d = 1 -> boss flag), gravity + probes ON (walker on EnemyDllBase). Three forms: 0 start, 1 cape + floating head (only the head is hurtable),
# 2 demon (part 0). Parts: 0 demon (host sprite), 1 cape, 2 head, 4 death fire (the base flame, FCcommon anim 4). Shots: dll_common/dll_shot_fcdra_fire.gd / _maku.gd (both breakable NO).
# States (+0x44c4): 0 scan, 1 appear, 2 teleport, 3 edge dash, 4 cape attack, 5 transform, 6 hops, 7 turn, 8 spiral, 9 back leap, 10 out-of-room cast, 11 death.
# Pass 2 build (2026-11-13, docs "Godot fix list (pass 2)"): blink machine {mode, next, timer, visible, changed} per part (0x8bf113e8: mode 4 toggles every update), the hurt / contact box
# = ONE part gated by the machine's `changed` byte (+0x4430: form 1 head in mode 2, form 2 demon box 0 in mode 2), fling speed = clamp(attack knock speed, 100, 500) and octant from the hit
# direction (HitCheck.mark_attack), killing blow in form 1 keeps the boss at 60 %, foot point (0, -1), head layer 2 while rising.
# INFERRED (tagged where used, roadmap M4/ENEMY_ROUTINES.md "DLC bosses"): the cape's head frames, the hop landing / leap through EnemyTerrain, the scan collapsed to one pass, skill / subweapon knock speed (o08) not wired (floor 100).
class_name EnemyDllFcDracula extends EnemyDllBase
const S_SCAN := 0
const S_APPEAR := 1
const S_TELEPORT := 2
const S_DASH := 3
const S_CAPE := 4
const S_TRANSFORM := 5
const S_HOPS := 6
const S_TURN := 7
const S_SPIRAL := 8
const S_LEAP := 9
const S_CAST := 10
const S_DEATH := 11
const PICK_WAIT := 0.5
const HEAD_RISE := 44.0
const HEAD_RISE_V := 14.667
const TRIGGER := 0.6
const HOP_TABLE := [0x01, 0x02, 0x05, 0x0a, 0x19]
const FLAGS_FAN := 0x40020102
const FLAGS_RING := 0x40021002
const SPEED_DASH := 400.0

var form := 0                   # +0x44d8
var prev := 0                   # state before (the pick reads it)
var phase := 0
var timer := 0.0
var awake := false              # +0x44d0
var running := false            # +0x44d1
var pick_t := PICK_WAIT         # +0x44d4
var latch := false              # +0x44dc head-off latch
var other_room := false         # +0x44dd
var col := 0                    # +0x44e4
var dir_byte := 1               # +0x44e8: 1 = the target is to the right
var target_x := 0.0             # +0x44ec
var volley := 0                 # +0x44f0
var hop_i := 0                  # +0x450c
var hop_bits := 0               # +0x450d
var facing_f := 1.0             # +0x4528
var move_sign := 1.0            # +0x452c
var top := 0.0                  # +0x4544
var bottom := 0.0               # +0x4548
var left := 0.0                 # +0x454c
var right := 0.0                # +0x4550
var cols := 1                   # +0x4554
var head_on := false            # +0x4524
var head_off := Vector2.ZERO    # +0x4514 / +0x4518
var head_v := Vector2.ZERO
var head_settled := false
var hit_from := Vector2.INF     # HitCheck.mark_attack: the attacker's box centre of the coming hit (+0x1b4 = unit(victim - attacker))
var hit_knock := 0.0            # the attack object's +0x18 (knock speed: weapon rec +0x0c, skill / subweapon shot |o08|)
var hit_vec := Vector2.ZERO     # the attacking region's +0x20 vector (swing: (held x or facing, 0); shot: its velocity); zero -> centre to centre
var _flick := false
var _guard_kill := false
var fling_octant := 0
var fling_speed := 300.0
var fling_pending := false
var sub := 0                    # state-internal counter
var spiral := {}                # emitter struct
var spiral_done := true
var sparkles: Array = []
var sparkle_t := 0.0
var spawn_shot: Callable = Callable()
var shots: Array = []
var shot_nodes: Array = []
var cape: AnimatedSprite2D = null
var headspr: AnimatedSprite2D = null
var vis := {"demon": false, "cape": false, "head": false}   # the machines' visible bytes (copied into the parts)
var mach := {"demon": {}, "cape": {}, "head": {}}   # blink machine 0x8bf113e8: {mode +0, next +4, timer +8, visible +0xc, changed +0xd}
var _cape_sf: SpriteFrames
var _head_sf: SpriteFrames
var _cape_anim := "a001"

func _init() -> void:
	boss = true                       # ctor +0x3d = 1
	part_layer = 3
	min_rehit = 0.33   # Load: vt+0x2a4(0.33, 1): the player's attacks re-hit no faster than 0.33 s (host 0x82254240; CharacterAttack._rehit_for), CONFIRMED in the four DLC bosses 2026-11-10
	part_depth = 10000.0              # [0x8bf314e8] = 10000 (emulated)
	walker = true
	dying_state = S_DEATH
	wake_from = -1
	fx_anim = "a004"
	art_dir = -1
	state = S_SCAN
	fx_off = Vector2(0.0, -32.0)

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	want_players = true
	flags = 0x40000009
	set_gravity(true)
	p_ceil = true
	p_ceil_ofs = Vector2(0.0, -64.0)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-12.0, -16.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(12.0, -16.0)
	p_floor = true
	p_floor_ofs = Vector2(0.0, 4.0)
	terrain.add_foot(Vector2(0.0, -1.0))   # Load: host foot list = one point (0, -1) (flag +0x2ae -> 0x82243ac0), no head / wall lists
	for k in mach:
		mach[k] = {"mode": 0, "next": 0, "timer": -1.0, "vis": false, "changed": false}
	_cape_sf = OpdLoader.load_object(dir_path)
	_head_sf = OpdLoader.load_object(dir_path)
	cape = AnimatedSprite2D.new()
	cape.sprite_frames = _cape_sf
	cape.material = OpdLoader.make_material(dir_path)
	cape.centered = false
	cape.z_index = 0   # all parts layer 3 depth 10000 (equal): the tree order is the part order (demon 0, cape 1, head 2)
	add_child(cape)
	cape.frame_changed.connect(_place_parts)
	headspr = AnimatedSprite2D.new()
	headspr.sprite_frames = _head_sf
	headspr.material = OpdLoader.make_material(dir_path)
	headspr.centered = false
	headspr.z_index = 0
	add_child(headspr)
	_head_layer(2)   # Init: the head is layer 2 until it reaches -44 in state 1
	headspr.frame_changed.connect(_place_parts)
	_cape_sf.set_animation_loop("a001", true)
	cape.play("a001")
	_head_sf.set_animation_loop("a000", true)
	headspr.play("a000")
	_set_vis("demon", false)
	_set_vis("cape", false)
	_set_vis("head", false)
	_face(1.0 if facing >= 0 else -1.0)

func _init_state() -> void:   # Init 0x8bf11cb8
	_face(1.0 if facing >= 0 else -1.0)
	fx_mirror = false
	running = true

func _mirror() -> bool:   # the art faces left: mirrored when facing right
	return facing_f > 0.0

func _face(d: float) -> void:   # 0x8bf14fa8
	facing_f = d
	facing = int(d)
	dir = d
	_place_parts()
	_place_sprite()

func _head_layer(layer: int) -> void:   # part layer: 2 = behind the FG tiles (DrawOrder.layer_depth), 3 = with the other parts (tree order)
	if layer == 2:
		headspr.z_as_relative = false
		headspr.z_index = DrawOrder.layer_depth(2, 10000.0)
	else:
		headspr.z_as_relative = true
		headspr.z_index = 0

# Blink machine 0x8bf113e8 (setters 0x8bf100d8 / 0x8bf105b0 write {mode, next, timer}; the machine runs once per update): first, in mode 4 with timer >= 0: timer -= dt, at <= 0: timer 0,
# mode = next, next = 0. Then mode 1: visible, not changed; 2: visible + changed; 3: hidden; 4: visible = NOT visible (toggles every update), not changed; 0: nothing.
func _mode(part: String, mode: int, next := 0, timer := -1.0) -> void:
	var m: Dictionary = mach[part]
	m.mode = mode
	m.next = next
	m.timer = timer
	_machine_step(part, 0.0, false)   # the visuals follow at once for the steady modes (mode 4 toggles from the next update)

func _machine_step(part: String, dt: float, advance: bool) -> void:
	var m: Dictionary = mach[part]
	if advance and m.mode == 4 and m.timer >= 0.0:
		m.timer -= dt
		if m.timer <= 0.0:
			m.timer = 0.0
			m.mode = m.next
			m.next = 0
	match int(m.mode):
		1:
			m.vis = true
			m.changed = false
		2:
			m.vis = true
			m.changed = true
		3:
			m.vis = false
			m.changed = false
		4:
			if advance:
				m.vis = not m.vis
			m.changed = false
	vis[part] = m.vis
	_apply_vis()

func _set_vis(part: String, v: bool) -> void:   # mode 1 (shown) / 3 (hidden)
	_mode(part, 1 if v else 3)

func _blink_in(part: String, dur: float, next := 1) -> void:   # mode 4 for dur s, then `next` (the head after a teleport: 2 = hurt box on)
	mach[part].vis = false
	_mode(part, 4, next, dur)

func _blink_tick(dt: float) -> void:
	for k in mach:
		_machine_step(k, dt, true)

func _apply_vis() -> void:
	spr.visible = vis.demon
	cape.visible = vis.cape
	headspr.visible = vis.head

func _cape_play(a: String) -> void:
	_cape_anim = a
	_cape_sf.set_animation_loop(a, true)
	cape.play(a)
	_place_parts()

func _place_parts() -> void:
	if cape == null:
		return
	var m := _mirror()
	if cape.sprite_frames != null and cape.animation != &"":
		SpriteFlip.place(cape, _cape_sf.get_meta("offsets")[cape.animation][cape.frame], m, 0.0)
	if headspr.sprite_frames != null:
		var o: Vector2 = _head_sf.get_meta("offsets")["a000"][headspr.frame]
		SpriteFlip.place(headspr, o, m, 0.0)
		headspr.position += head_off

func _boxes_of(s: AnimatedSprite2D, frames: SpriteFrames, anim: String, off := Vector2.ZERO) -> Array:
	var out := []
	for b in HitCheck.frame_boxes(frames, anim, s.frame):
		out.append(SpriteFlip.box(b, position + off, _mirror(), 0.0))
	return out

# The host registers box 0 of ONE part (+0x4430, flags 0x40000009: hurt + contact, power ATK) and only while that part's machine reports `changed` (mode 2): form 1 = the head, form 2 = the
# demon (box 0 only, never the body box 1), form 0 / no mode 2 = none (part 3 is never shown).
func boxes() -> Array:
	if state == S_DEATH:
		return []
	if form == 1 and mach.head.changed:
		return _boxes_of(headspr, _head_sf, "a000", head_off).slice(0, 1)
	if form == 2 and mach.demon.changed:
		return _boxes_of(spr, sf, spr.animation).slice(0, 1)
	return []

# ---- targets / direction ----
func _dx() -> float:
	return _tp().x - position.x

func _to_right() -> int:
	return 1 if _dx() > 0.0 else 0

func _behind() -> bool:   # the target is behind the facing
	return (facing_f > 0.0 and _dx() < 0.0) or (facing_f < 0.0 and _dx() > 0.0)

func _col_x(c: int) -> float:
	return clampf(float(c) * 16.0 + left, left + 16.0, right - 16.0)

func _col_of(x: float) -> int:
	return int((x - left) / 16.0)

# ---- Think ----
func _run(dt: float) -> void:
	# pre-think: awake latch, other-room flag
	var tr := _room(_tp())
	if not awake and tr == _room(position):
		awake = true
	other_room = tr != _room(position)
	_blink_tick(dt)
	_head_physics(dt)
	_spiral(dt)
	if fling_pending and head_on:
		_set_vis("head", true)   # the head fling: mode 1 (shown, no box)
		head_v = Vector2(cos(float(fling_octant) * PI / 4.0), sin(float(fling_octant) * PI / 4.0)) * fling_speed
		fling_pending = false
	if running:   # +0x44d1: a state runs until it clears the flag, then the pick timer takes over
		match state:
			S_SCAN: _st_scan()
			S_APPEAR: _st_appear(dt)
			S_TELEPORT: _st_teleport(dt)
			S_DASH: _st_dash(dt)
			S_CAPE: _st_cape(dt)
			S_TRANSFORM: _st_transform(dt)
			S_HOPS: _st_hops(dt)
			S_TURN: _st_turn(dt)
			S_SPIRAL: _st_spiral(dt)
			S_LEAP: _st_leap()
			S_CAST: _st_cast(dt)
	_pick_timer(dt)

func _go(s: int) -> void:
	prev = state
	_enter(s)
	phase = 0
	timer = 0.0
	running = true

func _end() -> void:
	running = false

func _pick_timer(dt: float) -> void:   # 0x8bf148e8
	if running or not awake:
		return
	pick_t -= dt
	if pick_t > 0.0:
		return
	pick_t = PICK_WAIT
	match form:
		0: _go(S_APPEAR)
		1: _pick1()
		2: _pick2()

func _pick1() -> void:   # 0x8bf149b8
	if latch:
		_go(S_TRANSFORM)
		return
	var p := state
	if p == S_APPEAR or p == S_DASH:
		_go_cape()
	elif p == S_CAPE:
		var c := clampi(rng.randi_range(-2, cols + 2), 0, cols - 1)
		if c < 4 or c >= cols - 4:
			dir_byte = _to_right()
		else:
			dir_byte = 1 if float(c) * 16.0 + left < _tp().x else 0
		col = c
		target_x = _col_x(c)
		_go(S_TELEPORT)
	elif p == S_TELEPORT:
		var my_col := _col_of(position.x)
		var cond := (facing_f > 0.0 and my_col >= 4) or (facing_f < 0.0 and my_col <= cols - 5)
		if _behind() and cond and rng.randi_range(0, 9999) < (8000 if hard else 4000):
			col = 0 if facing_f > 0.0 else cols - 1
			target_x = _col_x(col)
			_go(S_DASH)
		else:
			_go_cape()
	else:
		_go_cape()

func _go_cape() -> void:
	volley = 0x11 if hard else 1
	_go(S_CAPE)

func _pick2() -> void:   # 0x8bf14c58
	dir_byte = _to_right()
	var r := rng.randi_range(0, 9999)
	var behind_d := (position.x - left) if facing_f > 0.0 else (right - position.x)
	var ahead_d := (right - position.x) if facing_f > 0.0 else (position.x - left)
	var ok := behind_d >= 64.0 and ahead_d >= 256.0
	if other_room:
		_go(S_CAST)
		return
	var p := state
	if p == S_TRANSFORM:
		_go(S_SPIRAL)
	elif p == S_HOPS or p == S_TURN:
		if r < 4000:
			_go(S_LEAP if ok else S_SPIRAL)
		elif ok and r < 6400:
			_go(S_SPIRAL)
		else:
			_generic2(p)
	elif p == S_SPIRAL:
		if ok and r < 4000:
			_go(S_LEAP)
		else:
			_generic2(p)
	elif p == S_LEAP:
		_go(S_TURN)
	else:
		_generic2(p)

func _generic2(p: int) -> void:   # p = min(2000 + |dx| x 15.625, 9500): r2 >= p -> turn (7), else hops (6), never hops twice in a row (-> spiral)
	var pr := minf(2000.0 + absf(_dx()) * 15.625, 9500.0)
	if float(rng.randi_range(0, 9999)) >= pr:
		_go(S_TURN)
	elif p == S_HOPS:
		_go(S_SPIRAL)
	else:
		hop_i = rng.randi_range(0, 4)
		_go(S_HOPS)

# ---- states ----
var scan_off := [0, 0, 0, 0]   # +0x4538 down, +0x4534 up, +0x453c left, +0x4540 right (int px offsets from the position)
var scan_req := false          # +0x275 probe request; the host answers it (+0x274) before the next update
var scan_pt := Vector2.ZERO    # +0x26c / +0x270 probe offset
var scan_frames := 0           # updates spent in phases 2..6 (test)

static func _t16(v: float) -> int:   # (int)v / 16 with C truncation toward zero (the DLL's sign-fixed shift)
	@warning_ignore("integer_division")
	return int(v) / 16

func _st_scan() -> void:   # 0x8bf12b08: one 16 px tile probe per update, its result read on the next update
	if phase >= 2:
		scan_frames += 1
	var hit_now := scan_req and (_solid(position + scan_pt) or scan_frames > 600)   # +0x274: the host's answer to the request of the last update (600: open test rooms)
	match phase:
		0:
			_mode("head", 3)
			phase = 1
		1:
			if terrain.in_air:
				return   # +0x258: wait for the spawn drop to land
			scan_off = [-32, -32, 0, 0]
			scan_req = false
			phase = 2
		2, 3, 4, 5:
			var k: int = phase - 2
			if hit_now:
				scan_req = false
				match phase:
					2: bottom = float(_t16(float(scan_off[0]) + position.y) * 16 - 1)
					3: top = float((_t16(float(scan_off[1]) + position.y) + 1) * 16)
					4: left = float((_t16(float(scan_off[2]) + position.x) + 1) * 16)
					5: right = float(_t16(float(scan_off[3]) + position.x) * 16 - 1)
				phase += 1
				return
			scan_req = true
			scan_off[k] += 16 if (k == 0 or k == 3) else -16
			var mid := int((scan_off[0] + scan_off[1]) / 2.0)   # phases 4 / 5 probe at the middle of the down / up hit offsets
			scan_pt = Vector2(0.0, scan_off[k]) if k < 2 else Vector2(scan_off[k], mid)
		6:
			cols = _t16(right - left + 15.0) + 1
			head_on = true
			_mode("head", 1)
			_end()
			pick_t = PICK_WAIT

func _st_appear(dt: float) -> void:   # 0x8bf12ea0: the head rises 44 px at 14.667 px/s, then the body blinks in 1.5 s
	match phase:
		0:
			_set_vis("head", true)
			head_off = Vector2.ZERO
			_head_layer(2)
			phase = 1
		1:
			head_off.y = maxf(head_off.y - HEAD_RISE_V * dt, -HEAD_RISE)
			_place_parts()
			if head_off.y <= -HEAD_RISE:
				_head_layer(3)
				_cape_play("a001")
				_blink_in("cape", 1.5)
				phase = 2
				timer = 0.0
		2:
			timer += dt
			if timer >= 1.5:
				form = 1
				_end()

func _st_teleport(dt: float) -> void:   # 0x8bf12f50
	match phase:
		0:
			_set_vis("cape", false)
			_set_vis("head", false)
			head_on = false
			var t_len := 1.0 if hard else 1.5
			timer = 0.0
			vel.x = (target_x - position.x) / t_len
			phase = 1
		1:
			timer += dt
			var t_len := 1.0 if hard else 1.5
			var wall := (r_wall_r != 0) if vel.x > 0.0 else (r_wall_l != 0)
			if timer >= t_len or wall:
				vel.x = 0.0
				position.x = target_x if not wall else position.x
				position.y = bottom
				_face(1.0 if dir_byte == 1 else -1.0)
				_cape_play("a002")
				head_on = true
				head_off = Vector2(0.0, -HEAD_RISE)
				_blink_in("cape", 1.0, 2)   # teleport blink-in mode 4 for 1.0 s, next = 2 (the head box comes on)
				_blink_in("head", 1.0, 2)
				phase = 2
				timer = 0.0
		2:
			timer += dt
			if timer >= 1.0:
				_end()

func _st_dash(dt: float) -> void:   # 0x8bf131b0
	match phase:
		0:
			_cape_play("a002")
			_set_vis("cape", true)
			_set_vis("head", true)
			vel.x = SPEED_DASH if target_x > position.x else -SPEED_DASH
			phase = 1
		1:
			var wall := (r_wall_r != 0) if vel.x > 0.0 else (r_wall_l != 0)
			if (vel.x > 0.0 and position.x >= target_x) or (vel.x < 0.0 and position.x <= target_x) or wall:
				vel.x = 0.0
				if not wall:
					position.x = target_x
				timer = 0.0
				phase = 2
		2:
			timer += dt
			if timer >= 1.0:
				_end()

func _st_cape(dt: float) -> void:   # 0x8bf13348
	match phase:
		0:
			vel.x = 0.0
			_mode("head", 2)   # head + cape mode 2 at the start of the cape attack: the head box is on
			_mode("cape", 2)
			_flick = false
			_cape_play("a003")
			phase = 1
			timer = 0.0
		1:   # until the anim reaches its step 4 (anim 3: 31 ticks on frame 3), then 0.3 s
			timer += dt
			if timer >= 31.0 / 60.0 + 0.3:
				phase = 2
				sub = 0
		2:
			_fan(sub)
			if hard and sub == 0 and (volley & 0x10) != 0:
				sub = 1
				phase = 3
				timer = 0.0
			else:
				phase = 4
				timer = 0.0
		3:
			timer += dt
			if timer >= 0.2:
				phase = 2
		4:   # 1.5 s later the head flickers, 0.5 s after the body is shown
			timer += dt
			if timer >= 1.5 and not _flick:   # 1.5 s after the volley the head goes into endless flicker (mode 4, timer -1) until another state writes a mode
				_flick = true
				_mode("head", 4, 0, -1.0)
			if timer >= 2.0:
				_cape_play("a002")
				_set_vis("cape", true)
				_end()

func _fan(k: int) -> void:   # 0x8bf15328: count 5 (Hard 7), set A boomerangs and set B arcs
	var n := 7 if hard else 5
	var odd := (volley & 1) != 0
	var a_first := not odd   # even: first volley A + B(-facing), second B(+facing); odd: first B(+facing), second A + B(-facing)
	var do_a := (k == 0) == a_first
	var o := position + Vector2(8.0 * facing_f, -32.0)
	for i in n:
		var u := float(i) / float(n - 1)
		if do_a:
			_fire(o, lerpf(171.0, 158.0, u), lerpf(500.0, 550.0, u), lerpf(200.0, 100.0, u), false, facing_f)
			_fire(o, lerpf(-50.0, -15.0, u), lerpf(700.0, 500.0, u), lerpf(100.0, 10.0, u), true, -facing_f)
		else:
			_fire(o, lerpf(-50.0, -15.0, u), lerpf(700.0, 500.0, u), lerpf(100.0, 10.0, u), true, facing_f)

func _fire(o: Vector2, deg: float, speed: float, par: float, type_b: bool, f: float) -> void:
	var a := deg_to_rad(deg)
	var w := (int(par) * 256) & 0xffff
	if type_b:
		w |= 0x80000000
	var spec := {"type": 0xb, "id": 6, "pos": o, "vel": Vector2(cos(a) * speed * f, -sin(a) * speed), "power": atk * 1.1, "flags": FLAGS_FAN, "word8": w, "mirror": facing_f < 0.0}
	shots.append(spec)
	shot_nodes.append(DllShotFcDraFire.emit(self, spec))

func _st_transform(dt: float) -> void:   # 0x8bf135b8
	match phase:
		0:
			vel.x = 0.0
			timer = 0.0
			phase = 1
			_set_vis("cape", true)
			_set_vis("head", false)
		1:
			timer += dt
			if timer >= 1.5:
				_set_vis("cape", false)
				_set_vis("head", false)
				head_on = false
				_anim(5, 1.0)
				_blink_in("demon", 1.0, 2)   # the demon box comes on at the end of the blink-in (mode 2)
				sparkles.clear()
				for i in 6:
					var a := TAU * float(i) / 6.0
					var s := Sprite2D.new()
					s.texture = load("res://assets/enemies_dlc/02/dll_fcdracula/fcdracula/frames/013.png")
					s.centered = false
					s.offset = Vector2(-8, -8)
					s.z_as_relative = false
					s.z_index = DrawOrder.FRONT   # layer 5 depth 25000
					add_child(s)
					sparkles.append({"node": s, "a": a})
				sparkle_t = 0.0
				phase = 2
				timer = 0.0
		2:
			timer += dt
			sparkle_t += dt
			for s in sparkles:
				var rad := 20.0 + 200.0 * sparkle_t
				s.node.position = Vector2(cos(s.a), sin(s.a)) * rad + Vector2(0.0, -32.0)
			if sparkle_t >= 0.5:
				for s in sparkles:
					s.node.queue_free()
				sparkles.clear()
			if timer >= 1.0:
				form = 2
				_end()

func _st_hops(dt: float) -> void:   # 0x8bf13888
	match phase:
		0:
			hop_bits = HOP_TABLE[hop_i]
			sub = 0
			phase = 1
		1:   # next hop
			var code := hop_bits & 3
			hop_bits >>= 2
			if code == 0 or code == 3:
				_anim(5, 1.0)
				_end()
				return
			move_sign = facing_f if code == 1 else -facing_f
			_anim(6, 1.0)
			sf.set_animation_loop("a006", false)
			spr.play("a006")
			spr.set_frame_and_progress(0, 0.0)
			vel.x = move_sign * (80.0 if code == 1 else 50.0)
			vel.y = -200.0
			phase = 2
			timer = 0.0
		2:   # airborne
			timer += dt
			var wall := (r_wall_r != 0) if vel.x > 0.0 else (r_wall_l != 0)
			if wall:
				vel.x = -vel.x
				move_sign = -move_sign
			if timer > 0.1 and vel.y >= 0.0 and not terrain.in_air:
				vel = Vector2.ZERO
				position.y = bottom if absf(position.y - bottom) < 8.0 else position.y
				_anim(8, 1.0)
				phase = 3
				timer = 0.0
		3:
			timer += dt
			if timer >= 0.2:
				_anim(5, 1.0)
				phase = 1

func _st_turn(dt: float) -> void:   # 0x8bf13b78: anim 6 once (17 + 27 ticks)
	if phase == 0:
		_face(1.0 if dir_byte == 1 else -1.0)
		sf.set_animation_loop("a006", false)
		spr.play("a006")
		spr.set_frame_and_progress(0, 0.0)
		timer = 0.0
		phase = 1
	else:
		timer += dt
		if timer >= 44.0 / 60.0:
			_end()

func _st_spiral(dt: float) -> void:   # 0x8bf13f30
	match phase:
		0:
			_face(1.0 if dir_byte == 1 else -1.0)
			sf.set_animation_loop("a009", false)
			spr.play("a009")
			spr.set_frame_and_progress(0, 0.0)
			timer = 0.0
			phase = 1
		1:   # anim 9 once (17 + 36 + 17 ticks)
			timer += dt
			if timer >= 70.0 / 60.0:
				timer = 0.0
				phase = 2
		2:
			timer += dt
			if timer >= (1.0 if hard else 1.5):
				_spiral_start(1 if hard else 0, 1, position + Vector2(8.0 * facing_f, -44.0))
				timer = 0.0
				phase = 3
		3:
			timer += dt
			if timer >= 0.5 and spiral_done:
				_anim(5, 1.0)
				_end()

func _st_leap() -> void:   # 0x8bf14100
	_face(1.0 if dir_byte == 1 else -1.0)
	_anim(11, 1.0)
	move_sign = -facing_f
	vel = Vector2(-facing_f * 120.0, -150.0)
	_end()

func _st_cast(dt: float) -> void:   # 0x8bf145f0
	match phase:
		0:
			_anim(9, 2.0)
			timer = 0.0
			phase = 1
		1:
			timer += dt
			if timer >= 0.5:
				var tp := _tp()
				_spiral_start(2, 0, Vector2(tp.x, tp.y - 48.0))
				phase = 2
		2:
			if spiral_done:
				_anim(5, 1.0)
				_end()

# ---- spiral emitter 0x8bf15558 / 0x8bf125b8 ----
func _spiral_start(mode: int, kind: int, center: Vector2) -> void:
	var c: int = [3, 3, 5][mode]
	var sp: float = [500.0, 600.0, 700.0][mode]
	var iv: float = [0.2, 0.15, 0.1][mode]
	var du: float = [3.0, 3.0, 2.0][mode]
	var om: float = [10.0531, 10.0531, 8.7965][mode]
	if facing_f > 0.0:
		om = -om
	spiral = {"mode": mode, "count": c, "speed": sp, "interval": iv, "duration": du, "omega": om, "angle": (PI * 0.5 if kind == 0 else 0.0), "t": 0.0, "acc": iv, "center": center}
	spiral_done = false

func _spiral(dt: float) -> void:
	if spiral_done or spiral.is_empty():
		return
	spiral.t += dt
	spiral.acc += dt
	if spiral.acc >= spiral.interval:
		spiral.acc -= spiral.interval
		for i in spiral.count:
			var t: float = spiral.angle + TAU * float(i) / float(spiral.count)
			var spec := {"type": 0xb, "id": 7, "pos": spiral.center + Vector2(2.0 * sin(t), -2.0 * cos(t)), "vel": Vector2(sin(t), -cos(t)) * spiral.speed, "power": atk * 1.2, "flags": FLAGS_RING, "word8": 0x80000000 if spiral.mode == 2 else 0}
			shots.append(spec)
			shot_nodes.append(DllShotFcDraMaku.emit(self, spec))
		spiral.angle += spiral.omega * dt
	if spiral.t >= spiral.duration:
		spiral_done = true

# ---- hit / HP trigger 0x8bf15068 ----
# 0x82246df0 stores per hit: +0x1b4 = unit vector (the attack's own +0x20 vector, else unit(victim region centre - attacker region centre)), +0x1cc = the attack object's +0x18 (knock speed,
# floor 0). The trigger (form 1, HP <= 60 %) sets HP to exactly 60 % and CLEARS the dead byte: a killing blow in form 1 does not kill.
func receive_hit(power: float, fl := 0, dragon_helm: Array = [], berserker: Array = []) -> float:
	awake = true
	var pre := hp
	var guard := form == 1 and not latch
	_guard_kill = guard   # the base must not kill: the DLL trigger decides (a killing blow in form 1 does not kill)
	var d := super.receive_hit(power, fl, dragon_helm, berserker)
	_guard_kill = false
	if guard:
		hp = clampf(pre - d, 0.0, max_hp)
	if guard and hp <= TRIGGER * max_hp:
		hp = TRIGGER * max_hp   # clamped to exactly 60 %
		latch = true
		var bs := _boxes_of(headspr, _head_sf, "a000", head_off)
		var vc: Vector2 = bs[0].get_center() if not bs.is_empty() else position
		var v := hit_vec if hit_vec != Vector2.ZERO else ((vc - hit_from) if hit_from != Vector2.INF else (position - _tp()))   # the region's own +0x20 vector first
		fling_octant = _octant(v)
		fling_speed = clampf(hit_knock, 100.0, 500.0)
		fling_pending = true
	hit_from = Vector2.INF
	hit_knock = 0.0
	hit_vec = Vector2.ZERO
	return d

func kill() -> void:
	if _guard_kill:
		return
	super.kill()

func _octant(v: Vector2) -> int:   # 0x8bf15068 (y down: 0 right, 2 down, 4 left, 6 up): the attack's unit vector -> octant, |x| < 1e-5 -> the diagonal fallback along the facing
	var n := v.normalized()
	var x := n.x
	var y := n.y
	if absf(x) < 1e-5:
		x = -0.7071 * facing_f
		y = 0.7071 if y > 0.0 else -0.7071
	var c := x / sqrt(x * x + y * y)
	if absf(c) > 0.92388:
		return 0 if x > 0.0 else 4
	if absf(c) <= 0.38268:
		return 2 if y > 0.0 else 6
	if x > 0.0:
		return 1 if y > 0.0 else 7
	return 3 if y > 0.0 else 5

# head physics 0x8bf12380: gravity 9.81 per update, bounce at the room edges (x -0.7, y -0.6), settle when the rebound vy lies in [-11.772, 0)
func _head_physics(dt: float) -> void:
	if not latch or head_settled or not head_on:
		return
	head_v.y += 9.81 * dt * 60.0
	head_off += head_v * dt
	var w := position + head_off
	var bounced := false
	if w.y >= bottom:
		head_off.y = bottom - position.y
		head_v.y *= -0.6
		bounced = true
	if w.y <= top:
		head_off.y = top - position.y
		head_v.y *= -0.6
	if w.x <= left or w.x >= right:
		head_off.x = clampf(w.x, left, right) - position.x
		head_v.x *= -0.7
	if bounced and head_v.y >= -11.772 and head_v.y < 0.0:
		head_settled = true
		head_v = Vector2.ZERO
		_blink_in("head", 1.0, 3)   # flicker 1.0 s, then hidden
		head_on = false   # (the head stays out of the fight afterwards: no box in form 1 once it has settled)
	_place_parts()

func _on_death() -> void:
	death_flag = true

func _dying() -> void:   # 0x8bf147c8
	if not entered:
		for k in ["demon", "cape", "head"]:
			_set_vis(k, false)
		head_on = false
		terrain.clear()
		set_gravity(false)
	super._dying()

func fight_started_3e() -> bool:   # DLL +0x3e: pre-think 0x8bf12268 raises it with the room latch; +0x3f after the 1.0 s bossfire of state 11
	return awake

func defeated_3f() -> bool:   # DLL +0x3f
	return done

func _reset() -> void:
	super._reset()
	state = S_SCAN
	form = 0
	latch = false
	awake = false
	running = false
	head_settled = false
	head_off = Vector2.ZERO
	spiral_done = true
	pick_t = PICK_WAIT
	for k in ["demon", "cape", "head"]:
		_set_vis(k, false)
	spr.visible = false
