# Dracula form 3 (class `DRA3`, the winged demon; ctor 0x82281580, vtable 0x821e2478; docs/enemies/DRA3.md, RE pass 2 2026-11-09 Opus). Built 2026-11-10 (Sonnet).
# Think 0x82284478 over S0 start, S1 idle (picker 0x82285360 + decision 0x8228c1d8), S2 claw thrusts, S3 claw web, S4 / S5 strafe, S6 charm, S7 Demonic Megiddo, S8, S9 fireballs,
# S10 hunting pillars, S11 immunity, S12 death. Floats (no gravity). P = the body pivot; frames 22..37 share the pivot (128, 128) = the body assembled at P (parts 1..7).
# Draw (RE pass 3, applied 2026-11-10): body part 0 (anim 0) is never drawn; the wings are the DRA3_wing mesh (`DraculaWingMesh`, folded by the two sway oscillators; the grow-in mesh in S0);
# hands follow the shoulder frame (table 0x828f6184); the claw arms are 10 frame-16 beads per claw; S3 tip markers (part 15, additive); magic circles (p_com00 anim 5, additive, front);
# the death is the S12 timeline (white fade, p_x1dr00 frame 11 as a 64 x 64 cell crumble, camera shake). Frame 53 is never drawn.
# Shots (RE pass 4, built 2026-11-10 pass 4): the web + flying copies (dracula_web.gd / dracula_web_copy.gd), the charm ring of 16 hearts (dracula_charm.gd / dracula_heart.gd), the S8 ray fan
# (dracula_ray_fan.gd), Demonic Megiddo (dracula_megiddo.gd), Thor's Hammer + bolts (dracula_thor.gd), the S7 Hard six pillars, the S9 Hard row point, the S4 / S5 wing gusts (dracula_gust.gd),
# the death's camera focus (PlayerCamera.focus / release), boss music fade-out and non-boss clear at 1 s. INFERRED / unread (DRA3.md): the type-A attacker meaning (the hit flags only: elements 0..2), Thor's Hammer object (0x82568508: not drawn, no region),
# the bolt trail snapshot / pass offsets / spark. Built to RE pass 5: charm hold (possession flag + sparkle emitter), ray fan power = ATK, Megiddo dome tables, Thor bolt strips.
class_name DraculaForm3 extends EnemyBase

enum {S_START, S_IDLE, S_CLAWS, S_WEB, S_STRAFE_R, S_STRAFE_L, S_CHARM, S_MEGIDDO, S_S8, S_FIRE, S_HUNT, S_IMMUNE, S_DEATH}

const ARENA_X := 320.0
const PART_ANIMS := [10, 11, 12, 13, 14, 15, 16]   # parts 1..7 (frames 22..37)
const HOMES := [Vector2(-18, 18), Vector2(24, -20), Vector2(-24, -20)]
const REACH := 240.0
const RETURN_SPEED := 120.0
const CLAW_RANGE := 120.0

var players: Array = []
var room_at: Callable = Callable()
var spawn_shot: Callable = Callable()

var sub := 0
var t := 0.0
var tm := 0.0                  # +0xf668 timer
var phase := 0
var clock_a := 0.0
var clock_b := 0.0
var sway_on := true
var bob_phase := 0.0
var room0 := 0
var imm_a := false             # +0xf6f0
var imm_b := false             # +0xf6f1
var imm_t := 0.0               # +0xf6ec
var nd_cd := 0.0               # +0xf71c voice cooldown
var nd_ready := true
var hit_part := -1
var charm_t := 0.0
var charm_target: Node2D = null
var hunt_target: Node2D = null
var hunt_t := 0.0
var latch := ""
var final_done := false
var fade := 0.0
var voice_t := 0.0
var counter := 0
var web: DraculaWeb = null
var charm_shot: DraculaCharm = null
var charm_sparkles: DraculaCharm.Sparkles = null
var gust_t := 0.0
var cam_mode_saved := 0
var focus_hook: Callable = Callable()      # tests: (point, mode, time)
var release_hook: Callable = Callable()    # tests: (mode, time)
var clear_hook: Callable = Callable()      # tests: replaces the stage walk of the non-boss clear
var cleared_count := 0
var tip_marker: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]   # S3 markers: fixed at the latch (tip + (0, 8))
var s3_base_up := false
var parts: Array = []
var mesh: DraculaWingMesh = null
var beads: Array = []              # [claw][i] frame-16 sprites (0x82289540)
var claw_front := [false, false, false]   # S2: the reaching claw's tip depth +20 (in front of the body)
var markers: Array = []            # part 15 (anim 0x12, additive): the S3 tip markers (0x82289680)
var markers_on := false
var sway_val := [0.0, 0.25]        # +0xf68c / +0xf698 (ctor 0x82281580: sway1 0, sway2 0.25)
var sway_clk := [0.0, 0.0]         # +0xf694 / +0xf6a0
var sway_dir := [0, 0]             # +0xf690 / +0xf69c (0 = going down)
var sway_amp := 1.0                # +0xf6a4
var circles: Array = []
var grid: DraculaCellGrid = null
var fader: ColorRect = null
var fader_layer: CanvasLayer = null
var fader_a := 0.0
var fader_rate := 0.0
var fader_target := 0.0
var death_t2 := 0.0
var shake_hook: Callable = Callable()
static var _com00_sf_ready := false
var wing_l: DeathPart = null
var wing_r: DeathPart = null
var hand_l: DeathPart = null
var hand_r: DeathPart = null
var claws: Array = []
var claw_home: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var claw_tip: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var claw_v: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var claw_goal: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var claw_goal_home: Array = [false, false, false]
var trail: AfterimageTrail = null
var _s8_target := Vector2.ZERO

func _init() -> void:
	art_dir = -1
	boss = true
	own_move = true

func _pivot_x() -> float:
	return 0.0

func setup(dir: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir, enemy_json, p_target, is_hard)
	sf = DraculaFx.frames3()
	spr.sprite_frames = sf
	spr.material = DraculaFx.mat3()
	spr.visible = false
	var m := DraculaFx.mat3()
	mesh = DraculaWingMesh.new()   # behind every part: depth obj - 65.536 (0x828f6158), layer 3
	mesh.z_index = 0
	add_child(mesh)
	for a in PART_ANIMS:   # parts 1..7 (part 0 = the whole silhouette, never shown: Init 0x82282c18)
		var p := DeathPart.make(sf, m, 1.0, 1)
		add_child(p)
		p.visible = true
		p.play_anim(a, true, true)
		parts.append(p)
	wing_l = _mk(m, 2)
	wing_r = _mk(m, 2)
	wing_r.mirror = true
	wing_l.extra = Vector2(-60, 15)
	wing_r.extra = Vector2(60, 15)
	hand_l = _mk(m, 4)
	hand_r = _mk(m, 4)
	hand_r.mirror = true
	hand_l.extra = Vector2(-85, 0)
	hand_r.extra = Vector2(85, 0)
	hand_l.play_anim(3, true, true)
	hand_r.play_anim(3, true, true)
	wing_l.play_anim(6, false, true)
	wing_r.play_anim(6, false, true)
	for k in 3:
		var c := _mk(m, 3)
		c.play_anim(7, true, true)
		claws.append(c)
		var row := []
		for i in 10:
			var b := DeathPart.make(sf, m, 1.0, 3)
			add_child(b)
			b.show_frame(16)
			row.append(b)
		beads.append(row)
	var am := OpdLoader.make_material(DraculaFx.DIR3, OpdLoader.BLEND_ADD)   # part 15 / 16: sprite blend 1 = additive
	for k in 3:
		var mk := DeathPart.make(sf, am, 1.0, 6)
		add_child(mk)
		markers.append(mk)
	trail = AfterimageTrail.new()
	trail.z_index = -1
	add_child(trail)
	trail.setup(sf, 10, m)
	modulate.a = 1.0
	visible = false

func _mk(m: Material, z: int) -> DeathPart:
	var p := DeathPart.make(sf, m, 1.0, z)
	add_child(p)
	p.visible = true
	return p

func _se(id: int) -> void:
	SePlayer.play(id, position)

func _cue(c: String) -> void:
	SePlayer.play_cue(c, position)

func _plist() -> Array:
	var out := []
	for p in (players if not players.is_empty() else ([target] if target != null else [])):
		if is_instance_valid(p):
			out.append(p)
	return out

func _tpt() -> Vector2:
	if target != null and is_instance_valid(target):
		return _pt_of(target)
	return position

func _room(p: Vector2) -> int:
	return int(room_at.call(p)) if room_at.is_valid() else 0

func _in_room(p: Vector2) -> bool:
	return not room_at.is_valid() or _room(p) == room0

func _solid(p: Vector2) -> bool:
	return is_solid.is_valid() and bool(is_solid.call(p))

func _init_state() -> void:   # 0x82282c18
	state = S_START
	room0 = _room(position)
	_home_all()

func _home_all() -> void:
	for k in 3:
		claw_home[k] = position + HOMES[k]
		claw_tip[k] = claw_home[k]

func activate() -> void:   # 0x82282660 start: shown, active
	active = true
	visible = true

func start_from(pos: Vector2, _face: int) -> void:
	position = pos
	visible = true
	modulate.a = 1.0
	fade = 0.0
	room0 = _room(position)
	state = S_START
	sub = 0
	t = 0.0
	_home_all()

func _to(s: int) -> void:   # 0x82281d60
	state = s
	sub = 0
	t = 0.0
	tm = 0.0
	gust_t = 0.0

# ---- walls / rooms
func _wall_dist(from: Vector2, s: float) -> float:
	var x := 0.0
	while x < 2048.0:
		if _solid(from + Vector2(s * x, 0)):
			return x
		x += 4.0
	return 2048.0

# ---- decision 0x8228c1d8
func _held() -> bool:
	return charm_t > 0.0

func _woman() -> Node2D:   # 0x8228cef8: a living female character in the room who is not held (vt+0x248 = CharacterDef.slide_se2)
	for p in _plist():
		if bool(p.get("dead")) or p == charm_target and _held():
			continue
		if "def" in p and p.def != null and bool(p.def.slide_se2) and _in_room(_pt_of(p)):
			return p
	return null

func _immune() -> bool:
	return imm_a or imm_b

func _strafe() -> int:
	var dr := _wall_dist(position + Vector2(0, -64), 1.0)
	var dl := _wall_dist(position + Vector2(0, -64), -1.0)
	return S_STRAFE_R if dr > dl else S_STRAFE_L

func decide() -> int:
	var r := rng.randi() % 10
	var f := float(rng.randi() % 11) * 0.1
	if not _immune() and hp < max_hp * 0.5 and r < 3:
		return S_IMMUNE
	if _held():
		return S_FIRE if r < 5 else (S_MEGIDDO if r >= 8 else S_S8)
	if r < 2:
		if position.y <= _tpt().y:
			return _strafe()
		return S_CLAWS if rng.randi() % 10 < 5 else S_WEB
	if r == 2:
		return S_HUNT
	if r == 3:
		return S_FIRE
	if r == 4:
		if not _immune():
			return S_IMMUNE
		return S_FIRE if f < 0.25 else (S_MEGIDDO if f < 0.5 else (S_S8 if f < 0.75 else S_WEB))
	if r == 5:
		return S_MEGIDDO if f < 0.5 else S_S8
	if r == 6:
		if _woman() != null and f < 0.5:
			return S_CHARM
		return S_MEGIDDO if (float(rng.randi() % 11) * 0.1) < 0.5 else S_S8
	if _woman() != null and f < 0.5:
		return S_CHARM
	return S_WEB

func _picker(dt: float) -> void:   # 0x82285360
	match phase:
		0:
			clock_a += dt
			clock_b += dt
			if clock_a > 1.0:
				clock_a = 0.0
				phase = 1
			if clock_b > 2.0:
				phase = 2
		1:
			clock_b += dt
			if target == null or not is_instance_valid(target):
				phase = 0
			elif absf(position.x - ARENA_X) > 64.0:
				phase = 0
				clock_b = 0.0
				_to(_strafe())
			elif (_tpt() - position).length() >= 128.0:
				phase = 0
			else:
				phase = 2
		2:
			_to(decide())
			phase = 0
			clock_b = 0.0

# ---- claws 0x82288c18 / 0x82289020
func _claw_aim(k: int, tgt: Vector2, spd: float) -> void:
	var d: Vector2 = tgt - claw_home[k]
	var dir: Vector2 = d.normalized() if d.length() > 0.001 else Vector2.ZERO
	claw_goal[k] = tgt if d.length() <= CLAW_RANGE else claw_home[k] + dir * CLAW_RANGE
	claw_goal_home[k] = false
	claw_v[k] = dir * spd

func _claw_return(k: int, spd: float) -> void:
	var d: Vector2 = claw_home[k] - claw_tip[k]
	claw_goal[k] = claw_home[k]
	claw_goal_home[k] = true
	claw_v[k] = (d.normalized() * spd) if d.length() > 4.0 else Vector2.ZERO

func _claw_arrived(k: int) -> bool:
	return claw_v[k] == Vector2.ZERO

func _claw_move(dt: float) -> void:
	for k in 3:
		if claw_goal_home[k]:
			var d: Vector2 = claw_home[k] - claw_tip[k]
			if d.length() > 4.0 and claw_v[k] != Vector2.ZERO:
				claw_v[k] = d.normalized() * claw_v[k].length()
		if claw_v[k] != Vector2.ZERO:
			claw_tip[k] += claw_v[k] * dt
			if claw_tip[k].distance_to(claw_goal[k]) < 4.0:
				claw_tip[k] = claw_goal[k]
				claw_v[k] = Vector2.ZERO
			elif not claw_goal_home[k] and claw_tip[k].distance_to(claw_home[k]) > CLAW_RANGE:
				claw_v[k] = Vector2.ZERO
		var c: DeathPart = claws[k]
		c.extra = claw_tip[k] - position
		c.place()

func _claws_home() -> bool:
	for k in 3:
		if claw_tip[k].distance_to(claw_home[k]) > 4.0:
			return false
	return true

func _claw_anim(k: int, n: int, speed := 1.0) -> void:
	var c: DeathPart = claws[k]
	c.play_anim(n, n == 7, true)
	c.speed_scale = speed

# ---- wings / hands
func _open() -> void:
	wing_l.play_anim(5, false, true)
	wing_r.play_anim(5, false, true)
	hand_l.play_anim(4, false, true)
	hand_r.play_anim(4, false, true)

func _close() -> void:
	wing_l.play_anim(6, false, true)
	wing_r.play_anim(6, false, true)
	hand_l.play_anim(3, true, true)
	hand_r.play_anim(3, true, true)

func _wings_done() -> bool:
	return not wing_l.busy and not wing_r.busy

func _think(dt: float) -> void:
	nd_cd = maxf(nd_cd - dt, 0.0)
	_tick_charm(dt)
	if imm_t > 0.0:
		imm_t -= dt
		if imm_t <= 0.0:
			imm_a = false
			imm_b = false
			trail.stop()
	match state:
		S_START: _s_start(dt)
		S_IDLE:
			tm = maxf(tm - dt, 0.0)
			_picker(dt)
		S_CLAWS: _s_claws(dt)
		S_WEB: _s_web(dt)
		S_STRAFE_R, S_STRAFE_L: _s_strafe(dt)
		S_CHARM: _s_charm(dt)
		S_MEGIDDO: _s_megiddo(dt)
		S_S8: _s_s8(dt)
		S_FIRE: _s_fire(dt)
		S_HUNT: _s_hunt(dt)
		S_IMMUNE: _s_immune(dt)
		S_DEATH: _s_death(dt)
	if state != S_DEATH:
		position += vel * dt
	if sway_on and state != S_DEATH:   # bob 0x82288df8
		bob_phase = fposmod(bob_phase + 4.0 * dt, TAU)
		position.y += -0.25 * sin(bob_phase) * dt * 60.0
	if state != S_CLAWS and state != S_WEB:
		for k in 3:
			claw_home[k] = position + HOMES[k]
			if claw_v[k] == Vector2.ZERO and state != S_DEATH and not claw_goal_home[k]:
				pass
	if _claws_idle():
		for k in 3:
			claw_tip[k] = claw_home[k]
	_claw_move(dt)
	_sway_tick(dt)
	_hands_from_wings()
	for p in parts:
		(p as DeathPart).extra = Vector2.ZERO
		p.place()
	for w in [wing_l, wing_r, hand_l, hand_r]:
		w.place()
	_update_links()
	_update_mesh()
	_aux()
	if imm_t > 0.0:
		trail.record(global_position, false, 0.0)

func _claws_idle() -> bool:
	if state == S_CLAWS or state == S_WEB or state == S_DEATH:
		return false
	if state == S_FIRE and sub >= 1:
		return false
	for k in 3:
		if claw_v[k] != Vector2.ZERO:
			return false
		if claw_goal_home[k] and claw_tip[k].distance_to(claw_home[k]) > 4.0:
			return false
	return true

# ---- sway oscillators (Think tail): down by amp x 0.68 x sin^2(t + pi/2) dt to -0.25, then up by amp x 1.5 x sin(t + pi/2) dt to 0.25, the clock reset at each turn.
# Start state (ctor 0x82281580, pass 4): sway1 = 0, sway2 = 0.25, clocks 0, direction bytes 0 (going down), amp 1.0.
func _sway_tick(dt: float) -> void:
	for i in 2:
		sway_clk[i] += dt
		var ph := sin(sway_clk[i] + PI * 0.5)
		if sway_dir[i] == 0:
			sway_val[i] -= sway_amp * 0.68 * ph * ph * dt
			if sway_val[i] <= -0.25:
				sway_val[i] = -0.25
				sway_dir[i] = 1
				sway_clk[i] = 0.0
		else:
			sway_val[i] += sway_amp * 1.5 * ph * dt
			if sway_val[i] >= 0.25:
				sway_val[i] = 0.25
				sway_dir[i] = 0
				sway_clk[i] = 0.0

const HAND_FRAME := {11: Vector2(85, 0), 12: Vector2(75, 20), 13: Vector2(60, 27), 14: Vector2(30, 20), 15: Vector2(15, 5)}   # table 0x828f6184

func _frame_id(p: DeathPart) -> int:
	var st: Array = sf.get_meta("steps").get(p.animation, [])
	return int(st[p.frame]) if p.frame < st.size() else -1

## 0x82289250: the hand (13 / 14) takes its offset from the current frame of the wing part (8 / 9); hand 13 (left) uses -x.
func _hands_from_wings() -> void:
	for pr in [[wing_l, hand_l, -1.0], [wing_r, hand_r, 1.0]]:
		var f := _frame_id(pr[0])
		if HAND_FRAME.has(f):
			var o: Vector2 = HAND_FRAME[f]
			(pr[1] as DeathPart).extra = Vector2(pr[2] * o.x, o.y)

## 0x82289398 / 0x82289540 / 0x82289680: the claw arm = 10 frame-16 beads from the home to the tip (home + dir x |d| x 0.1 i, i = 0..9), hidden when tip = home; the S3 tip markers.
func _update_links() -> void:
	for k in 3:
		var a: Vector2 = claw_home[k]
		var d: Vector2 = claw_tip[k] - a
		var show := d.length() > 0.01 and state != S_DEATH
		for i in 10:
			var b: DeathPart = beads[k][i]
			b.visible = show
			if show:
				b.extra = a + d * (0.1 * float(i)) - position
				b.z_index = (5 if i >= 1 else 3) if claw_front[k] else 3   # S2: tip depth +20 puts the arm (beads 1..9) and the claw in front of the body
				b.place()
		var c: DeathPart = claws[k]
		c.z_index = 5 if claw_front[k] else 3
	for k in 3:
		var mk: DeathPart = markers[k]
		var on := markers_on and state != S_DEATH
		if on and not mk.visible:
			mk.play_anim(0x12, true, true)
		mk.visible = on
		if on:
			mk.extra = tip_marker[k] - position   # fixed at the latch (tip + (0, 8)), not following (0x82285ed8)
			mk.place()

func _update_mesh() -> void:
	mesh.visible = state != S_DEATH or sub < 3
	mesh.growing = state == S_START
	mesh.sway1 = sway_val[0]
	mesh.sway2 = sway_val[1]
	mesh.queue_redraw()

# ---- magic circle 0x8228d3d0(speed, DRA3, point, -, kind, &colour) (RE pass 7 C, 8 call sites; CONFIRMED): a p_com00 effect (anim 5 at `speed`, layer 5 front, additive), always at P (`addi r4, r31, 0x58`
# at every site); `kind` = the p_com00 palette row of anim 5 (sprite +0x54; kind 0 = the plain palette), the colour word is RGBA (low byte alpha). No box. Call table: S6 charm start kind 0 colour
# 0xff00ffff = magenta (R 255, B 255), S7 Megiddo 4, S8 ray fan 0, S9 start 2, S9 normal latch (cast fireballs) 2, S9 Hard latch (Thor's Hammers) 0, S10 start 2 at speed 5, S10 each hunting pillar 2
# (colour white, speed 1 elsewhere); S11 makes none.
static var _circle_mats := {}

static func circle_material(kind: int) -> ShaderMaterial:   # additive com00; kind != 0 shifts every texel's palette row (shift_all, as the charm sparkles)
	if not _circle_mats.has(kind):
		var m := OpdLoader.make_material(FxSprite.DIR, OpdLoader.BLEND_ADD)
		if m != null and kind != 0:
			m.set_shader_parameter("shift_all", true)
			m.set_shader_parameter("palette_offset", kind)
		_circle_mats[kind] = m
	return _circle_mats[kind]

func _circle(speed := 1.0, colour := Color.WHITE, kind := 0) -> void:
	var par := get_parent()
	if par == null:
		return
	var fx := FxSprite.spawn(par, 5, position)
	if fx == null:
		return
	var cm := circle_material(kind)
	if cm != null:
		fx.material = cm
	fx.z_index = DrawOrder.FRONT
	fx.speed_scale = speed
	fx.modulate = colour
	fx.set_meta("kind", kind)
	circles = circles.filter(func(c): return is_instance_valid(c))
	circles.append(fx)

# ---- S0 start
func _s_start(dt: float) -> void:
	fade = minf(fade + dt, 1.26)   # 0x82285820: k1 0 -> 0.25 (the wings grow from P), then k1 -> 1 and k2 0 -> 1 (1 s) -> S1
	mesh.k1 = minf(fade, 0.25) if fade < 0.25 else minf(fade, 1.0)
	mesh.k2 = clampf(fade - 0.25, 0.0, 1.0) if fade >= 0.25 else 0.0
	if fade > 1.25:
		mesh.k1 = 1.0
		mesh.k2 = 1.0
		_to(S_IDLE)
		phase = 0

# ---- S2 claw thrusts
func _s_claws(dt: float) -> void:
	match sub:
		0:
			sway_on = false
			vel = Vector2.ZERO
			_claw_anim(0, 8, 2.0)
			_claw_aim(0, _tpt(), REACH)
			claw_front[0] = true
			_cue("SE_EN_SOCCERBOY_KICK")
			t = 0.0
			sub = 1
		1:
			t += dt
			if t > 0.25:
				(claws[0] as DeathPart).play_anim(9, false, true)
				(claws[0] as DeathPart).speed_scale = 1.5
				_claw_anim(1, 8, 2.0)
				_claw_aim(1, _tpt(), REACH)
				claw_front[1] = true
				_cue("SE_EN_SOCCERBOY_KICK")
				t = 0.0
				sub = 2
		2:
			t += dt
			if t > 0.25:
				(claws[1] as DeathPart).play_anim(9, false, true)
				_claw_anim(2, 8, 2.0)
				_claw_aim(2, _tpt(), REACH)
				claw_front[2] = true
				_cue("SE_EN_SOCCERBOY_KICK")
				t = 0.0
				sub = 3
		3:
			t += dt
			if t > 1.0 and _claw_arrived(0) and _claw_arrived(1) and _claw_arrived(2):
				for k in 3:
					_claw_return(k, RETURN_SPEED)
					claw_front[k] = false   # the return resets the tip depth (0x82285a30)
				(claws[2] as DeathPart).play_anim(9, false, true)
				sub = 4
		4:
			if _claws_home():
				for k in 3:
					_claw_anim(k, 7)
				sway_on = true
				_to(S_IDLE)
				phase = 0

# ---- S3 claw web
func _s_web(dt: float) -> void:
	match sub:
		0:
			sway_on = false
			vel = Vector2.ZERO
			# 0x82285ed8 (pass 4, CONFIRMED): rand(0, 1000) < 500 -> b = (0, 60), claws at P + b, P + R(-120 deg) b, P + R(+120 deg) b (a triangle pointing down); else b = (0, -45),
			# claw 0 at P + b, claw 1 at P + R(+120 deg) b, claw 2 at P + R(-120 deg) b (pointing up); R = 0x8222ada8 (x' = x c - y s, y' = x s + y c; the side claws' order INFERRED)
			s3_base_up = rng.randi() % 1000 >= 500
			var base := Vector2(0, -45) if s3_base_up else Vector2(0, 60)
			var sgn := 1.0 if s3_base_up else -1.0
			var pts := [base, base.rotated(sgn * TAU / 3.0), base.rotated(-sgn * TAU / 3.0)]
			for k in 3:
				_claw_aim(k, position + (pts[k] as Vector2), REACH)
				_claw_anim(k, 8, 1.0)
			_cue("SE_EN_SOCCERBOY_KICK")
			sub = 1
		1:
			if _claw_arrived(0) and _claw_arrived(1) and _claw_arrived(2):   # 0x8228e488 tested for all three claws
				for k in 3:
					tip_marker[k] = claw_tip[k] + Vector2(0, 8)
				markers_on = true   # tip markers at each tip + (0, 8)
				latch = "web"
				t = 0.0
				sub = 2
		2:
			t += dt
			if t > 5.0:
				if web != null and is_instance_valid(web):
					web.end()
				web = null
				markers_on = false
				for k in 3:
					_claw_anim(k, 9, 1.5)
					_claw_return(k, 60.0)
				sub = 3
		3:
			if _claws_home():
				for k in 3:
					_claw_anim(k, 7)
				sway_on = true
				_to(S_IDLE)
				phase = 0

# ---- S4 / S5 strafe
static var _gust_mat: ShaderMaterial = null

## 0x8228d530(DRA3, side): a smear copy of the shoulder part's and the hand part's current frame (S4: parts 8 + 13 = left, S5: parts 9 + 14 = right)
func _gust(right: bool) -> void:
	if _gust_mat == null:
		_gust_mat = OpdLoader.make_material(DraculaFx.DIR3, OpdLoader.BLEND_ADD)
	for pr in ([wing_l, hand_l] if right else [wing_r, hand_r]):
		DraculaGust.spawn(self, pr, _gust_mat, self)

func _s_strafe(dt: float) -> void:
	var right := state == S_STRAFE_R
	var wing: DeathPart = wing_l if right else wing_r
	gust_t += dt   # a gust every 0.05 s from the state start to its end (S4 / S5 listings)
	while gust_t >= 0.05:
		gust_t -= 0.05
		_gust(right)
	match sub:
		0:
			t += dt
			if t > 1.0:
				vel = Vector2(240.0 if right else -240.0, 0.0)
				wing.play_anim(5, false, true)
				_cue("SE_BS_MENAS_CHOP")
				sub = 1
		1:
			t += dt
			vel.x = move_toward(vel.x, 0.0, 240.0 * dt)
			if t > 1.8:
				vel = Vector2.ZERO
				wing.play_anim(6, false, true)
				sub = 2
		2:
			if not wing.busy:
				_to(S_IDLE)
				phase = 0

# ---- gliding states (7 / 8 / 10)
func _glide_start() -> void:
	vel = Vector2(ARENA_X - position.x, 0.0)

func _glide_done() -> bool:
	if absf(position.x - ARENA_X) < 8.0:
		vel = Vector2.ZERO
		return true
	return false

# ---- S6 charm
func _s_charm(dt: float) -> void:
	match sub:
		0:
			vel = Vector2.ZERO
			_circle(1.0, Color8(255, 0, 255), 0)   # kind 0, colour 0xff00ffff = RGBA magenta
			t = 0.0
			sub = 1
		1:
			t += dt
			if t > 1.0:
				wing_l.play_anim(5, false, true)
				wing_r.play_anim(5, false, true)
				sub = 2
		2:
			if _wings_done():
				hand_l.play_anim(4, false, true)
				hand_r.play_anim(4, false, true)
				latch = "charm"
				t = 0.0
				sub = 3
		3:
			t += dt
			if t > 1.0 and charm_shot != null and is_instance_valid(charm_shot):
				charm_shot.release()   # +0x164 = 2: the 16 hearts fly outward
			if t > 2.0:
				_close()
				sub = 4
		4:
			if _wings_done():
				_to(S_IDLE)
				phase = 0

func _on_grab(p: Node2D) -> void:   # 0x82281f40: the female character is held for 12.5 + 2.5 s: possession flag +0x93c = 1 (the pad is replaced by zeros), sparkle emitter 0x8228d7e8
	charm_t = 15.0
	charm_target = p
	p.set("possessed_by", self)
	p.set("forced_dir", 0)
	if charm_sparkles != null and is_instance_valid(charm_sparkles):
		charm_sparkles.queue_free()
	charm_sparkles = DraculaCharm.Sparkles.new()
	charm_sparkles.player = p
	charm_sparkles.time = 15.0
	_spawn(charm_sparkles)

func _release_charm() -> void:   # 0x822824e8: +0x93c / +0x940 / +0x944 / +0xa90 = 0, emitter freed (timeout, DRA3 death, target gone)
	if charm_target != null and is_instance_valid(charm_target) and charm_target.get("possessed_by") == self:
		charm_target.set("possessed_by", null)
		charm_target.set("forced_dir", 0)
	if charm_sparkles != null and is_instance_valid(charm_sparkles):
		charm_sparkles.queue_free()
	charm_sparkles = null

func _tick_charm(dt: float) -> void:   # 0x822821d0: released after 15 s or when she dies
	if charm_t > 0.0:
		charm_t -= dt
		if charm_target == null or not is_instance_valid(charm_target) or bool(charm_target.get("dead")):
			charm_t = 0.0
		if charm_t <= 0.0:
			_release_charm()
			charm_target = null

# ---- S7 Demonic Megiddo
func _s_megiddo(dt: float) -> void:
	match sub:
		0:
			_glide_start()
			sub = 1
		1:
			if _glide_done():
				_circle(1.0, Color.WHITE, 4)
				if hard:
					latch = "six"   # +0xf737: six short pillars
				t = 0.0
				sub = 2
		2:
			t += dt
			if t > 1.0:
				_open()
				tm = 1.35
				sub = 3
		3:
			tm -= dt
			if tm <= 0.0:
				latch = "megiddo"
				_cue("VX_DRA_WAZA1")
				t = 0.0
				sub = 4
		4:
			t += dt
			if t > 5.0:
				_close()
				sub = 5
		5:
			if _wings_done():
				_to(S_IDLE)
				phase = 0

# ---- S8
func _s_s8(dt: float) -> void:
	match sub:
		0:
			_glide_start()
			sub = 1
		1:
			if _glide_done():
				_circle(1.0, Color.WHITE, 0)   # S8 ray fan
				t = 0.0
				sub = 2
		2:
			t += dt
			if t > 1.0:
				_open()
				_cue("VX_DRA_TAME")
				_s8_target = _tpt()
				tm = 3.28
				sub = 3
		3:
			tm -= dt
			if tm <= 0.0:
				latch = "s8"
				_cue("VX_DRA_ATK1")
				t = 0.0
				sub = 4
		4:
			t += dt
			if t > 5.0:
				_close()
				sub = 5
		5:
			if _wings_done():
				_to(S_IDLE)
				phase = 0

# ---- S9 fireballs (Hard: pillar row)
func _s_fire(dt: float) -> void:
	match sub:
		0:
			vel = Vector2.ZERO
			if t == 0.0:
				_circle(1.0, Color.WHITE, 2)   # S9 start, at once
			t += dt
			if t > 1.0:
				wing_l.play_anim(5, false, true)
				wing_r.play_anim(5, false, true)
				for k in 3:
					_claw_anim(k, 8, 2.0)
				sub = 1
		1:
			if _wings_done():
				hand_l.play_anim(4, false, true)
				hand_r.play_anim(4, false, true)
				_cue("VX_DRA_TAME")
				latch = "fire"
				t = 0.0
				sub = 2
		2:
			t += dt
			if t > 4.0:
				_close()
				for k in 3:
					_claw_anim(k, 9, 1.5)
				sub = 3
		3:
			if _wings_done():
				for k in 3:
					_claw_anim(k, 7)
				_to(S_IDLE)
				phase = 0

# ---- S10 hunting pillars
func _s_hunt(dt: float) -> void:
	match sub:
		0:
			hunt_target = target
			_glide_start()
			sub = 1
		1:
			if _glide_done():
				_circle(5.0, Color.WHITE, 2)   # S10 start, speed 5
				t = 0.0
				sub = 2
		2:
			t += dt
			if t > 1.0:
				_open()
				_cue("VX_DRA_TAME")
				tm = 3.28
				sub = 3
		3:
			tm -= dt
			if tm <= 0.0:
				hunt_t = 0.0
				t = 0.0
				latch = "pillar"
				sub = 4
		4:
			t += dt
			hunt_t += dt
			var gone := hunt_target == null or not is_instance_valid(hunt_target) or bool(hunt_target.get("dead"))
			if hunt_t >= 0.5 and not gone:
				hunt_t = 0.0
				latch = "pillar"
			if t > 5.0 or gone:
				_close()
				sub = 5
		5:
			if _wings_done():
				_to(S_IDLE)
				phase = 0

# ---- S11 immunity
func _s_immune(_dt: float) -> void:
	if rng.randi() % 100 < 50:
		imm_a = true
		imm_b = false
	else:
		imm_a = false
		imm_b = true
	imm_t = 10.0
	trail.start(0.25, 1.1, 0.05)
	trail.colour = Color8(0, 255, 255, 0x80) if imm_a else Color8(255, 255, 255, 0x80)
	_to(S_IDLE)
	phase = 0

# ---- hits: hand regions and immunity nullify the damage (vt+0x30 0x82285038)
func _regions() -> Array:   # [{rect, kind}] kind 0 = 0x40000009, 1 = part 1 (0x40000008, no contact), 2 = hand (0x40000019)
	var out := []
	var m := false
	var p1: DeathPart = parts[0]
	for b in HitCheck.frame_boxes(sf, p1.animation, p1.frame):
		out.append({"rect": SpriteFlip.box(b, position + p1.extra, m), "kind": 1})
	for h in [hand_l, hand_r]:
		var hp_: DeathPart = h
		for b in HitCheck.frame_boxes(sf, hp_.animation, hp_.frame):
			out.append({"rect": SpriteFlip.box(b, position + hp_.extra, hp_.mirror), "kind": 2})
	for k in 3:
		var c: DeathPart = claws[k]
		for b in HitCheck.frame_boxes(sf, c.animation, c.frame):
			out.append({"rect": SpriteFlip.box(b, position + c.extra, false), "kind": 0})
	return out

func _active_ok() -> bool:
	return active and visible and modulate.a >= 0.99 and state != S_DEATH

func hurt_shapes() -> Array:
	var out := []
	if not _active_ok():
		return out
	for r in _regions():
		out.append(r.rect)
	return out

func hurt_boxes() -> Array:
	return hurt_shapes()

func contact_shapes() -> Array:
	var out := []
	if not _active_ok():
		return out
	for r in _regions():
		if r.kind != 1:
			out.append(r.rect)
	return out

func contact_boxes() -> Array:
	return contact_shapes()

func hittable() -> bool:
	return state != S_DEATH and hp > 0.0

## Type A attacker (0x82285038, pass 4) = a PHYSICAL attack: the character's own weapon, or a player shot, whose region carries element 0..2 (flags 0x20 / 0x40 / 0x80 = slash / strike / pierce,
## COMBAT.md "Elements"). The Godot hit carries only the element bits, so a character's own swing without them reads as non-physical (gap, DRA3.md).
func _type_a(flags: int) -> bool:
	return (flags & 0xe0) != 0

func receive_hit(power: float, flags := 0, dragon_helm: Array = [], berserker: Array = []) -> float:
	var kinds := _regions()
	var nullify := false
	if hit_part >= 0 and hit_part < kinds.size() and kinds[hit_part].kind == 2:
		nullify = true
	hit_part = -1
	if state == S_IMMUNE or imm_t > 0.0:
		if (imm_a and _type_a(flags)) or (imm_b and not _type_a(flags)):
			nullify = true
	if nullify:
		if nd_cd <= 0.0:
			nd_cd = 10.0
			_cue("VX_DRA_NODAMAGE")
		return 0.0
	return super.receive_hit(power, flags, dragon_helm, berserker)

func _on_death() -> void:   # 0x82285218
	_release_charm()
	vel = Vector2.ZERO
	sway_on = false
	state = S_DEATH
	sub = 0
	t = 0.0
	latch = ""
	if web != null and is_instance_valid(web):
		web.end()
	web = null
	trail.stop()
	imm_t = 0.0

# ---- S12 death 0x82288018 (subs 0..7 read from the listing, RE pass 3)
func _fade_to(target_a: float, secs: float) -> void:   # the screen fader (white): 0x82470770 colour, vt+0x14 / +0x18 time, start
	if fader == null:
		fader_layer = CanvasLayer.new()
		fader_layer.layer = 100
		add_child(fader_layer)
		fader = ColorRect.new()
		fader.color = Color(1, 1, 1, 0)
		fader.set_anchors_preset(Control.PRESET_FULL_RECT)
		fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fader_layer.add_child(fader)
	fader_target = target_a
	fader_rate = absf(target_a - fader_a) / maxf(secs, 0.001)

func _fade_step(dt: float) -> void:
	if fader == null:
		return
	fader_a = move_toward(fader_a, fader_target, fader_rate * dt)
	fader.color = Color(1, 1, 1, fader_a)

func _fade_done() -> bool:
	return fader_a == fader_target

func _shake_cam(amp: Vector2, stop := false) -> void:   # 0x82598c40(-1, amp, 10, 0): restarted every frame
	var d := -1.0 if not stop else 0.0
	if shake_hook.is_valid():
		shake_hook.call(d, amp, 10)
		return
	var c := get_viewport().get_camera_2d() if is_inside_tree() else null
	if c is PlayerCamera:
		c.shake(d, amp, 10 if not stop else 0)

func _hide_body() -> void:
	for n in parts + [wing_l, wing_r, hand_l, hand_r] + claws:
		(n as Node2D).visible = false
	for row in beads:
		for b in row:
			(b as Node2D).visible = false
	for mk in markers:
		(mk as Node2D).visible = false
	mesh.visible = false
	markers_on = false

func _s_death(dt: float) -> void:
	t += dt
	_fade_step(dt)
	match sub:
		0:
			t = 0.0
			death_face = _tpt().x > position.x   # frame part [2] faces the target (vt+0x70 2 = right)
			_cam_focus()
			# Victory voice (RE pass 7 V, listing 0x8228826c..0x822882c4): the killer (+0xf72c) says FINISH1 / FINISH2 = 0x10 | ((~r >> 8) & 1), 50 / 50, at its own point; a non-player killer: none.
			# The killer is not tracked per hit here, so the target (the local / hit player) stands in, as Puppet / Gergoth / Menace do.
			var vcue := 0x10 | (randi() & 1)
			killer_cue = vcue
			var killer: Node2D = target
			if killer != null and is_instance_valid(killer) and "def" in killer:
				SePlayer.voice(vcue, killer.position, killer)
			sub = 1
		1:
			if t > 1.0:
				_cue("VX_DRA_OUT1")
				_music_fade_out()   # sound manager [0x8291d9d0]+0x24 = 1: the music manager fades the boss cue out (stop message 0xd, 1 s)
				_clear_non_boss()   # enemy manager [0x8291d8f4]+0x2b8 = 1: every enemy without the boss flag is made removable
				_fade_to(1.0, 2.0)   # fader 0 = white, fade to white over 2 s
				voice_t = 4.09
				sub = 2
		2:
			voice_t -= dt
			if _fade_done():
				sub = 3
		3:
			voice_t -= dt
			if voice_t < 0.0:   # +0xf710 = 1: claws home, the DRA3 parts gone, frame part [2] (p_x1dr00 frame 11) as the cell grid at floor - 73
				_hide_body()
				for k in 3:
					claw_tip[k] = claw_home[k]
				var fl := _floor_below(position)
				position.y = fl.y - 73.0
				grid = DraculaCellGrid.new()
				grid.material = DraculaFx.mat1()
				grid.z_index = 3
				add_child(grid)
				grid.setup(DraculaFx.frames1(), 11, death_face, rng)
				_fade_to(0.0, 1.0)   # back from white over 1 s
				sub = 4
		4:
			if _fade_done():
				sub = 5
		5:
			if grid != null:
				grid.rgb = maxf(grid.rgb - dt, 0.0)   # white -> black over 1 s, alpha kept
				grid.queue_redraw()
			if grid == null or grid.rgb <= 0.0:
				_cue("VX_DRA_OUT2")
				death_t2 = 0.0
				t = 0.0
				sub = 6
		6:
			death_t2 += dt
			if death_t2 <= 8.0:
				_shake_cam(Vector2(maxf(0.0, 4.0 - death_t2 * 0.5), maxf(0.0, 8.0 - death_t2 * 0.5)))
			elif not shake_stopped:
				shake_stopped = true
				_shake_cam(Vector2.ZERO, true)
			if grid != null:
				grid.step(dt)
			if t > 12.0:   # camera state 2 (follow on), back to the saved mode centred on the local player over 1 s; removable
				_cam_release()
				final_done = true
				removable = true
				sub = 7

var death_face := false
var killer_cue := 0    # S12 sub 0: the victory voice variant played (0x10 FINISH1 / 0x11 FINISH2)

# ---- death camera 0x82596ee8(time, point, mode) + camera state +4 (DRA3.md "Death camera"): mode 0 (Actual Size; 1 = 2x under the HD layout flag [0x8291d94e], not built) centred on P over 0.5 s
func _camera() -> PlayerCamera:
	var c := get_viewport().get_camera_2d() if is_inside_tree() else null
	return c as PlayerCamera

func _cam_focus() -> void:
	var cam := _camera()
	cam_mode_saved = cam.current_mode() if cam != null else 0
	if focus_hook.is_valid():
		focus_hook.call(position, 0, 0.5)
	elif cam != null:
		cam.focus(position, PlayerCamera.ACTUAL, 0.5)

func _cam_release() -> void:
	if release_hook.is_valid():
		release_hook.call(cam_mode_saved, 1.0)
		return
	var cam := _camera()
	if cam != null:
		cam.release(cam_mode_saved, 1.0)

## Sub 1 at 1 s: the boss cue fades out (BgmPlayer.stop_music = message 0xd, 1 s) - the stage's BgmPlayer is found by group, the signal stays for a connected listener.
func _music_fade_out() -> void:
	boss_music_stop.emit()
	if is_inside_tree():
		for b in get_tree().get_nodes_in_group("bgm"):
			if b.has_method("stop_music"):
				b.stop_music()

## Sub 1 at 1 s: every enemy without the boss flag (+0xec) is made removable (+0x17 = 1); bosses stay.
func _clear_non_boss() -> void:
	var list: Array = []
	if clear_hook.is_valid():
		list = clear_hook.call()
	elif get_parent() != null and get_parent().has_method("all_enemies"):
		list = get_parent().all_enemies()
	for e in list:
		if e == self or not is_instance_valid(e) or bool(e.get("boss")):
			continue
		e.removed = true
		e.visible = false
		e.active = false
		cleared_count += 1
	# 0x8224c2b0 part 2: every zone object is removable and the zone vector (+0x298) is emptied, so no zone member comes back (RE pass 7 Z)
	if zone_clear_hook.is_valid():
		zone_clear_hook.call()
	elif get_parent() != null and get_parent().has_method("clear_zones"):
		get_parent().clear_zones()
var shake_stopped := false
var zone_clear_hook: Callable = Callable()   # tests: replaces StageObjects.clear_zones()
signal boss_music_stop
var removable := false

# ---- aux 0x82283288: the latches spawn the shots
func _spawn(n: Node) -> void:
	if spawn_shot.is_valid():
		spawn_shot.call(n)
	elif get_parent() != null:
		get_parent().add_child(n)

func _floor_below(p: Vector2) -> Vector2:
	for i in 256:
		if _solid(p + Vector2(0, i)):
			return p + Vector2(0, i)
	return p + Vector2(0, 256)

func _local_female() -> bool:   # the charm / hearts have power 0 when the local player (0x8245cce8) is a female character
	var lp: Node2D = players[0] if not players.is_empty() and is_instance_valid(players[0]) else target
	return lp != null and "def" in lp and lp.def != null and bool(lp.def.slide_se2)

func _bodies() -> Array:   # the players' body points in the room (the web's target list 0x82448730)
	var out := []
	for p in _plist():
		if not bool(p.get("dead")) and _in_room(_pt_of(p)):
			out.append(_pt_of(p))
	return out

func _can_grab(p: Node2D) -> bool:   # 0x824c6240: female, living, not held (+0x93c), not dying, with DRA3 alive
	if p == null or not is_instance_valid(p) or bool(p.get("dead")) or hp <= 0.0 or state == S_DEATH:
		return false
	if p == charm_target and _held():
		return false
	return "def" in p and p.def != null and bool(p.def.slide_se2)

## The union objects' power (0x82533878, RE pass 6): the object's base p is DRA3's own ATK (the enemy branch returns the owner's ATK, not the unionset attack): p' = p + (p / 64 + 0.25) x ATK = 144 at ATK 64, 416 at the Hard ATK 128.
func union_power(p: float) -> float:
	return p + (p / 64.0 + 0.25) * atk

func _aux() -> void:
	if latch == "":
		return
	var l := latch
	latch = ""
	match l:
		"web":
			if web != null and is_instance_valid(web):   # an older web (handle +0xf6c4) is removed
				web.end()
			web = DraculaWeb.new()
			web.boss = self
			web.atk = atk * 1.25
			web.place(position, [claw_tip[0], claw_tip[1], claw_tip[2]])
			web.targets = _bodies
			web.spawn_shot = spawn_shot
			_spawn(web)
		"charm":
			var c := DraculaCharm.new()
			c.boss = self
			c.atk = 0.0 if _local_female() else atk
			c.position = position
			c.start_angle = rng.randf_range(0.0, PI / 2.0)
			c.players = _plist
			c.grab_ok = _can_grab
			c.room_at = room_at
			c.spawn_shot = spawn_shot
			c.grab.connect(_on_grab)
			charm_shot = c
			_spawn(c)
		"megiddo":
			var m := DraculaMegiddo.new()
			m.boss = self
			m.atk = union_power(atk)   # Megiddo: p = DRA3 ATK (0x82533878 enemy branch, RE pass 6)
			m.floor_pt = _floor_below(position)
			_spawn(m)
		"s8":
			var f8 := DraculaRayFan.new()
			f8.boss = self
			f8.atk = union_power(atk)   # p' = p + (p / 64 + 0.25) x ATK with the fan base power p = ATK (CONFIRMED, RE pass 5: 0x82481d60)
			f8.position = position + Vector2(0, -8)
			f8.is_solid = is_solid
			f8.room_at = room_at
			f8.spawn_shot = spawn_shot
			_spawn(f8)
		"fire":
			_circle(1.0, Color.WHITE, 2)   # S9 normal latch +0xf733 (the two cast fireballs)
			for kind in [0, 2]:
				var f := DraculaCastFireball.new()
				f.boss = self
				f.position = position
				f.kind = kind
				f.dirv = Vector2(0.0, 1.0)
				f.atk = atk * 1.25
				f.is_solid = is_solid
				f.spawn_shot = spawn_shot
				_spawn(f)
			if hard:
				_circle(1.0, Color.WHITE, 0)   # S9 Hard latch +0xf734 (Thor's Hammers)
				var wx = _row_wall()
				if wx != null:   # the controller is made only when the tile ray hits (pass 4)
					var c2 := DraculaPillarCtl.new()
					c2.boss = self
					c2.base = Vector2(float(wx) + 24.0, position.y - 64.0)
					c2.s = 1.0
					c2.type = 2
					c2.atk = atk * 1.25
					c2.is_solid = is_solid
					c2.room_at = room_at
					c2.spawn_shot = spawn_shot
					_spawn(c2)
				for k in 2:   # two Thor's Hammer union objects (kinds 0 / 1), delay 1.5 s
					var th := DraculaThor.new()
					th.boss = self
					th.kind = k
					th.sgn = -1.0 if k == 1 else 1.0
					th.position = position + Vector2(0, -16)
					th.atk = union_power(atk)   # p = DRA3 ATK; the hammer object then deals 1.2 x this
					th.is_solid = is_solid
					th.spawn_shot = spawn_shot
					_spawn(th)
		"six":
			for i in 3:   # S7 Hard: x = 96 + 32 i and 544 - 32 i, y = 400, floor-snapped, life 0.5 s, extra warning 0.5 s
				for x in [96.0 + 32.0 * float(i), 544.0 - 32.0 * float(i)]:
					var d := DraculaPillarCtl.DraculaPillar.new()
					d.boss = self
					d.base_pt = Vector2(x, 400.0)
					d.atk = atk * 1.25
					d.is_solid = is_solid
					d.life_max = 0.5
					d.extra_delay = 0.5
					_spawn(d)
					d.start()
		"pillar":
			_circle(1.0, Color.WHITE, 2)   # S10 each hunting pillar
			if hunt_target != null and is_instance_valid(hunt_target):
				var d2 := DraculaPillarCtl.DraculaPillar.new()
				d2.boss = self
				d2.base_pt = _pt_of(hunt_target)
				d2.atk = atk * 1.25
				d2.is_solid = is_solid
				d2.life_max = 0.5
				_spawn(d2)
				d2.start()

## S9 Hard row: a tile ray from P + (0, -64) leftwards to x = 0; the wall x it hits (null = no hit, no controller)
func _row_wall() -> Variant:
	var o := position + Vector2(0, -64)
	var x := o.x
	while x > 0.0:
		x -= 1.0
		if _solid(Vector2(x, o.y)):
			return x
	return null

func _exit_tree() -> void:
	removed = true
	_release_charm()
	for n in [web, charm_shot] + circles:
		if n != null and is_instance_valid(n):
			n.queue_free()

# EnemyAimPoint (AIM-4): P (frame 0 of P_DRA3 has no box).
func aim_point() -> Vector2:
	return position
