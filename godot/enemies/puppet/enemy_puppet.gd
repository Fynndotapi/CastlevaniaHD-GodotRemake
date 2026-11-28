# Puppet Master (`puppet`, boss of 00_01; vtable 0x821e29e0, factory 0x822accc0; docs/enemies/puppet.md). Built from the exe notes:
# four 3-joint IK limbs (CCD, 0x822b9180), the state machine 0..9 (Think 0x822adee8), the chooser 0x822af728, entrance 4, doll summon 6,
# death 8, boxes 0x822ae730, draw 0x822ae4f0.
# BUILT (re-read 2026-11-05, docs/enemies/puppet.md "Re-read 2026-11-05"): limbs (ONE CCD sweep per update, 0x822b9180) + idle follower (0x822b60c8), hand sway,
# draw, entrance (camera space), the chooser with the persistent roll +0xf670, state 5 crawl, state 6 doll summon (live doll counter), state 7 Puppet Switch,
# doll class (puppet_doll.gd), hit / death / shatter (state 8), sounds, chest via StageObjects.boss.
# 2026-11-13 / 14 (closing passes): the entrance starts on +0x117 (his first frame at camera zoom 1.0), the room check only starts the fight
# (boss cue); death music stop + FINISH voice. OPEN (docs/enemies/puppet.md "Re-read 2026-11-14"): the online-only paths (read, M5), the runtime
# frame of +0x116 against the stage intro (live read).
class_name EnemyPuppet extends EnemyBase

signal boss_fight_started   # driver 0x822ad018, fight start (+0xf664 0 -> 1): 0x82599f08(0) = boss cue (BgmPlayer.boss_start); 0x82224210(5, 0) = online presence
signal boss_music_stop      # death sub 0: sound manager [0x8291d9d0]+0x24 = 1 (BgmPlayer.stop_music: the boss music fades out)
signal player_voice(cue)    # death sub 0: the killer (+0xfc34) says FINISH1 / 2 (0x82453960, 0x10 | inverted random bit 8), as Gergoth / Menace

const S_IDLE := 0
const S_WAIT := 3         # one-step sway wait, rdy for the chooser
const S_ENTER := 4
const S_CRAWL := 5
const S_DOLLS := 6
const S_SWITCH := 7
const S_DEATH := 8
const D2R := 0.01745329

# Limb build table (0x829038f4 + set * 0x80 + limb * 0x20): [offx, offy, len01, ang0, len12, ang1, min1, max1] (degrees; limits in rad)
const SET1 := [
	[20.0, -32.0, 64.0, 30.0, 52.0, -60.0, -2.0944, 0.0],
	[-20.0, -32.0, 64.0, 150.0, 52.0, -120.0, 0.0, 2.0944],
	[20.0, 8.0, 64.0, 10.0, 52.0, -100.0, -2.0944, 0.0],
	[-20.0, 8.0, 64.0, 170.0, 52.0, -80.0, 0.0, 2.0944]]
const LIM0 := [[-PI, 0.0], [0.0, PI], [-PI, 0.0], [0.0, PI]]   # state 6 entry resets the limits (0x822b65e0)
const RATE := PI            # IK step rate (rad/s x dt per sweep)
const MAX_SWEEPS := 120     # 0x822b6738: round(2 pi / (rate x dt)) at 60 fps

const FR_ARM := 7
const FR_FORE := 8
const FR_HAND := 42
const FR_EYE := 61
const FR_NULL := 64
const FR_HEAD_BURST := 39
const HAND_ANIM := 4

var awake_fight := false      # +0xf664
var armed := false            # +0xf665
var atk_t := 0.0              # +0xf668
var atk_iv := 0.0             # +0xf66c
var rdy := false            # +0xf3b8
var dying := false            # +0xf3c5
var sub := 0                  # +0xf3ac
var t := 0.0                  # +0xf3c0
var dolls := 0                # +0xf67c: LIVE state-6 dolls (0x822b7ec8 prunes the handle list +0xf684 every update outside state 6)
var pick := -1                # +0xf670: the rolled state (6 / 7), retried every frame until it starts
var _s6_dolls: Array = []     # the handle list +0xf684 (state 6 dolls only; the crawl dolls are not registered)
var _prev_pos := Vector2.ZERO
var sw_ph := [0.0, 0.0, 0.0, 0.0]    # +0xf42c + i x 4: hand sway phase
var sw_amp := [0.0, 0.0, 0.0, 0.0]   # +0xf43c + i x 4: hand sway amplitude
var follow_from := 0
var limbs: Array = []         # [{pos:[3], ang:[2], len:[2], amin, amax, want, from, to, et, edur, wait}]
var eye_l: Sprite2D = null
var eye_r: Sprite2D = null
var cloth: Sprite2D = null
var arms: Array = []          # per limb: [upper Sprite2D, fore Sprite2D, hand AnimatedSprite2D]
var parts_hidden := false
var strings := false          # pass 1 (entrance): strings drawn
var room_at: Callable = Callable()
var spawn_shot: Callable = Callable()
var on_shake: Callable = Callable()   # test hook (duration, amp, nMin, nMax); default: the viewport's PlayerCamera
var maiden_points: Array = [] # [{pos, flag, node}] anchors (the stage's ironMaiden gimmicks, wired by StageObjects)
var _dolls: Array = []
var _shards: Array = []       # {n: Sprite2D, v, delay, landed}
var _burst: Array = []
var _fall_v := 0.0
var _bounces := 0
var _dst_y := 0.0
var _death_t := 0.0
var _pending_fire := false
var low_hp := false           # +0xf594: HP / max <= 0.75
var s5_done := false          # +0xf595
var has_target := false       # +0xf6fc valid
var maiden_pos := Vector2.ZERO   # +0xf700 (pushed 80 px toward the body)
var maiden_cur := -1          # index of the current anchor in maiden_points
var hold := [false, false, false, false]   # limbs driven by the crawl, not by the idle follower
var anchor := -1              # +0xf5d8
var reach_i := -1             # +0xf5dc
var grab := Vector2.ZERO
var body_from := Vector2.ZERO
var body_to := Vector2.ZERO
var crawl_dir := Vector2.ZERO   # +0xf5b8 (start vector, 0 until the first crawl)
var sw_limb := -1             # +0xf694
var sw_count := 0             # +0xf710
var weak_n := 0               # +0xf6bc
var weak_broken := false      # +0xf6e4
var decision := -1            # +0xf6e6 (-1 open, 0 success, 1 fail)
var sw_t := 0.0               # +0xf3bc
var reply := 0                # +0xf6a8/9: 0 none, 1 caught (0x212), 2 failed (0x213)
var doll_v := 0.0             # +0xf6b8
var fall_pt := Vector2.ZERO   # +0xf6b0
var doll_pt := Vector2.ZERO   # +0xf708 / +0xf70c
var doll_spr: Sprite2D = null # part 14
var maiden_request: Callable = Callable()   # (boss, maiden index, target) -> the ironMaiden gimmick takes the player (not built: no reply = fail after 1.5 s)
var hit_part := -1
var hand_ang := [0.0, 0.0, 0.0, 0.0]   # +0xf41c + i x 4: 0 from the ctor; eased to the reach direction by the crawl (record +0xf608 + i x 0x14)
var hand_rec := [0.0, 0.0, 0.0, 1.0]     # from, to, t, duration of the reaching limb's hand record
var hand_loop := [true, true, true, true]   # anim object +0x1c of limb part 1 + i: anim 4 loops from the entrance (0x822b033c) until a call plays it once
var sw_rep := [0, 0, 0, 0]               # +0xf698 + i: anim 4 replays of the free hands in state 7 sub 1 (limit 3, DAT_821be748)
var sparkle: PuppetFx = null
const FLIP_LIM := [[0.0, PI], [-PI, 0.0], [0.0, PI], [-PI, 0.0]]
var flip: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var drop_t := 0.0             # 0x822b1e40 timer (1.5 s while crawling)

func _init() -> void:
	art_dir = 1
	boss = true

func _se(cue: String) -> void:
	SePlayer.play_cue(cue, position)

func _frame_sprite(frame: int, z: int) -> Sprite2D:
	var f = sf.get_meta("frames")[frame]
	var s := Sprite2D.new()
	s.texture = load("%s/%s" % [asset_dir, f.png])
	s.material = spr.material
	s.centered = false
	s.offset = Vector2(f.ox, f.oy)
	s.z_index = z
	add_child(s)
	return s

# ---- limbs (0x822b8eb0 / 0x822b52a8)
func _build_limbs() -> void:
	limbs.clear()
	for i in 4:
		var r: Array = SET1[i]
		var l := {"off": Vector2(r[0], r[1]), "len": [r[2], r[4]], "ang": _set_angles(r), "amin": r[6], "amax": r[7],
			"want": Vector2.ZERO, "from": Vector2.ZERO, "to": Vector2.ZERO, "et": 1.0, "edur": 1.0, "wait": 0.0, "pos": [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]}
		limbs.append(l)
		_fk(i)
		l.want = l.pos[2]
		l.from = l.want
		l.to = l.want

static func _dirv(a: float) -> Vector2:   # rot(-a) x (1, 0)
	return Vector2(cos(a), -sin(a))

static func _wrap(x: float) -> float:   # x - trunc(x / 2pi) x 2pi (0x822b9180, 0x822b8eb0)
	return x - float(int(x / TAU)) * TAU

# Joint angles are RELATIVE (CONFIRMED 2026-11-10): the build table 0x829038f4 gives absolute directions (ctor 0x822b52a8 places each joint with
# R(-angle) x (1, 0) from the axis), and adding a joint (0x822b8eb0) stores the previous joint's angle as the signed angle from the segment before it
# (joint 0: from the axis (1, 0)). The forward pass (0x822b9180 / 0x822b98d0) carries the direction: dir_k = R(-a_k) dir_(k-1). The joint-1 limits
# (elbow bend side) apply to the relative angle; every table pose lies inside them only this way.
static func _set_angles(r: Array) -> Array:
	var a0: float = r[3] * D2R
	return [a0, _rel(a0, r[5] * D2R)]

static func _rel(a0: float, a1_abs: float) -> float:   # signed angle (0x825c0d50) from dir(a0) to dir(a1_abs), in [-pi, pi]
	var d := fposmod(a1_abs - a0 + PI, TAU) - PI
	return d

func _fk(i: int) -> void:
	var l: Dictionary = limbs[i]
	l.pos[0] = position + l.off
	l.pos[1] = l.pos[0] + _dirv(l.ang[0]) * l.len[0]
	l.pos[2] = l.pos[1] + _dirv(l.ang[0] + l.ang[1]) * l.len[1]   # relative joint-1 angle (0x822b9180 forward pass)

# One CCD sweep (0x822b9180(dt, rope), decompile + listing read 2026-11-10): joints n-2 .. 0 (joint 1, then joint 0; joint 0's limits are (-pi, pi)).
# A joint on or past a limit (a <= min or a >= max) is pushed one step back inside (+step from min, -step from max) without a test. Otherwise the two
# candidates a -/+ step (a candidate outside the limits becomes the limit itself) rotate the end point about the joint, and the one whose end vector has
# the larger dot product with the joint-to-target vector is taken only if it beats the current one (equal length vectors: = the nearer end); else the
# joint stays. Only the end point moves during the sweep; the joints are placed forward afterwards. Returns true when the end is within 0.5 px.
func _sweep(i: int, dt: float) -> bool:
	var l: Dictionary = limbs[i]
	var tp: Vector2 = l.want
	if (l.pos[2] - tp).length() < 0.5:
		return true
	var step: float = RATE * dt   # step = rate (+0x18, pi) x dt per sweep (listing 0x822b920c)
	var end: Vector2 = l.pos[2]
	for k in [1, 0]:
		var mn: float = l.amin if k == 1 else -PI
		var mx: float = l.amax if k == 1 else PI
		var a: float = l.ang[k]
		var j: Vector2 = l.pos[k]
		var v := end - j
		var d := 0.0
		if not (mn < a) or mx <= a:
			d = step if not (mn < a) else -step
		else:
			var am := _wrap(a - step)
			var dm: float = (mn - a) if (am < mn or mx < am) else -step
			var ap := _wrap(a + step)
			var dp: float = (mx - a) if (ap < mn or mx < ap) else step
			var t := tp - j
			var s0 := v.dot(t)
			var s1 := v.rotated(-dm).dot(t)
			var s2 := v.rotated(-dp).dot(t)
			if s1 <= s2:
				if s0 < s2:
					d = dp
			elif s0 < s1:
				d = dm
		if d != 0.0:
			end = j + v.rotated(-d)
			l.ang[k] = _wrap(a + d)
	_fk(i)
	return (l.pos[2] - tp).length() < 0.5

func _solve(i: int, dt: float) -> void:
	_fk(i)
	for n in MAX_SWEEPS:
		if _sweep(i, dt):
			break

# Idle follower 0x822b60c8: ease to the wanted point; when done wait, then pick a new one beside joint 0.
func _follow(i: int, dt: float) -> void:
	var l: Dictionary = limbs[i]
	if l.et < l.edur:
		l.et = minf(l.et + dt, l.edur)
		l.want = l.from.lerp(l.to, l.et / l.edur)
		return
	l.wait -= dt
	if l.wait > 0.0:
		return
	var j0: Vector2 = l.pos[0]
	var even := i % 2 == 0
	var dx := 104.0 if state == S_DEATH else 20.0   # 0x822b6348 (death) uses 104 / 104 / 40 / 0.2..0.4 s, 0x822b60c8 20 / 70 / 0 / 0.3..0.8 s
	var reach := 104.0 if state == S_DEATH else 70.0
	var x0 := j0.x + (dx if even else -dx)
	var x1 := x0 + (reach if even else -reach)
	var y0 := j0.y - 40.0 if state == S_DEATH else j0.y
	l.from = l.want
	l.to = Vector2(rng.randf_range(minf(x0, x1), maxf(x0, x1)), rng.randf_range(y0, y0 + reach))
	l.et = 0.0
	l.edur = rng.randf_range(0.2, 0.4) if state == S_DEATH else rng.randf_range(0.3, 0.8)
	l.wait = 0.0 if state == S_DEATH else rng.randf_range(0.1, 0.4)

# Think 0x822adee8 runs ONE CCD sweep per rope per update (step pi x dt per joint) while the ropes are on (+0xf3c6); only three call sites loop the solver
# to completion (0x822b6738: the crawl's anchor limb in sub 2 and the reaching limb in its phase 2, and the death state), the entrance sets joints directly (0x822b97d0).
func _nudge(i: int) -> void:   # 0x822b6678: joint 1 -> +10 deg when its angle is > 0, else -10 deg (DAT_821dfcf4 / f8), if inside its limits (0x822b98d0)
	var l: Dictionary = limbs[i]
	var a: float = 0.1745329 if l.ang[1] > 0.0 else -0.1745329
	if a >= l.amin and a <= l.amax:
		l.ang[1] = a
		_fk(i)

func _limbs_update(dt: float, from_i := 0) -> void:
	for i in 4:
		if i >= from_i and not hold[i]:
			_follow(i, dt)
		if state == S_CRAWL and sub == 10:
			continue   # +0xf3c6 = 0 during the elbow flip: no rope is stepped
		if state == S_DEATH or state == S_ENTER and sub >= 4 and sub <= 5 or state == S_CRAWL and (i == anchor and sub == 2 or i == reach_i and sub == 1):
			if state != S_ENTER:
				_nudge(i)
			_solve(i, dt)
		else:
			_fk(i)
			_sweep(i, dt)

func _reset_limits() -> void:   # 0x822b65e0
	for i in 4:
		limbs[i].amin = LIM0[i][0]
		limbs[i].amax = LIM0[i][1]

# ---- sprites
func _make_parts() -> void:
	for i in 4:
		var up := _frame_sprite(FR_ARM, 6 + (10 if i < 2 else 0))
		var fo := _frame_sprite(FR_FORE, 4 + (10 if i < 2 else 0))
		var h := AnimatedSprite2D.new()
		h.sprite_frames = sf
		h.material = spr.material
		h.centered = false
		h.z_index = 2 + (10 if i < 2 else 0)
		add_child(h)
		sf.set_animation_loop("a%03d" % HAND_ANIM, false)   # looping is per hand (hand_loop), the exe keeps it in the part's anim object
		sf.set_animation_loop("a007", true)
		h.play("a%03d" % HAND_ANIM)
		var ch := _frame_sprite(FR_HAND, 2 + (10 if i < 2 else 0))
		ch.visible = false
		arms.append([up, fo, h, ch])
	cloth = _frame_sprite(FR_NULL, 26)
	eye_l = _frame_sprite(FR_EYE, 28)
	eye_r = _frame_sprite(FR_EYE, 28)
	spr.z_index = 30
	doll_spr = _frame_sprite(62, 25)
	doll_spr.visible = false

func _aim(s: Node2D, from: Vector2, to: Vector2, mirror: bool) -> void:
	var d := to - from
	s.position = from - position
	s.rotation = atan2(-d.x, d.y)
	s.scale.x = -1.0 if mirror else 1.0

func _draw_limbs() -> void:
	for i in 4:
		var l: Dictionary = limbs[i]
		var mirror := i % 2 == 0   # mode 2 for even limbs
		_aim(arms[i][0], l.pos[0], l.pos[1], mirror)
		_aim(arms[i][1], l.pos[1], l.pos[2], mirror)
		var h: AnimatedSprite2D = arms[i][2]
		_aim(h, l.pos[2], l.pos[2] + Vector2.DOWN.rotated(hand_ang[i]), mirror)   # the hand is drawn at its own angle +0xf41c + i x 4 (0 = hanging), not along the forearm
		_aim(arms[i][3], l.pos[2], l.pos[2] + Vector2.DOWN.rotated(hand_ang[i]), mirror)
		h.rotation -= rotation   # 0x822b6eb8 (decompile ~l.364): the hand's angle is +0xf41c + i x 4 alone (vt+0x64), not + body angle +0xf3dc as the arms; its position does turn with the body
		arms[i][3].rotation -= rotation
		var offs: Array = sf.get_meta("offsets")[h.animation]
		h.offset = offs[mini(h.frame, offs.size() - 1)]
	cloth.position = Vector2.ZERO
	eye_l.position = Vector2(-16.0, -4.0)
	eye_r.position = Vector2(16.0, -4.0)
	var vis := not parts_hidden and not dying
	cloth.visible = vis
	eye_l.visible = vis
	eye_r.visible = vis

# 0x822b7798 -> line 0x82473db8: vertex 0 (the hand) bytes ff ff ee + alpha x 0.784, vertex 1 (the top) 5e 5e 5e + alpha x 0.502; the colour word
# is R, G, B, A (listing: the fourth byte is the one scaled by the pass-1 alpha +0xf3f8, which is 255 while the strings show).
const STRING_COLS := [Color(1.0, 1.0, 0.933333, 0.784314), Color(0.368627, 0.368627, 0.368627, 0.501961)]   # Color8(ff, ff, ee, 200), Color8(5e, 5e, 5e, 128)

func _draw() -> void:
	if not strings:
		return
	for i in 4:
		var p: Vector2 = limbs[i].pos[2] - position
		draw_polyline_colors(PackedVector2Array([p, Vector2(p.x, -position.y / maxf(scale.y, 0.01))]), PackedColorArray(STRING_COLS), 1.0)   # up to world y 0

# ---- lifecycle
func setup(dir: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir, enemy_json, p_target, is_hard)
	_dst_y = position.y
	_build_limbs()
	_make_parts()
	atk_iv = 0.0   # ctor 0x822ac0b8: +0xf66c = 0, the first roll comes at once
	_draw_limbs()

func camera_focus() -> Array:   # vt+0x7c 0x822ae708: the set.dat point (+0xf3cc / +0xf3d0) and the 8.5 s entrance hold
	return [spawn_pos if spawn_pos != Vector2.ZERO else position, 8.5]

func _init_state() -> void:   # Init 0x822ace58
	state = S_IDLE
	play(0, true)
	facing = 1
	visible = false   # Init hides the parts (vt+0x20(0)); Draw shows nothing until pass 1 (+0xf3d8, entrance sub 0) or pass 0 (+0xf3c8)

func _exit_tree() -> void:
	for d in _dolls:
		if is_instance_valid(d):
			d.cancel()
	_dolls.clear()

func _awake_check() -> bool:   # driver 0x822ad018: a player in the boss's room starts the fight
	if target == null:
		return false
	if room_at.is_valid():
		return room_at.call(position) == room_at.call(target.position)
	return position.distance_to(target.position) < 400.0

func _on_death() -> void:   # death request vt+0x58 0x822af140
	if state != S_DEATH and not dying:
		dying = true
		rdy = true

func _on_hit_alive() -> void:
	if not awake_fight:
		_fight_start()   # +0xf3c9 (hit before the fight) takes the same driver path

func _fight_start() -> void:   # driver 0x822ad018: once, boss cue 0x82599f08(0) + 0x82224210(5, 0), +0xf664 = 1 (online: message type 3)
	awake_fight = true
	boss_fight_started.emit()

func _enter(s: int) -> void:
	if state == S_IDLE and s != S_IDLE:
		visible = true   # leaving state 0: pass 1 (entrance sub 0) or pass 0 is drawn from now on
	state = s
	sub = 0
	t = 0.0
	rdy = false

func _change(s: int) -> void:   # 0x822afbd8
	_enter(s)

func _shift_targets() -> void:   # the limb records (+0xf48c from / to) are in rope (body relative) space: they move with the body, except the planted crawl anchor
	var d := position - _prev_pos
	if d != Vector2.ZERO:
		for i in 4:
			if state == S_CRAWL and i == anchor:
				continue
			limbs[i].want += d
			limbs[i].from += d
			limbs[i].to += d

func _hand_sway(dt: float) -> void:   # Think 0x822adee8 head: the hand angle +0xf41c = sin(5 x phase) x amplitude for every limb not owned by the crawl (+0xf5d8 / +0xf5dc)
	for i in 4:
		if i == anchor or i == reach_i:
			continue
		sw_ph[i] += dt
		hand_ang[i] = sin(fposmod(sw_ph[i] * 5.0, TAU)) * sw_amp[i]   # DAT_8291f9f4 = 5
		var dec := 0.1208305 * dt * (2.5 if i == sw_limb else 1.0)    # DAT_828f62c8, x DAT_821d4ac4 for the switch limb
		sw_amp[i] = maxf(sw_amp[i] - dec, 0.0)

func _think(dt: float) -> void:
	_tick_active()
	_driver()
	if not think_on:
		return   # base Tick 0x822417e0: no Think before +0x117 (nothing is drawn in state 0 either)
	_hand_sway(dt)
	_prev_pos = position
	match state:
		S_IDLE: _idle()
		S_WAIT: _wait(dt)
		S_ENTER: _enter_step(dt)
		S_DOLLS: _dolls_step(dt)
		S_CRAWL: _crawl_step(dt)
		S_SWITCH: _switch_step(dt)
		S_DEATH: _death_step(dt)
		_: _wait(dt)
	if state != S_SWITCH:
		_hand_poll()
	for i in 4:   # a looping anim 4 wraps (+0x1c set)
		var hh: AnimatedSprite2D = arms[i][2]
		if hand_loop[i] and hh.animation == &"a004" and not hh.is_playing():
			hh.play("a004")
	_shift_targets()
	if state != S_DEATH:
		_limbs_update(dt, follow_from if state == S_DOLLS else (4 if state == S_ENTER and sub < 6 else 0))   # entrance subs 0..5 drive the hands themselves
	rotation = body_ang if state == S_ENTER else 0.0
	_draw_limbs()
	if dolls != 0 and state != S_DOLLS:   # 0x822ad480: +0xf67c = 0x822b7ec8() = the handles still alive
		_s6_dolls = _s6_dolls.filter(func(d) -> bool: return is_instance_valid(d) and not d.dead)
		dolls = _s6_dolls.size()
	_chooser(dt)
	_prev_pos = position
	if strings or not _shards.is_empty():
		queue_redraw()
	_update_shards(dt)

# Think (vt+0x70) runs only while the enemy is active (+0x117, base Tick 0x822417e0), so the entrance does NOT wait for a player in his room.
# +0x117 comes from the Puppet's own Tick 0x822ae278 in state 0 once the camera zoom ([0x8291d9b8]+0x298) is 1.0 (|z - 1| <= 1e-5; 1.0 without
# a camera manager): the camera manager is created at zoom 1.0 in stage-flow state 2 (0x82596d38 -> 0x82597050), long before the intro, so this
# is true at once; the stage-start broadcast vt+0x54 (0x822ae1a8, stage-flow state 10) sets it too. The object manager runs every object's
# driver / Tick / Draw each frame with dt > 0 (0x825bf680, 0x825bd7d0, 0x825bd850) with no stage-intro gate (2026-11-14), so the entrance starts
# on his first initialised frame (+0x116: his sprite loads done, 0x82242798 / 0x82591728), during stage start, not after the intro.
var think_on := false         # +0x117 for this class (EnemyBase.active stays true so the Tick part below runs every frame)
var cam_zoom: Callable = Callable()   # test hook; default: the viewport's PlayerCamera `z`, no camera = 1.0

func _zoom() -> float:
	if cam_zoom.is_valid():
		return cam_zoom.call()
	var vp := get_viewport()
	var c = vp.get_camera_2d() if vp != null else null
	if c != null and "z" in c:
		return c.z
	return 1.0

func _tick_active() -> void:   # Tick 0x822ae278 head: state 0 at zoom 1.0
	if not think_on and state == S_IDLE and absf(_zoom() - 1.0) <= 1e-5:
		think_on = true

func stage_start() -> void:   # vt+0x54 0x822ae1a8 (stage-start broadcast): +0x117 in any state
	think_on = true

func _idle() -> void:   # Think state 0: straight into the entrance (state 1 does the same)
	if think_on and not dying:
		_change(S_ENTER)

# Driver 0x822ad018: while the fight has not started (+0xf664) and pass 1 is not shown (+0xf3d8, the entrance), a player in the boss's room
# starts it (boss cue, +0xf664 = 1); a hit before that does the same (+0xf3c9). The chooser rolls only with +0xf664 and +0xf665 (armed by the entrance end).
func _driver() -> void:
	if not awake_fight and state != S_ENTER and not dying and not removed and _awake_check():
		_fight_start()

# ---- state 4 entrance (0x822aff70, all subs read 2026-11-03). Pass 1 = the boss itself shown camera-relative and scaled (the exe moves +0x58 there and
# draws pass 1 only, +0xf3d8); pass 0 appears in sub 8 while a growing, fading copy of pass 1 is left behind; sub 9 snaps the body to the set point.
# FUN_82472ec0 = view height in world px; the view rect comes from `view_rect` (stage / test hook) or the viewport's canvas transform.
var view_rect: Callable = Callable()
var p1_scale := 1.0           # +0xf3f0
var p1_grow := 0.0            # +0xf3f4
var body_ang := 0.0           # +0xf3dc
var ang_v := 0.0              # +0xf3e0
var ang_a := 0.0              # +0xf3e4
var fall_a := 0.0             # +0xf3ec
var ent_vy := 0.0             # +0x80 y
var bounces := 0              # +0xf3e8
var sway: Array = []          # per limb [phase t, amplitude, phase0]
var _ghost: Node2D = null

func _view() -> Rect2:
	if view_rect.is_valid():
		return view_rect.call()
	var vp := get_viewport()
	if vp == null:
		return Rect2(position - Vector2(200, 120), Vector2(400, 240))
	var inv := vp.get_canvas_transform().affine_inverse()
	var r := vp.get_visible_rect()
	return Rect2(inv * r.position, (inv.basis_xform(r.size)).abs())

func _centre_y() -> float:
	var v := _view()
	return v.position.y + v.size.y * 0.5

func _enter_step(dt: float) -> void:
	match sub:
		0:   # camera-relative start: screen centre x, half a screen above the view; scale trunc(h x 0.005618 + 0.5); fall acceleration h x 0.5 x 12.5
			var v := _view()
			var h := v.size.y
			position = Vector2(v.position.x + v.size.x * 0.5, v.position.y - h * 0.5)
			p1_scale = maxf(floorf(h * 0.005618 + 0.5), 1.0)
			scale = Vector2.ONE * p1_scale
			z_index = DrawOrder.ENEMY + 5   # pass 1 depth + 5000 - 65.536 = 14934 in the enemy layer: in front of the other enemies (10000 + index), behind the player (15000)
			fall_a = h * 0.5 * 12.5
			ent_vy = 0.0
			bounces = 0
			body_ang = 0.0
			strings = true
			parts_hidden = false
			_reset_pose()
			t = 0.0
			sub = 1
		1:
			t += dt
			if t >= 0.4:   # DAT_821c06c4: head anim 1, parts shown, hands anim 4
				play(1, false)
				t = 0.0
				sub = 2
		2:   # accelerating fall; at 0.4 s TOUJOU1, shake 0.3 s, a hop up at 0.2 h, acceleration h
			t += dt
			ent_vy += fall_a * dt
			position.y += ent_vy * dt
			if t >= 0.4:
				_se("SE_BS_PUPPET_TOUJOU1")
				_shake(0.3, Vector2(12, 6), 6, 10)   # listing 0x822b03f0: 0x82598c40(0.3, (12, 6), 6, 10)
				var h := _view().size.y
				ent_vy = -0.2 * h
				fall_a = h
				t = 0.0
				sub = 3
		3:   # until the hop's apex (vy >= 1e-5): then swing (angular acceleration 9.8175) and fall toward the screen centre with a = (centre - y) x 3.125
			ent_vy += fall_a * dt
			position.y += ent_vy * dt
			if ent_vy >= 0.00001:
				fall_a = (_centre_y() - position.y) * 3.125
				ang_v = 0.0
				ang_a = 9.8175
				t = 0.0
				sub = 4
		4:   # ropes pull the hands: target = hand + rot(-/+a) x axis x 70, a = clamp(1.25 t, 0, 1) x 3.316 - pi/2 (sign alternates per limb)
			t += dt
			body_ang += ang_v * dt
			ang_v += ang_a * dt
			ent_vy += fall_a * dt
			position.y += ent_vy * dt
			var a := clampf(t * 1.25, 0.0, 1.0) * 3.3161256 - PI * 0.5
			for i in 4:
				var ai := -a if i % 2 == 1 else a
				limbs[i].want = limbs[i].pos[2] + Vector2.DOWN.rotated(ai) * 70.0
			if t >= 0.8:   # DAT_821c497c: bounce x -0.4, TOUJOU2, shake 0.6 s, body angle reset, the hands start their decaying sway
				ent_vy = -ent_vy * 0.4
				bounces = 1
				_se("SE_BS_PUPPET_TOUJOU2")
				_shake(0.6, Vector2(24, 10), 8, 12)   # listing 0x822b0a78: 0x82598c40(0.6, (24, 10), 8, 12)
				body_ang = 0.0
				ang_v = 0.0
				ang_a = 0.0
				sway.clear()
				for i in 4:
					var l: Dictionary = limbs[i]
					var fa := Vector2.DOWN.angle_to(l.pos[2] - l.pos[1])
					sway.append([(PI * 0.5 if fa >= 0.0 else 4.712389) / 5.0, absf(fa)])
				t = 0.0
				sub = 5
		5:   # up to 4 bounces on the screen-centre line (vy x -0.4); hands sway: forearm angle = sin(5 phase) x A, A -= 0.1208 x 3 x dt (DAT_828f62c8, DAT_821be748)
			if bounces < 4:
				ent_vy += fall_a * dt
				position.y += ent_vy * dt
				if position.y >= _centre_y() and ent_vy > 0.0:
					bounces += 1
					ent_vy = -ent_vy * 0.4
					if bounces >= 4:
						fall_a = 0.0
						ent_vy = 0.0
			var done := true
			for i in 4:
				var sw: Array = sway[i]
				sw[0] += dt
				var l: Dictionary = limbs[i]
				var ang: float = sin(fmod(sw[0] * 5.0, TAU)) * sw[1]
				l.want = l.pos[1] + Vector2.DOWN.rotated(ang) * 52.0   # 0x822b97d0: joint 2 on the forearm length 52 (table 0x829038f0)
				sw[1] = maxf(sw[1] - 0.1208305 * 3.0 * dt, 0.0)
				if sw[1] > 0.0:
					done = false
			if done:
				_se("VX_PAPET_ATK2")   # 0x82599468
				play(2, false)
				for i in 4:
					limbs[i].want = limbs[i].pos[2]
				t = 0.0
				sub = 6
		6:
			t += dt
			if t >= 1.4 and anim_finished():   # DAT_821c4a98
				play(3, false)
				sub = 7
		7:
			t += dt
			if t >= 8.5 and anim_finished():   # DAT_821dc5e8: pass 0 on (+0xf3c8), growth rate = scale x 1.5
				play(0, true)
				p1_grow = p1_scale * 1.5
				_make_ghost()
				scale = Vector2.ONE
				z_index = DrawOrder.ENEMY
				strings = false
				queue_redraw()
				t = 0.0
				sub = 8
		8:   # 0.5 s: the pass-1 copy grows by +0xf3f4 x dt and fades (alpha = 255 - 510 t)
			t += dt
			if _ghost != null and is_instance_valid(_ghost):
				p1_scale += p1_grow * dt
				_ghost.scale = Vector2.ONE * p1_scale
				_ghost.modulate.a = clampf(1.0 - t * 2.0, 0.0, 1.0)
			if t >= 0.5:
				if _ghost != null and is_instance_valid(_ghost):
					_ghost.queue_free()
				_ghost = null
				position = Vector2(spawn_pos.x, _dst_y)   # sub 9: +0x58 = +0xf3cc / +0xf3d0
				armed = true
				atk_t = 0.0
				atk_iv = 0.0   # +0xf66c is 0 from the ctor and the entrance does not touch it: the first roll is the first chooser run after the entrance
				_change(S_WAIT)
				rdy = true

func _make_ghost() -> void:   # the last pass-1 frame, left at the same place to grow and fade (pass 1 keeps drawing in sub 8)
	if get_parent() == null:
		return
	_ghost = Node2D.new()
	_ghost.position = position
	_ghost.rotation = rotation
	_ghost.scale = scale
	_ghost.z_index = z_index
	_ghost.z_as_relative = false
	for c in get_children():
		if c is Sprite2D and c.visible:
			var s := Sprite2D.new()
			s.texture = c.texture
			s.material = c.material
			s.centered = c.centered
			s.offset = c.offset
			s.transform = c.transform
			s.z_index = c.z_index
			_ghost.add_child(s)
		elif c is AnimatedSprite2D and c.visible and c.sprite_frames != null:
			var s := Sprite2D.new()
			s.texture = c.sprite_frames.get_frame_texture(c.animation, c.frame)
			s.material = c.material
			s.centered = c.centered
			s.offset = c.offset
			s.transform = c.transform
			s.flip_h = c.flip_h
			s.z_index = c.z_index
			_ghost.add_child(s)
	for i in 4:   # the pass-1 strings fade with it (alpha +0xf3f8 x 0.784)
		var ln := Line2D.new()
		var hp: Vector2 = limbs[i].pos[2] - position
		ln.points = PackedVector2Array([hp, Vector2(hp.x, -position.y / maxf(scale.y, 0.01))])
		ln.width = 1.0
		ln.gradient = Gradient.new()
		ln.gradient.offsets = PackedFloat32Array([0.0, 1.0])
		ln.gradient.colors = PackedColorArray(STRING_COLS)
		_ghost.add_child(ln)
	get_parent().add_child(_ghost)

func _reset_pose() -> void:
	for i in 4:
		limbs[i].amin = SET1[i][6]
		limbs[i].amax = SET1[i][7]
		limbs[i].ang = _set_angles(SET1[i])
		_fk(i)
		limbs[i].want = limbs[i].pos[2]

func _wait(_dt: float) -> void:
	rdy = true

# ---- chooser 0x822af728 (offline host). Read from the listing / decompile 2026-11-05: the roll result lives in +0xf670 and is retried EVERY frame
# while the ready flag is set (the roll itself only every +0xf66c s); a state 7 pick with no limb in reach just returns and tries again next frame.
func _chooser(dt: float) -> void:
	if not rdy:
		return
	if dying:
		_enter(S_DEATH)
		return
	if not low_hp and hp / max_hp <= 0.75:   # DAT_82103380, latched
		low_hp = true
	if state == S_ENTER or state == S_DEATH or state == S_DOLLS or state == S_SWITCH:
		return
	# state 5 (crawl) once per anchor point: +0xf595 is cleared when a new point is picked and when a state 7 starts
	if low_hp and not s5_done and has_target and sw_count == 0:
		s5_done = true
		_enter(S_CRAWL)
		anchor = -1
		return
	if awake_fight and armed:
		atk_t += dt
		if atk_t >= atk_iv:
			var r := rng.randf_range(0.0, 100.0)   # 0x825c0958(0, 100)
			var thr := 40.0 if dolls == 0 else 0.0   # DAT_821d8f34 while no summoned doll is alive
			pick = S_DOLLS if r < thr else S_SWITCH
			atk_t = 0.0
			armed = false
			atk_iv = 0.5 if hard else rng.randf_range(1.0, 2.0)
			atk_iv += 1.0   # offline
	if pick == S_DOLLS:
		pick = -1
		_release_crawl()
		_enter(S_DOLLS)
		_reset_limits()
		follow_from = 0
		return
	if pick != S_SWITCH:
		return
	# state 7 pick: anchor valid and not sealed, fewer than 3 tries, doll not broken, a limb in reach (0x822b5d48); else a new anchor point
	if has_target and maiden_cur >= 0 and not _sealed(maiden_cur) and sw_count < 3 and not weak_broken:
		sw_limb = _limb_pick(maiden_points[maiden_cur].pos)
		if sw_limb < 0:
			return   # +0xf670 stays 7: tried again next frame
		pick = -1
		sw_count += 1
		s5_done = false
		_release_crawl()
		_enter(S_SWITCH)
		return
	weak_broken = false   # +0xf6e5 = 0
	_pick_maiden()
	sw_count = 0
	s5_done = false

func _release_crawl() -> void:   # leaving state 5 for 6 / 7: no limb stays planted
	for i in 4:
		hold[i] = false
	anchor = -1
	reach_i = -1

# ---- state 6 doll summon (0x822b2e90)
func _dolls_step(dt: float) -> void:
	match sub:
		0:
			t = 0.0
			sub = 1
		1:
			t += dt
			follow_from = mini(int(t * 2.5), 3)
			if t >= 1.6:
				_se("VX_PAPET_ETC1")
				parts_hidden = true
				play(3, false)
				sub = 2
		2:
			if anim_finished():
				sub = 3
				t = 0.0
		3:
			t += dt
			if t >= 0.45:   # DAT_821c2ce8
				t = 0.0
				_spawn_doll(12.0, Vector2.INF, true)
				dolls += 1   # +0xf67c++
				if dolls > 4:
					spr.play_backwards("a003")
					sub = 4
					t = 0.0
		4:
			if anim_finished():
				sub = 5
				t = 0.0
		5:
			parts_hidden = false
			play(0, true)
			armed = true
			atk_t = 0.0
			rdy = true
			follow_from = 0
			_enter(S_WAIT)
			rdy = true

func _spawn_doll(life: float, at := Vector2.INF, track := false) -> void:
	var d := PuppetDoll.make(asset_dir, position + Vector2(0, 24) if at == Vector2.INF else at, target, atk, life)
	if track:
		_s6_dolls.append(d)   # FUN_824b96f8(+0xf684, doll + 4): only the state 6 dolls are registered
	d.owner_gone = func() -> bool: return removed or not is_instance_valid(self)
	_dolls.append(d)
	if spawn_shot.is_valid():
		spawn_shot.call(d)
	elif get_parent() != null:
		get_parent().add_child(d)

# ---- state 8 death (0x822b48a0, simplified shatter)
func _death_step(dt: float) -> void:
	match sub:
		0:
			parts_hidden = true
			play(12, false)
			_se("VX_PAPET_OUT")
			boss_music_stop.emit()   # [0x8291d9d0]+0x24 = 1
			var cue := 0x10 | (rng.randi() & 1)   # 0x825c09a8 -> vt+0x10: (~r >> 8) & 1 | 0x10 = FINISH1 / FINISH2
			if target != null:
				SePlayer.voice(cue, target.position, target)   # killer +0xfc34 (0x8245cce8 = local player); target stands in, as Gergoth
			player_voice.emit(cue)
			_cancel_dolls()
			t = 0.0
			sub = 1
		1:
			t += dt
			_limbs_update(dt)   # the limbs flail (death follower)
			if t >= 3.0 and anim_finished():
				play(13, false)
				sub = 2
		2:
			if anim_finished():
				play(14, false)
				for i in 4:
					_se("SE_BS_PUPPET_CRACK")
					arms[i][2].visible = false   # the animated hand part is hidden, the cracked frame parts 40 / 41 / 42 show
					_set_frame(arms[i][0], 40)
					_set_frame(arms[i][1], 41)
					arms[i][3].visible = true
				sub = 3
				t = 0.0
		3:
			t += dt
			_limbs_update(dt)
			if t >= 1.5:
				_shatter()
				sub = 4
				t = 0.0
		4:
			t += dt
			if t >= 3.0 or _all_landed():
				spr.visible = false
				_burst_head()
				_se("SE_BS_PUPPET_OUT")
				sub = 5
				t = 0.0
		5:
			t += dt
			if t >= 3.0:
				removed = true   # +0x1d3: enemy finished (the boss chest appears)
				visible = false

func _cancel_dolls() -> void:
	for d in _dolls:
		if is_instance_valid(d):
			d.cancel()
	_dolls.clear()

func _set_frame(s: Sprite2D, frame: int) -> void:
	var f = sf.get_meta("frames")[frame]
	s.texture = load("%s/%s" % [asset_dir, f.png])
	s.offset = Vector2(f.ox, f.oy)

# Pieces of a frame part (OPD frame parts, <= 16 per part as in 0x822b48a0): each is the part's sub-rect of the baked frame, flung by 0x82247d00(spin, bounce, ...).
func _pieces(frame: int, holder: Node2D, spin_lo: float, spin_hi: float, bounce: float, v_len: float, grav: float, delay_max: float, sgn: float) -> void:
	var f = sf.get_meta("frames")[frame]
	var tex := load("%s/%s" % [asset_dir, f.png]) as Texture2D
	var parts: Array = f.get("parts", [])
	for k in mini(parts.size(), 16):
		var p: Array = parts[k]
		var s := Sprite2D.new()
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(p[0], p[1], p[2], p[3])
		s.texture = at
		s.material = spr.material
		s.centered = true
		s.z_index = 30
		var local := Vector2(f.ox + p[0] + p[2] * 0.5, f.oy + p[1] + p[3] * 0.5)
		s.position = holder.position + (local * holder.scale).rotated(holder.rotation)
		s.rotation = holder.rotation
		s.scale.x = holder.scale.x
		add_child(s)
		var v := Vector2.ZERO
		if v_len > 0.0:
			v = local.normalized() * rng.randf_range(v_len - 50.0, v_len + 50.0)
		_shards.append({"n": s, "v": v, "spin": rng.randf_range(spin_lo, spin_hi) * sgn, "delay": rng.randf_range(0.0, delay_max), "landed": false, "bounce": bounce, "g": grav})

func _shatter() -> void:   # 0x822b48a0 sub 3: 12 parts, each piece delayed rand(0, 1.5) s, spin rand(0.94, 2.2) rad/s (sign flips per part), bounce 0.3, gravity 300, start velocity 0 (0x82931880)
	var k := 0
	for i in 4:
		for n in [0, 1, 3]:
			var holder: Node2D = arms[i][n]
			var fr := 40 if n == 0 else (41 if n == 1 else FR_HAND)
			_pieces(fr, holder, 0.9424778, 2.1991148, 0.3, 0.0, 300.0, 1.5, -1.0 if k % 2 == 1 else 1.0)
			holder.visible = false
			k += 1
	_pieces_active = true

var _pieces_active := false

func _all_landed() -> bool:
	for s in _shards:
		if not s.landed:
			return false
	return true

func _update_shards(dt: float) -> void:
	for s in _shards:
		if s.delay > 0.0:
			s.delay -= dt
			continue
		if s.landed:
			continue
		s.v.y += s.g * dt
		s.n.position += s.v * dt
		s.n.rotation += s.spin * dt
		var w: Vector2 = s.n.position + position
		var hit := _solid(w) if is_solid.is_valid() else w.y > _dst_y + 40.0
		if hit:
			s.n.position -= s.v * dt
			if not s.get("noise_done", false):
				s["noise_done"] = true   # first contact: SE_BS_PUPPET_PARTS_FALL at the body (flag +0xfa28 per piece, 0x822af238)
				_se("SE_BS_PUPPET_PARTS_FALL")
			s["contacts"] = int(s.get("contacts", 0)) + 1
			# vt+0xa4 0x822af688 on every contact: before the burst (+0xf726 clear) or after 3 contacts the piece is removed in a smoke puff
			# (0x822b7bb0: smoke 0x8222dd18, scale rand(1.5, 2)) and counted as landed (+0xfaec); otherwise it bounces (x bounce factor)
			if not burst_on or s.contacts > 2:
				s.landed = true
				s.n.visible = false
				_smoke(w)
			elif s.v.length() * s.bounce < 1.0:   # 0x82247fd0: restitution x |v| < 1 -> at rest
				s.v = Vector2.ZERO
				s.spin = 0.0
			else:   # reflected on the probe that pushed it out (wall: x, floor / ceiling: y), x restitution
				var wall := is_solid.is_valid() and not _solid(w - Vector2(s.v.x * dt, 0.0)) and _solid(w - Vector2(0.0, s.v.y * dt))
				s.v = Vector2(-s.v.x, s.v.y) * s.bounce if wall else Vector2(s.v.x, -s.v.y) * s.bounce
				s.spin *= s.bounce

func _smoke(at: Vector2) -> void:
	if get_parent() != null:
		PuppetFx.shard_smoke(get_parent(), at)   # 0x822b7bb0

var burst_on := false

func _burst_head() -> void:   # part 15 (frame 39): pieces fly outward along their own offset at rand(550, 650) px/s, spin +-9.42 rad/s, bounce 0.75, gravity 600; + fire / smoke at the body
	burst_on = true   # +0xf726
	var holder := Node2D.new()
	_pieces(39, holder, -9.42477, 9.42477, 0.75, 600.0, 600.0, 0.0, 1.0)
	holder.free()
	if get_parent() != null:
		PuppetFx.death_burst(get_parent(), position)   # 0x822b7d40

# ---- anchor point pick 0x822b5a28: list A = maidens with flag 0 (map), B = flag set (boss room); low HP and A non-empty -> A, else B
func _pick_maiden() -> void:
	low_hp = hp / max_hp <= 0.75
	var a: Array = []
	var b: Array = []
	for i in maiden_points.size():
		if i == maiden_cur or _sealed(i):
			continue
		(b if maiden_points[i].flag else a).append(i)
	var pool: Array = a if (low_hp and not a.is_empty()) else b
	if pool.is_empty():
		return
	maiden_cur = pool[rng.randi() % pool.size()]
	var p: Vector2 = maiden_points[maiden_cur].pos
	# 0x822af728 end (listing 0x822afaa4..): +0xf700 = the anchor's point, +0xf598 = (x - sign(x - body x) x 80, y - 80) (DAT_821d64d0, _UNK_821f9230)
	maiden_pos = Vector2(p.x - signf(p.x - position.x) * 80.0, p.y - 80.0)
	has_target = true

# ---- state 5: crawl to the Iron Maiden (0x822b1540 + 0x822b2198; arrival = body + 60 x heading (_UNK_821f89a0 = 60), grab = joint 0 + 100 x heading, T 1.2 s reach / 2 s body: CONFIRMED)
func _nearest_limb(skip: int, to: Vector2) -> int:
	var best := -1
	var bd := 1.0e9
	for i in 4:
		if i == skip:
			continue
		var d: float = (limbs[i].pos[0] - to).length()
		if d < bd:
			bd = d
			best = i
	return best

func _crawl_step(dt: float) -> void:
	drop_t += dt
	if drop_t >= 1.5:   # 0x822b1e40: 1 doll (Normal) / 2 (Hard), life 4 s, at the head
		drop_t = 0.0
		for k in (2 if hard else 1):
			_spawn_doll(4.0, position + Vector2(0, 2))
	match sub:
		0:   # 0x822b2198 phase 0: nearest free limb, grab point 100 px along the heading, joint-1 limits by the side of the bend
			crawl_dir = (maiden_pos - position).normalized()
			reach_i = _nearest_limb(anchor, maiden_pos)
			hold[reach_i] = true
			var l: Dictionary = limbs[reach_i]
			grab = l.pos[0] + crawl_dir * 100.0
			var gr: Vector2 = grab - position
			var cross := crawl_dir.x * gr.y - crawl_dir.y * gr.x
			if cross * l.ang[1] < 0.0:   # elbow flip first (0x822b2198 phase 1): joint 0 -> -a0 (+-2pi when |a0| > pi/2), joint 1 -> -a1 over 0.6 s, no IK
				var a0: float = l.ang[0]
				var t0 := -a0
				if absf(a0) > PI * 0.5:
					t0 = (-a0 - TAU) if a0 < 0.0 else (TAU - a0)
				flip = [a0, t0, l.ang[1], -l.ang[1], 0.0]
				l.amin = FLIP_LIM[reach_i][0]   # table 0x829039e0
				l.amax = FLIP_LIM[reach_i][1]
				sub = 10
				return
			l.amin = -PI if cross < 0.0 else 0.0
			l.amax = 0.0 if cross < 0.0 else PI
			l.from = l.want
			l.to = grab
			l.et = 0.0
			l.edur = 1.2   # DAT_821c0710 / +0xf660
			hand_rec = [hand_ang[reach_i], Vector2.DOWN.angle_to(grab - l.want), 0.0, 1.2]   # 0x825c0d50(reach vector, axis) over T
			sub = 1
			t = 0.0
		1:   # uniform acceleration over T = 1.2 s: distance = len x (t / T)^2 (accel = 2 len / T^2)
			var l: Dictionary = limbs[reach_i]
			l.et = minf(l.et + dt, l.edur)
			var k: float = l.et / l.edur
			l.want = l.from.lerp(l.to, k * k)
			hand_rec[2] = minf(hand_rec[2] + dt, hand_rec[3])
			hand_ang[reach_i] = lerpf(hand_rec[0], hand_rec[1], hand_rec[2] / hand_rec[3])   # phase 2: +0xf41c = its record
			if l.et < l.edur and l.edur - l.et <= 0.8 * _hand4_len():   # listing 0x822b25b4..ec: in the last 0.8 x len(anim 4) the hand's anim 4 is restarted every update (held on its first frame)
				_hand4(reach_i, false)
			if l.et >= l.edur:
				sub = 11
		11:   # 0x822b2198 phase 3 (listing 0x822b2250..a8): once the hand's anim 4 has run half its length it restarts at 0.6 x its length (once), then the reach is done
			if _hand4_time(reach_i) / _hand4_len() >= 0.5:
				_hand4(reach_i, false, 0.6 * _hand4_len())
				if anchor >= 0:
					hold[anchor] = false
				anchor = reach_i
				reach_i = -1   # +0xf5d8 = +0xf5dc, +0xf5dc = -1
				body_from = position
				body_to = position + crawl_dir * 60.0   # _UNK_821f89a0..ac
				sub = 2
				t = 0.0
		2:   # the body accelerates along the heading (speed += 120 / T^2 x dt, T = 2 s) while the anchor limb stays planted
			t += dt
			var k := minf(t / 2.0, 1.0)
			position = body_from.lerp(body_to, k * k)
			limbs[anchor].want = grab
			if k >= 1.0:
				sub = 3
				t = 0.0
				_hand4(anchor, false, 0.6 * _hand4_len())   # listing 0x822b17ec: the anchor hand's anim 4 once from 0.6 x its length
				sw_amp[anchor] = clampf(hand_ang[anchor], 0.0, 0.7853982)   # 0x822b1540: amplitude = the hand record's value clamped to [0, pi / 4], phase pi / 5 (sin 5 phase = 0)
				sw_ph[anchor] = PI / 5.0 if hand_ang[anchor] > 0.0 else 0.0
				rdy = true   # +0xf3b8 = 1 at the end of sub 2: the chooser may start 6 / 7 from here
		10:   # elbow flip, 0.6 s linear records (+0xf5e0 / +0xf5f4), angles wrapped by x - trunc(x / 2pi) x 2pi
			var l: Dictionary = limbs[reach_i]
			flip[4] = minf(flip[4] + dt, 0.6)
			var k: float = flip[4] / 0.6
			l.ang[0] = fmod(lerpf(flip[0], flip[1], k), TAU)
			l.ang[1] = clampf(fmod(lerpf(flip[2], flip[3], k), TAU), l.amin, l.amax)
			_fk(reach_i)
			l.want = l.pos[2]
			if k >= 1.0:
				l.amin = -PI if l.ang[1] < 0.0 else 0.0
				l.amax = 0.0 if l.ang[1] < 0.0 else PI
				grab = l.pos[0] + crawl_dir * 100.0
				l.from = l.want
				l.to = grab
				l.et = 0.0
				l.edur = 1.2
				hand_rec = [hand_ang[reach_i], Vector2.DOWN.angle_to(grab - l.want), 0.0, 1.2]
				sub = 1
		3:   # wait 0.2 s (DAT_82103d38), then done when a limb can reach the anchor point (0x822b5d48), else reach again
			t += dt
			limbs[anchor].want = grab
			if t >= 0.2:   # re-aim at the target point (+0xf5b8 = normalise(+0xf598 - body), ready flag off), sub 1 again
				crawl_dir = (maiden_pos - position).normalized()
				rdy = false
				sub = 0
		4:   # a limb can reach the anchor point: the crawl idles here (ready) until the chooser starts a 6 / 7
			pass
	if sub != 4 and rdy and has_target and maiden_cur >= 0 and _limb_pick(maiden_points[maiden_cur].pos) >= 0:   # 0x822b1540 tail: free ready limb -> sub 4
		for i in 4:
			hold[i] = false
		anchor = -1
		reach_i = -1
		sub = 4

# ---- limb pick 0x822b5d48(this, p = +0xf700, the anchor's own point): scans only when the body is within 15 px of the crawl target +0xf598 or the target is behind
# the heading (+0xf5b8 . (+0xf598 - body) <= 0); the limb whose joint 0 (world) is nearest to (p.x, p.y - 16) within [20, 110] and under the running minimum (120)
# (the 16 comes from the splat at listing 0x822b5e84: v63 = y, v62 = _UNK_821f89f0 = 16 in every lane)
func _limb_pick(p: Vector2) -> int:
	var d := maiden_pos - position
	if not (d.length() <= 15.0 or crawl_dir.dot(d) <= 0.0):
		return -1
	var tp := Vector2(p.x, p.y - 16.0)
	var best := -1
	var bd := 120.0
	for i in 4:
		var dd: float = (limbs[i].pos[0] - tp).length()
		if dd >= 20.0 and dd <= 110.0 and dd < bd:
			bd = dd
			best = i
	return best

func weak_active() -> bool:   # 0x822ae730: undecided switch and the limb part plays anim 6 / 7
	return state == S_SWITCH and sw_limb >= 0 and decision == -1 and (sub == 1 or sub == 2) and arms[sw_limb][2].animation in [&"a006", &"a007"]

func _weak_quad() -> HitQuad:   # 0x822ae730: the frame box's four corners rotated by the hand angle -> region class 0x821e1948 (kind 3)
	var h: AnimatedSprite2D = arms[sw_limb][2]
	var bs := HitCheck.frame_boxes(sf, h.animation, h.frame)
	if bs.is_empty():
		return null
	var b = bs[0]
	var pts := PackedVector2Array()
	for c in [Vector2(b.x, b.y), Vector2(b.x + b.w, b.y), Vector2(b.x + b.w, b.y + b.h), Vector2(b.x, b.y + b.h)]:
		pts.append(position + h.position + (c * h.scale).rotated(h.rotation))
	return HitQuad.new(pts)

func _weak_rect() -> Rect2:
	var q := _weak_quad()
	return q.bounds() if q != null else Rect2()

func hurt_shapes() -> Array:   # the exact regions: head rect + the turned doll quad
	var out: Array = boxes().slice(0, 1) if state != S_DEATH and state != S_IDLE else []   # state 0: Init hid the parts (vt+0x20(0)), no box
	if weak_active():
		var q := _weak_quad()
		if q != null:
			out.append(q)
	return out

func hurt_boxes() -> Array:   # body box first, then the doll's weak box while it is live
	var out: Array = boxes().slice(0, 1) if state != S_DEATH and state != S_IDLE else []   # state 0: Init hid the parts (vt+0x20(0)), no box
	if weak_active():
		var r := _weak_rect()
		if r.size != Vector2.ZERO:
			out.append(r)
	return out

func contact_flags() -> int:   # 0x822ae730: body box 0x40020009 (0x20000 = strong hit, resolver 0x8244c6f8)
	return 0x40020009

func contact_boxes() -> Array:   # the weak box is flagged 0x40000008: no contact damage
	return hurt_boxes().slice(0, 1)

func receive_hit(power: float, flags := 0, dragon_helm: Array = [], berserker: Array = []) -> float:   # 0x822aeea8
	if hit_part == 1 and weak_active():
		hit_part = -1
		if weak_n > 0:
			weak_n -= 1
			var r := _weak_rect()
			HitSpark.spawn(get_parent(), r.get_center(), flags)
			if weak_n <= 0:
				weak_broken = true
		return 0.0
	hit_part = -1
	return super.receive_hit(power, flags, dragon_helm, berserker)

func _puff(at: Vector2) -> void:   # 0x822b7aa8 (emitter 0x82228780: radius 8, 0.1 s, 3 objects)
	if get_parent() != null:
		PuppetFx.puff(get_parent(), at)

func _forget_maiden() -> void:
	if hp / max_hp > 0.75:
		has_target = false
		maiden_pos = Vector2.ZERO

func maiden_message(code: int) -> void:   # 0x212 caught / 0x213 failed (ironMaiden -> boss)
	reply = code

func _switch_step(dt: float) -> void:
	var s := -6.0 if sw_limb % 2 == 0 else 6.0
	var mp: Vector2 = maiden_points[maiden_cur].pos if maiden_cur >= 0 and maiden_cur < maiden_points.size() else Vector2.ZERO
	match sub:
		0:
			if sw_limb < 0:
				sub = 6
				return
			sw_t = 0.0
			_reset_limits()
			doll_pt = mp - Vector2(s, 74.0)
			var l: Dictionary = limbs[sw_limb]
			hold[sw_limb] = true
			l.from = l.want
			l.to = doll_pt + Vector2.DOWN.rotated(deg_to_rad(rng.randf_range(-50.0, 50.0))) * 30.0   # CONFIRMED 2026-11-05: to = doll - body + rot(a) x (0, 1) x 30, a = rand(-50, +50 deg) (listing 0x822b3218 sub 0, constants 0x821f8b50 = 30, 0x828f62d8 = 0.8727)
			l.et = 0.0
			l.edur = 2.5   # DAT_821d4ac4
			weak_n = (5 if hard else 3)
			weak_broken = false
			decision = -1
			reply = 0
			_se("VX_PAPET_ATK3")
			for i in 4:   # listing 0x822b3510 / 0x822b33xx: every limb part plays anim 4 once (force), replay counters +0xf698 + i = 0
				_hand4(i, false)
				sw_rep[i] = 0
			var h0: AnimatedSprite2D = arms[sw_limb][2]
			sparkle = PuppetFx.sparkles(get_parent(), position + h0.position + (Vector2(s, 74.0) * 0.85).rotated(h0.rotation))   # 0x822b7978, handle +0xf6e8
			sub = 1
		1:
			for i in 4:   # 0x822b3908: a free hand whose anim 4 has ended (+0x49 clear) replays it while its counter < 3 (DAT_821be748), then holds the last frame
				if i != sw_limb and not arms[i][2].is_playing() and sw_rep[i] < 3:
					sw_rep[i] += 1
					_hand4(i, false)
			var l: Dictionary = limbs[sw_limb]
			l.et = minf(l.et + dt, l.edur)
			l.want = l.from.lerp(l.to, l.et / l.edur)
			if sparkle != null and is_instance_valid(sparkle):   # the emitter follows the hand: hand + rot(-hand angle) x (s, 74) x 0.8
				var h: AnimatedSprite2D = arms[sw_limb][2]
				sparkle.move_to(position + h.position + (Vector2(s, 74.0) * 0.8).rotated(h.rotation))
			if l.et >= l.edur:
				_se("VX_PAPET_ATK4")
				sparkle = null   # +0xf6e8 = -1: the emitter runs out on its own
				var h: AnimatedSprite2D = arms[sw_limb][2]
				sf.set_animation_loop("a006", false)
				h.play("a006")
				l.from = l.want
				l.to = doll_pt
				l.et = 0.0
				l.edur = 3.0   # DAT_821be748
				decision = -1
				t = 0.0
				sub = 2
		2:
			var hs: AnimatedSprite2D = arms[sw_limb][2]
			if not hs.is_playing() and hs.animation == &"a006":   # 0x822b3994: anim 6 ended -> anim 7 (loop)
				hs.play("a007")
			var l: Dictionary = limbs[sw_limb]
			l.et = minf(l.et + dt, l.edur)
			l.want = l.from.lerp(l.to, l.et / l.edur)
			var sealed: bool = maiden_cur < 0 or _sealed(maiden_cur)
			if weak_broken or sealed:
				decision = 1
			elif l.et >= l.edur:
				t += dt
				if t >= 0.5:
					decision = 0
			if decision == 0:
				sw_t = 0.0
				reply = 0
				if maiden_request.is_valid():
					maiden_request.call(self, maiden_cur, target)
				elif maiden_points[maiden_cur].has("node") and is_instance_valid(maiden_points[maiden_cur].node):   # event 0x211 to the maiden
					maiden_points[maiden_cur].node.boss = self
					maiden_points[maiden_cur].node.boss_request(target)
				sub = 3
			elif decision == 1:
				_puff(mp)
				_hand_idle()
				_forget_maiden()
				sub = 5
		3:
			sw_t += dt
			if reply == 1:   # 0x212: the maiden caught the player
				_se("VX_PAPET_LAUGH")
				_hand_idle()
				doll_spr.visible = true
				doll_spr.scale.x = -1.0 if sw_limb % 2 == 0 else 1.0   # +0xf6ac = 2 (mirror) for an even limb
				fall_pt = _tp() if target != null else mp   # no player: the maiden point
				doll_spr.position = fall_pt - position
				doll_v = 0.0
				sw_limb = -1
				for i in 4:
					hold[i] = false
				sub = 4
			elif reply == 2 or sw_t >= 1.5:   # 0x213 or no answer
				_puff(mp)
				_hand_idle()
				_forget_maiden()
				sub = 5
		4:
			doll_v += 400.0 * dt   # DAT_821eb7e0
			fall_pt.y += doll_v * dt
			doll_spr.position = fall_pt - position
			if _solid(fall_pt):
				_puff(fall_pt)
				doll_spr.visible = false
				_forget_maiden()
				sub = 5
		5:
			sub = 6
		6:
			for i in 4:
				hold[i] = false
			sw_limb = -1
			armed = true
			atk_t = 0.0
			rdy = true
			_enter(S_WAIT)
			rdy = true

# Camera shake 0x82598c40 (CAMERA.md "Screen shake"): the class's only two calls are the entrance ones (0x822b03f0 / 0x822b0a78); the crawl has none.
func _shake(d: float, amp: Vector2, n0: int, n1: int) -> void:
	if on_shake.is_valid():
		on_shake.call(d, amp, n0, n1)
		return
	var c := get_viewport().get_camera_2d() if is_inside_tree() else null
	if c is PlayerCamera:
		c.shake(d, amp, n0, n1)

func _hand_idle() -> void:   # 0x822b3218 fail / caught paths: limb part anim 4 once (0x8225cec0(0, part, 4, 0, 1, 0))
	if sw_limb >= 0:
		_hand4(sw_limb, false)

# Limb part 1 + i plays anim 4 (0x8225cec0(start, part, 4, loop, 1, p6)): restarted from `start` seconds (the first argument is the
# start time, 0x823d1f10 copies it into the anim time; p6 = 2 would start at the end, 0 / 1 make no difference). loop = anim object +0x1c.
func _hand4(i: int, loop: bool, start := 0.0) -> void:
	var h: AnimatedSprite2D = arms[i][2]
	hand_loop[i] = loop
	h.play("a004")
	if start > 0.0:
		var a := &"a004"
		var spd := sf.get_animation_speed(a)
		var acc := 0.0
		for f in sf.get_frame_count(a):
			var d := sf.get_frame_duration(a, f) / spd
			if acc + d > start:
				h.set_frame_and_progress(f, (start - acc) / d)
				return
			acc += d
		h.set_frame_and_progress(sf.get_frame_count(a) - 1, 0.999)

func _hand4_len() -> float:   # 0x823d3460(anim object, 4): length of anim 4 in seconds
	var a := &"a004"
	var spd := sf.get_animation_speed(a)
	var acc := 0.0
	for f in sf.get_frame_count(a):
		acc += sf.get_frame_duration(a, f) / spd
	return acc

func _hand4_time(i: int) -> float:   # anim time +0x68 of limb part 1 + i
	var h: AnimatedSprite2D = arms[i][2]
	var a := h.animation
	var spd := sf.get_animation_speed(a)
	var acc := 0.0
	for f in h.frame:
		acc += sf.get_frame_duration(a, f) / spd
	return acc + h.frame_progress * sf.get_frame_duration(a, h.frame) / spd

# 0x822b6798 (after every state function except 7): a limb part whose current anim is not 4 gets anim 4 once from 0; one that already
# plays (or has finished) anim 4 is left alone, so after a one-shot play the hand holds the last frame.
func _hand_poll() -> void:
	for i in 4:
		if arms[i][2].animation != &"a004":
			_hand4(i, false)

func _sealed(i: int) -> bool:   # +0xf5 of the maiden: a PushBox on top
	var m: Dictionary = maiden_points[i]
	if m.has("node") and is_instance_valid(m.node):
		return m.node.sealed
	return m.get("sealed", false)
