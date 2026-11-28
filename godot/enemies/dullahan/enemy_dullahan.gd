# Dullahan ("dula00", sprite set dula00) per docs/enemies/dula00.md. A jnt2 knight (dula.jnt2 through JntPlayer, root motion) that carries its
# head in its left hand (joint 15). Two state machines: the body (+0xf3ac, Think 0x823023f8) and the head (+0xf3b8, 0x82305a40), an OPD part
# (p_dula00 part 0) drawn on its own. Wakes when the player comes within 200 px (or on a hit), throws the head up; from then on the head
# roams around the player while the body keeps about 140 px away (walks) and picks, by weights 40 / 30 / 30 with repeat damping: a lunge
# (two kinds), a jump stab that sticks in the floor and sends a row of ground blades, or a head attack (the head flies in front of the body
# and spits the ghost head = Charlotte's Ghost Chaser object). Death: the head burns out, then the body falls apart in 20 pieces.
class_name EnemyDullahan extends EnemyBase

# body states (+0xf3ac; set by 0x82303040, which also clears the sub-state +0xf3b4 and pokes the head state)
const S_LOAD := 0        # until the skeleton is ready (load 0x823014c0, driver 0x82301838)
const S_IDLE := 1        # 0x82302b70 decide while not awake
const S_THROW := 2       # 0x823030c0 anim 8: throws the head
const S_FWD := 3         # 0x82303360 anim 0 (walk forward, once)
const S_BACK := 4        # 0x82303550 anim 1 (walk back, once)
const S_TURN := 5        # 0x823037a0 anim 11 -> the turn sprite (part 1 anim 24) -> anim 12
const S_LUNGE := 6       # 0x82303ba0 anim 2, dash 150 px/s
const S_LUNGE_UP := 7    # 0x82304028 anim 3, dash 100 px/s (player above)
const S_JUMP := 8        # 0x823044b0 anim 4 jump stab -> anim 5 stuck (3 s) -> anim 6
const S_HEAD_ATK := 10   # 0x82304e80 anims 16 -> 14 (loop) -> 15 while the head attacks
const S_DEATH := 11      # 0x82305060 anim 7, then 20 pieces
const S_WAIT := 12       # 0x82305580 anim 18 loop, 0.5 s, then decide
const S_NEXT := 13       # 0x82305700 1 s (solo; net: the host's pick), then the picked state
const S_GONE := 14

# head states (+0xf3b8)
const H_LOAD := 0
const H_HAND := 1        # in the hand (joint 15)
const H_GRAB := 2        # body entered S_THROW: head anim 1
const H_HOLD := 3
const H_READY := 4       # anim 1 done: the body throws
const H_TOSS := 5        # launch: anim 6, 250 px/s along (dir, -2)
const H_FLY := 6         # gravity 400 until it falls at 80 px/s
const H_PICK := 7        # new roam point near the player
const H_ROAM := 8        # steer to the point (30..150 px/s); 3 s, or 2.5 s in a head attack
const H_TURN := 9        # body turned: anim 6
const H_TURN2 := 10      # half the anim: the head flips
const H_RECALL := 11     # head attack: point in front of the body (32, -64)
const H_OPEN := 12       # anim 4 once
const H_AIM := 13        # 0.5 s
const H_SPIT := 14       # ghost head spat; recoil 200 px/s decaying 400 px/s^2 after 0.2 s
const H_REST := 15       # 1 s, then roam (body anim 15)
const H_DIE := 17        # body died: anim 16
const H_BURN := 18       # anims 16..20, one per 0.5 s, SE 0xab
const H_LAST := 19       # anim 21 once
const H_FADE := 20       # anim 22, alpha 255 -> 0 over 1 s
const H_GONE := 21

# skeleton anims (dula.jnt2)
const A_FWD := 0
const A_BACK := 1
const A_LUNGE := 2
const A_LUNGE_UP := 3
const A_JUMP := 4
const A_STUCK := 5
const A_PULL := 6
const A_DEATH := 7
const A_THROW := 8
const A_LOAD := 9
const A_PRE_TURN_B := 10
const A_PRE_TURN := 11
const A_POST_TURN := 12
const A_HA_IN_B := 13
const A_HA_LOOP := 14
const A_HA_OUT := 15
const A_HA_IN := 16
const A_IDLE := 18
const A_IDLE_B := 19
# OPD part anims (p_dula00)
const P_HAND := 0
const P_GRAB := 1
const P_MOUTH := 4
const P_FLY := 6
const P_BURN0 := 16
const P_BURN_LAST := 21
const P_ASH := 22
const P_TURN := 24       # part 1: the whole-body turn sprite

const HAND := 15                      # joint holding the head (+0xcc[15])
const HAND_OFF := Vector2(15.0, 14.0) # 0x821c4528 / 0x821f8aa0: head offset from the hand, x by facing, turned by the hand angle
const FOOT := 12                      # +0xcc[12]: the stab probe joint
const FOOT_PROBE := 32.0              # 0x821bf808
const BLADE_OFF := 56.0               # 0x821037c4: the first ground blade sits 56 px ahead of the stick point (driver 0x82301d60)
const NOTICE := 200.0                 # 0x821f8c40: |dx|, |dy| of the player from the body
const BAND := 140.0                   # 0x821d4b54: preferred distance; +- the random band +0xf3d0 = rand(0, 100) for an attack pick
const WEIGHTS := [40.0, 30.0, 30.0]   # 0x821dab48: lunge, jump stab, head attack (pick 0x82307620)
const PATH_LUNGE := 80.0              # 0x821d64d0
const PATH_JUMP := 170.0              # 0x821dab00
const WAIT_T := 0.5                   # 0x82103838 state 12
const NEXT_T := 1.0                   # 0x82102fdc state 13 (solo)
const ABOVE_T := 0.3                  # 0x821c1240: player-above sample period (+0xf3e8)
const LUNGE_V := 150.0                # 0x821f8fd0
const LUNGE_UP_V := 100.0             # 0x821f8f10
const LUNGE_DECEL := 230.0            # 0x821dab10 (state 6)
const LUNGE_UP_DECEL := 120.0         # 0x821c3110 (state 7, the short lunge)
const JUMP_V := Vector2(104.65116, 348.83719)   # 0x821dfb60 / 0x821dfb64 (x forward, y up)
const JUMP_G := 811.2493              # 348.84 / 0.43 (0x821f91a0 / 0x821f9030): the rise lasts 0.43 s
const STUCK_T := 3.0                  # 0x821be748
const TOUCH := 90.0                   # 0x821f9330: broad rect +-90 around (x, y - 16) (0x821f89f0)
const HEAD_TOSS_V := 250.0            # 0x821c4440
const HEAD_TOSS_DIR := Vector2(1.0, -2.0)   # 0x821f8d40 (x by facing), normalised
const HEAD_G := 400.0                 # 0x821eb7e0
const HEAD_FALL := 80.0               # 0x821d64d0
const ROAM_MIN := 30.0                # 0x821bfa84
const ROAM_MAX := 150.0               # 0x821c4468
const ROAM_ACC := 60.0                # 0x821c3000
const ROAM_NEAR := 50.0               # 0x821c4524
const ROAM_T := 3.0                   # 0x821be748
const ROAM_JOINT := 1                 # +0xcc[1]: the roam point is relative to this joint of the body (listing 0x82308ab8), not to the player
const ROAM_X := Vector2(30.0, 50.0)   # 0x821f8b50 / 0x821f8b40: x offset, subtracted when facing right (skeleton +0x28 != 0), added facing left
const ROAM_Y := Vector2(-50.0, -30.0) # 0x821f8bd0 / 0x821f8c30
const STEER_KEEP := 0.7               # 0x821f8be0 (0x82308d20)
const STEER_TURN := 0.3               # 0x821f8a30
const RECALL_OFF := Vector2(32.0, -64.0)   # 0x821f8ec0 / 0x821f8ed0, x by facing
const GHOST_OFF := 10.0                # 0x82103b00: the ghost head spawns 10 px in front of the head (driver 0x82301d60)
const RECALL_T := 2.5                 # 0x821d4ac4
const AIM_T := 0.5
const RECOIL_DELAY := 0.2             # 0x82103d38
const RECOIL_V := 200.0               # 0x821d7aa4
const RECOIL_DECEL := 400.0           # 0x821eb7e0
const REST_T := 1.0
const SPIN := 2.0                     # turns per second (0x829206f4 = 2 pi, x 2.0 0x821d8f38)
const BURN_STEP := 0.5                # 0x82103838
const FIRE_SE_T := 0.1                # 0x821037d8: SE 0xab period while burning (head INFERRED the same)
const FADE_T := 1.0
const PIECE_T := 0.2                  # 0x82103d38: piece delay unit
const PIECE_G := 400.0                # 0x82305060: piece acceleration (0, 400) (splat 0x821f8ea0), velocity 0 at the start
const PIECE_FADE := 0.5               # 0x82103838
const PIECE_BOUNCE := Vector2(0.9, -0.5)   # 0x821f9210, 0x821f88c0
const PIECE_STOP := 20.0              # 0x820f8cdc
# 0x821dab9c: [joint, OPD frame, delay x 0.2 s] for the 20 pieces
const PIECES := [[0, 6, 6], [1, 7, 4], [2, 2, 5], [3, 0, 4], [4, 1, 3], [5, 4, 7], [6, 9, 7], [7, 11, 7], [8, 12, 7], [9, 10, 8],
	[10, 8, 9], [11, 5, 8], [12, 3, 9], [13, 19, 5], [14, 16, 4], [15, 49, 3], [16, 14, 2], [17, 44, 1], [18, 46, 7], [19, 47, 7]]
const SWORD_QUADS := [[0, 1, 2, 3], [4, 5, 6, 7]]   # pts4 records on joint 17 (the blade), box flags 0x40020081

const SE_STEP := 0xa0        # SE_EN_FINALGUARD_FOOTSTEP
const SE_THROW := 0xa1       # SE_EN_FINALGUARD_FURIAGE
const SE_JUMP := 0xa2        # SE_EN_FINALGUARD_FURIOROSHI
const SE_STAB := 0xa4        # SE_EN_FINALGUARD_JIMENTSUKI
const SE_THRUST := 0xa6      # SE_EN_FINALGUARD_TSUKI
const SE_BREAK := 0xa7       # SE_EN_YOROI_LARGE_OUT
const SE_FIRE := 0xab        # SE_EN_FIRE_OUT

# effects (checklist 7)
const NECK_R := 2.0          # 0x821d8f38: neck flame burst radius
const NECK_T := 3.5          # 0x821ca2ac: neck flame burst duration
const NECK_N := 60           # 0x3c: neck flame objects
const NECK_SCALE := 0.6      # 0x821c5144
const NECK_V := Vector2(0.0, -100.0)   # 0x821d8780
const RING_R := 3.0          # 0x821be748
const RING_T := 0.6          # 0x821c5144
const RING_N := 6            # head ring objects per emitter
const RING_SCALE := 0.5      # 0x82103838
const RING_V := Vector2(0.0, -80.0)    # 0x821c3004
const RING_TICK := 0.5       # 0x82103838: ring period in the burn states
const RING_SEGS := 5         # 0x82309540 loop: 5 emitters at i x 72 deg
const FLAME_JIT := 10.0      # 0x821dfcf8 / 0x821dfcf4: +-10 deg angle jitter (flame start, and each ring emitter at its creation)
const FLAME_ANIM := 0x3b     # flame start 0x823097f0: fx +0x66 = anim 0x3b gekka_hire_0 (frames 438..450, 3 ticks each)
const FLAME_SHIFT := 0x97    # fx +0x58 / sprite +0x54 = palette row 0x97
const RING_TURN := PI        # 0x82103530: ring emitter angle offset +0x64 += pi x dt each head update
const SMOKE_LIFE := 2.5      # 0x821d4ac4: piece smoke life
const SMOKE_S0 := 1.0        # 0x82102fdc
const SMOKE_S1 := 1.5        # 0x821c67c8
const SMOKE_RISE := 20.0     # 0x820f8cdc
const SMOKE_ALPHA := 0x80    # 0xffffff80

var sub := 0                 # +0xf3b4
var t := 0.0                 # +0xf4c4 / +0xf3c0 / +0xf3bc
var awake := false           # +0xf3a8
var dying := false           # +0xf3c4
var next_state := 0          # +0xf4dc
var atk_set := false         # +0xf3d4
var last_pick := 0           # +0xf3d8
var repeats := 0             # +0xf3dc
var band := 0.0              # +0xf3d0
var above := false           # +0xf3e8
var _above_t := 0.0          # +0xf3bc
var _prev_ty := 0.0          # +0xf3f0
var dash := 0.0              # +0xf3e0
var jump_v := Vector2.ZERO   # +0xf3e0 / +0xf3e4
var stab := false            # +0xf3fc
var sword := false           # +0xf3fd: sword boxes on
var stuck_at := Vector2.ZERO # +0xf3f4
var from_throw := false      # +0xf4be
var snap := true             # +0xf430: floor snap (post-think 0x82308640)
var touched := false         # +0xf410
var blocked := false         # +0x115
var _se_a := false           # +0xf41c
var _se_b := false           # +0xf41d
var jp: JntPlayer
var sounds: Array = []
var on_se: Callable = Callable()
var spawn_shot: Callable = Callable()
var players_fn: Callable = Callable()
var room_at: Callable = Callable()
var _prev_step := 0
var _stepped := false
var _cycle := false
# head (+0xf45c pos, +0xf464 angle, +0xf454 dir, +0xf450 speed, +0xf440 goal, +0xf478 timer)
var hstate := H_LOAD
var head_pos := Vector2.ZERO
var head_angle := 0.0
var head_flip := false
var hdir := Vector2.ZERO
var hspeed := 0.0
var hgoal := Vector2.ZERO
var ht := 0.0
var wobble := false          # +0xf474
var spinning := false        # +0xf46c
var _spin_n := 0             # +0xf46d
var recoil := 0.0            # +0xf480
var head_alpha := 255.0      # +0xf48c
var head_done := true        # +0xf484
var _burn_anim := P_BURN0    # +0xf488
var _fire_t := 0.0           # +0xf47c / body sub 2
var ghosts := 0              # tests
var blades := 0
var fx_n := 0                # tests: flame / smoke effects spawned
var _opd_anims: Array = []
var head: Dictionary = {}
var turn_spr: Dictionary = {}
var _pieces: Array = []
var _ring_n := 0             # 0x82309540: ring index (n x 20 deg)
var _ring_base := 0.0        # the ring's random base rotation
var _ring_t := 0.0           # 0.5 s ring period
var _neck_fx: FxBurst = null # neck flame emitter (+0xf530 handle), follows pts4 record 8 and turns with joint 1 (0x82309b20)
var _ring_fx: Array = []     # ring emitters (+0xf534.., 20 slots), follow the head and turn by RING_TURN (0x82309b20)
static var _flame_mat: ShaderMaterial = null

func setup(dir: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir, enemy_json, p_target, is_hard)
	spr.visible = false   # OPD frames are joint parts; the skeleton draws the body, the head and turn parts are drawn below
	jp = JntPlayer.new()
	add_child(jp)
	jp.ground_anchor = true
	jp.load_dir(dir)
	_opd_anims = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json")).anims
	head = _make_part(10)
	turn_spr = _make_part(0)
	turn_spr.spr.visible = false
	_place_sprite()

func _place_sprite() -> void:
	if jp != null:
		jp.flip = facing != art_dir   # jnt +0x28 = facing right (the art faces left)

func _right() -> bool:
	return facing > 0

# ---- OPD parts (part 0 = head, part 1 = turn sprite) ----------------------------------------------------------------------------------
func _make_part(z: int) -> Dictionary:
	var s := Sprite2D.new()
	s.centered = false
	s.material = jp.sprites[0].material
	s.z_index = 40 + z
	add_child(s)
	return {"spr": s, "anim": -1, "t": 0.0, "loop": true, "done": false, "cur": -1}

func _pplay(p: Dictionary, anim: int, loop: bool) -> void:   # 0x8225cec0
	p.anim = anim
	p.loop = loop
	p.t = 0.0
	p.done = false
	p.cur = -1
	_pshow(p)

func _ptotal(p: Dictionary) -> float:
	var n := 0.0
	for st in _opd_anims[p.anim].steps:
		n += float(st.dur)
	return n

func _ptick(p: Dictionary, dt: float) -> void:
	if p.anim < 0 or p.done:
		return
	p.t += dt * 60.0
	var tot := _ptotal(p)
	if p.loop:
		p.t = fmod(p.t, tot)
	elif p.t >= tot:
		p.t = tot - 0.001
		p.done = true
	_pshow(p)

func _pshow(p: Dictionary) -> void:
	if p.anim < 0:
		return
	var acc := 0.0
	var steps: Array = _opd_anims[p.anim].steps
	var fr := int(steps[-1].frame)
	for st in steps:
		acc += float(st.dur)
		if p.t < acc:
			fr = int(st.frame)
			break
	p.cur = fr

func _pdraw(p: Dictionary, at: Vector2, rot: float, flip: bool, alpha: float) -> void:
	var s: Sprite2D = p.spr
	if p.cur < 0 or p.cur >= jp.frames.size() or jp.frames[p.cur].tex == null:
		s.texture = null
		return
	var f = jp.frames[p.cur]
	s.texture = f.tex
	s.flip_h = flip
	s.offset = Vector2(-f.ox - f.w if flip else f.ox, f.oy)
	s.position = at
	s.rotation = rot
	s.modulate.a = clampf(alpha / 255.0, 0.0, 1.0)

# ---- states -----------------------------------------------------------------------------------------------------------------------
func _init_state() -> void:
	_snap_floor()
	jp.play(A_LOAD, true)
	state = S_LOAD
	hstate = H_LOAD

func _go(s: int) -> void:   # 0x82303040: previous kept at +0xf3b0, sub 0; pokes the head (if alive)
	state = s
	sub = 0
	if hstate > 0x10:
		return
	if s == S_THROW:
		hstate = H_GRAB
	elif s == S_TURN:
		hstate = H_TURN
	elif s == S_HEAD_ATK:
		hstate = H_RECALL

func _play(a: int, loop: bool) -> void:
	jp.play(a, loop)
	_prev_step = jp.step
	_stepped = false
	_cycle = false

func _se(id: int, at = null) -> void:
	sounds.append(id)
	var p: Vector2 = position if at == null else at
	if on_se.is_valid():
		on_se.call(id, p)
	else:
		SePlayer.play(id, p)

func _watch_anim() -> void:
	_cycle = jp.step < _prev_step
	_stepped = jp.step != _prev_step
	_prev_step = jp.step

func _at_step(n: int) -> bool:   # jnt +0x48 bit 3 (a new step began) and step == n
	return _stepped and jp.step == n

func _think(dt: float) -> void:
	if state == S_GONE:
		return
	_watch_anim()
	blocked = false
	_touch_test()
	if target != null:   # every 0.3 s: the player above the Dullahan now and at the last sample -> +0xf3e8 (picks the short lunge)
		_above_t += dt
		if _above_t >= ABOVE_T:
			above = position.y > target.position.y and position.y > _prev_ty
			_prev_ty = target.position.y
			_above_t = 0.0
	match state:
		S_LOAD:
			if hstate == H_LOAD:   # driver 0x82301838: the head is placed in the hand, part anim 0
				hstate = H_HAND
				_pplay(head, P_HAND, true)
				head_pos = _hand_point()
				_play(A_LOAD, true)
			_go(S_IDLE)
		S_IDLE:
			if sub == 0:
				_play(A_LOAD, true)
				sub = 1
			else:
				_decide()
		S_THROW: _throw()
		S_FWD, S_BACK: _walk()
		S_TURN: _turn(dt)
		S_LUNGE, S_LUNGE_UP: _lunge(dt)
		S_JUMP: _jump(dt)
		S_HEAD_ATK: _head_attack()
		S_DEATH: _death(dt)
		S_WAIT: _wait(dt)
		S_NEXT: _next(dt)
	if state != S_GONE:
		_head(dt)
	_flame_follow(dt)
	_root_move()
	_post_think()
	_draw_parts()

# Root motion of the planted foot (jnt +0x3c copied to the object while the anim is unchanged); walls stop it (post-think wall probes).
func _root_move() -> void:
	var rm := jp.take_root_dx()
	if not jp.ground_anchor or rm == 0.0:
		return
	if _solid(position + Vector2(signf(rm) * 12.0, -30.0)):
		blocked = true
		return
	position.x += rm

# 0x82308640: floor snap while +0xf430 (3 probes 0x82243ac0; Godot: 16 px down, 8 up); the wall flag +0x115 for the jump.
func _post_think() -> void:
	if snap and is_solid.is_valid():
		position.y = BodyProbe.drop_to_floor(is_solid, position, 16, 8)

# ---- decide 0x82302b70 -------------------------------------------------------------------------------------------------------------
func _notice() -> bool:   # 0x823087d8
	if target == null:
		return false
	var d := target.position - position
	if absf(d.x) > NOTICE or absf(d.y) > NOTICE:
		return false
	if room_at.is_valid():
		return room_at.call(position + Vector2(0, -40)) == room_at.call(target.position)
	return true

func _pick() -> int:   # 0x82307620: weights with the last pick divided by (repeats + 1), half the cut shared out to the others
	var w: Array = WEIGHTS.duplicate()
	if last_pick < 3 and repeats != 0:
		w[last_pick] = w[last_pick] / float(repeats + 1)
		var give: float = (WEIGHTS[last_pick] - w[last_pick]) * 0.5
		for i in 3:
			if i != last_pick:
				w[i] += give
	var r := rng.randf_range(0.0, 100.0)
	var acc := 0.0
	for i in 3:
		if r >= acc and r < acc + float(w[i]):
			return i
		acc += float(w[i])
	return 4

# 0x82308f38(dir, dist): a wall ray from the body over dist (probe height INFERRED 16 px up), then floor at the end (within 24 px, 8 px steps).
func path_ok(d: float, dist: float) -> bool:
	if not is_solid.is_valid():
		return true
	var x := 8.0
	while x <= dist:
		if _solid(position + Vector2(d * x, -16.0)):
			return false
		x += 8.0
	var end := position + Vector2(d * dist, 0.0)
	for i in 4:
		if _solid(end + Vector2(0.0, 8.0 * i)):
			return true
	return false

func _decide() -> void:
	if dying:
		_go(S_DEATH)
		return
	if not awake:
		if not _notice():
			return
		awake = true
		next_state = S_THROW
	elif state == S_IDLE:
		next_state = S_THROW
	elif target != null:
		var dx := target.position.x - position.x
		var d := 1.0 if dx > 0.0 else -1.0
		var ad := absf(dx)
		if (dx > 0.0) == _right():   # the player is in front
			if not atk_set and BAND - band <= ad and ad <= BAND + band:
				var p := _pick()
				if p == 4:
					atk_set = false
					repeats = 0
				else:
					atk_set = true
					repeats = repeats + 1 if p == last_pick else 1
				last_pick = p
			if atk_set:
				atk_set = false
				match last_pick:
					0: next_state = (S_LUNGE_UP if above else S_LUNGE) if path_ok(d, PATH_LUNGE) and path_ok(-d, BAND) else S_HEAD_ATK
					1: next_state = S_JUMP if path_ok(d, PATH_JUMP) else S_HEAD_ATK
					_: next_state = S_HEAD_ATK
				# GAP: the alternative "walk back" branch (owner flag 8 via 0x825c09a8, meaning not traced) is left out
			elif ad >= BAND:
				next_state = S_FWD if path_ok(d, BAND) else S_BACK
			else:
				next_state = S_FWD if not path_ok(-d, BAND) else S_BACK
		else:
			next_state = S_TURN
	_go(S_NEXT)

func _wait(dt: float) -> void:   # 0x82305580
	if sub == 0:
		_play(A_IDLE_B if jp.anim == A_PRE_TURN_B else A_IDLE, true)
		t = 0.0
		snap = true
		vel = Vector2.ZERO
		sub = 1
	if dying:
		_decide()
		return
	t += dt
	if t > WAIT_T:
		_decide()

func _next(dt: float) -> void:   # 0x82305700 (solo path; the net path waits for the host's packet 0x82302000)
	if hstate > 0x10:
		_go(S_DEATH)
		return
	if sub == 0:
		if from_throw:
			from_throw = false
			_play(A_IDLE_B if jp.anim == A_PRE_TURN_B else A_IDLE, true)
		jp.visible = true
		turn_spr.spr.visible = false
		t = 0.0
		snap = true
		sub = 1
	t = minf(t, NEXT_T) + dt
	if t > NEXT_T:
		_go(next_state)

func _throw() -> void:   # 0x823030c0
	match sub:
		0:
			if hstate == H_READY:
				sub = 1
			if dying:
				_go(S_DEATH)
		1:
			_play(A_THROW, false)
			sub = 2
		2:
			if _at_step(5):
				_se(SE_THROW)
				if hstate <= 0x10:
					hstate = H_TOSS
			if jp.finished:
				band = rng.randf_range(0.0, 100.0)
				sub = 3
		3:
			from_throw = true
			_go(S_WAIT)

func _walk() -> void:   # 0x82303360 / 0x82303550
	if sub == 0:
		_play(A_FWD if state == S_FWD else A_BACK, false)
		vel = Vector2(float(facing) * (1.0 if state == S_FWD else -1.0), 0.0)   # 0x82303278(+-1): root motion walks
		sub = 1
		return
	if state == S_FWD:
		if _at_step(2) or _at_step(6):
			_se(SE_STEP)
	else:
		if _at_step(5) or _at_step(1):
			_se(SE_STEP)
		if _at_step(6) or _at_step(2):
			_se(SE_STEP)
	if jp.finished:
		band = rng.randf_range(0.0, 100.0)
		_go(S_WAIT)

func _turn(dt: float) -> void:   # 0x823037a0
	match sub:
		0:
			_play(A_PRE_TURN_B if jp.anim == A_PRE_TURN_B else A_PRE_TURN, false)
			vel = Vector2.ZERO
			sub = 1
		1:
			if not jp.finished:
				return
			jp.visible = false
			facing = -facing
			turn_spr.spr.visible = true
			_pplay(turn_spr, P_TURN, false)
			_se_a = false
			_se_b = false
			sub = 2
		2:
			_ptick(turn_spr, dt)
			var tk: float = turn_spr.t   # part anim time in ticks (+0x14)
			if tk >= 20.0 and tk < 70.0 and not _se_a:
				_se(SE_STEP)
				_se_a = true
			elif tk >= 70.0 and not _se_b:
				_se(SE_STEP)
				_se_b = true
				_se_a = false
			elif tk > 124.0 and not _se_a:
				_se(SE_STEP)
				_se_a = true
			if not turn_spr.done:
				return
			jp.visible = true
			turn_spr.spr.visible = false
			_play(A_POST_TURN, false)
			sub = 3
		3:
			if jp.finished:
				sub = 4
		_:
			_go(S_WAIT)

func _lunge(dt: float) -> void:   # 0x82303ba0 / 0x82304028
	var up := state == S_LUNGE_UP
	match sub:
		0:
			_play(A_LUNGE_UP if up else A_LUNGE, false)
			vel = Vector2(float(facing), 0.0)
			dash = LUNGE_UP_V if up else LUNGE_V
			sub = 1
		1:
			if _at_step(8 if up else 9):
				_se(SE_STEP)
			if _at_step(7 if up else 8):
				sword = true
				_se(SE_THRUST)
				sub = 2
		2:
			dash = maxf(dash - (LUNGE_UP_DECEL if up else LUNGE_DECEL) * dt, 0.0)
			var dx := float(facing) * dash * dt
			if dx != 0.0 and not _solid(position + Vector2(signf(dx) * 12.0, -30.0)):
				position.x += dx
			if _at_step(12):
				sword = false
			if jp.finished:
				sword = false
				sub = 3
		_:
			_go(S_WAIT)

func _jump(dt: float) -> void:   # 0x823044b0
	match sub:
		0:
			_play(A_JUMP, false)
			vel = Vector2(float(facing), 0.0)
			jump_v = JUMP_V
			stab = false
			sub = 1
		1:
			if _at_step(3):   # off the ground: no floor snap, no anchor (+0x50 = 4)
				snap = false
				jp.ground_anchor = false
				_se(SE_JUMP)
				stab = false
				sub = 2
		2:
			if not stab and _at_step(5):
				stab = true
				sword = true
				_se(SE_STAB)
			if blocked:
				jump_v.x = 0.0
			jump_v.y -= JUMP_G * dt
			var nx := position.x + float(facing) * jump_v.x * dt
			if _solid(Vector2(nx + float(facing) * 12.0, position.y - 30.0)):
				blocked = true
				jump_v.x = 0.0
				nx = position.x
			position = Vector2(nx, position.y - jump_v.y * dt)
			if stab:
				var tip := foot_tip()
				if _solid(tip):   # 0x823c31d8 & 3 (one-way 0x20 excluded: StageHit.point already leaves one-way plates out)
					sword = false
					var fy := BodyProbe.drop_to_floor(is_solid, tip - Vector2(0, FOOT_PROBE), int(FOOT_PROBE) + 1)
					stuck_at = Vector2(position.x, position.y + (fy - tip.y))
					position = stuck_at
					_make_blade(Vector2(tip.x + float(facing) * BLADE_OFF, fy))
					sub = 3
		3:   # held at the stick point (+0xf3f4) until anim 4 ends; then +0x50 = 0x60 (anchor back on) and the floor snap
			position = stuck_at
			if jp.finished:
				jp.ground_anchor = true
				snap = true
				_play(A_STUCK, true)
				t = 0.0
				sub = 4
		4:
			t += dt
			if t >= STUCK_T and _cycle:
				_play(A_PULL, false)
				sub = 5
		5:
			if jp.finished:
				sub = 6
		_:
			blocked = false
			_go(S_WAIT)

func foot_tip() -> Vector2:   # +0xcc[12] point + (0, 32)
	return position + jp.joint_pos(FOOT) + Vector2(0.0, FOOT_PROBE)

func _make_blade(at: Vector2) -> void:   # driver 0x82301d60 on +0xf4bc (point lanes lost: the stab point, INFERRED)
	blades += 1
	var b := EnemyGroundBlade.make(at, facing, atk)
	b.is_solid = is_solid
	b.spawn_shot = spawn_shot
	if spawn_shot.is_valid():
		spawn_shot.call(b)
	elif get_parent() != null:
		get_parent().add_child(b)

func _head_attack() -> void:   # 0x82304e80
	match sub:
		0:
			_play(A_HA_IN_B if jp.anim == A_PRE_TURN_B else A_HA_IN, false)
			vel = Vector2.ZERO
			sub = 1
		1:
			if jp.finished:
				_play(A_HA_LOOP, true)
				sub = 3
		3:
			if dying or head_done:
				_play(A_HA_OUT, false)
				sub = 4
		4:
			if jp.finished:
				sub = 5
		_:
			_go(S_WAIT)

# ---- head 0x82305a40 ---------------------------------------------------------------------------------------------------------------
func _hand_point() -> Vector2:   # hand joint + (+-15, 14) turned by the hand angle (x sign by facing)
	var off := Vector2(HAND_OFF.x * (1.0 if _right() else -1.0), HAND_OFF.y)
	var s: Sprite2D = jp.sprites[HAND]
	return position + jp.joint_pos(HAND) + off.rotated(s.rotation)

func _roam_point() -> Vector2:   # 0x82308ab8: body position (+0x58) + joint 1 point (+0xcc[1]) + (rx behind the facing, ry above)
	var base := position + jp.joint_pos(ROAM_JOINT)
	var rx := rng.randf_range(ROAM_X.x, ROAM_X.y)
	var ry := rng.randf_range(ROAM_Y.x, ROAM_Y.y)
	return base + Vector2(-rx if _right() else rx, ry)

func _steer(goal: Vector2) -> void:   # 0x82308d20: blend the heading toward the goal
	var to := goal - head_pos
	if to.length() < 0.0001:
		return
	var nd := hdir * STEER_KEEP + to.normalized() * STEER_TURN
	if nd.length() > 0.0001:
		hdir = nd.normalized()

func _head(dt: float) -> void:
	if hstate == H_LOAD or hstate == H_GONE:
		return
	_ptick(head, dt)
	match hstate:
		H_HAND, H_GRAB, H_HOLD, H_READY:
			head_pos = _hand_point()
			head_angle = (jp.sprites[HAND] as Sprite2D).rotation
			head_flip = _right()
			if hstate == H_GRAB:
				_pplay(head, P_GRAB, false)
				hstate = H_HOLD
			elif hstate == H_HOLD and head.done:
				hstate = H_READY
		H_TOSS:
			_pplay(head, P_FLY, true)
			hspeed = HEAD_TOSS_V
			hdir = Vector2(HEAD_TOSS_DIR.x * (1.0 if _right() else -1.0), HEAD_TOSS_DIR.y).normalized()
			ht = 0.0
			spinning = true
			_spin_n = 0
			hstate = H_FLY
		H_FLY:
			head_pos += hdir * hspeed * dt
			var v := hdir * hspeed + Vector2(0.0, HEAD_G * dt)
			hspeed = v.length()
			hdir = v.normalized()
			if v.y >= HEAD_FALL:
				_go_pick()
		H_PICK:
			_go_pick()
		H_ROAM:
			ht += dt
			if state != S_HEAD_ATK and head.done:
				_pplay(head, P_FLY, false)
			head_pos += hdir * hspeed * dt
			if wobble:   # +0xf474: a small bob (amplitude lane lost, INFERRED 1 px at 0.628 rad per 60 Hz frame)
				head_pos.y += sin(ht * 60.0 * 0.6283185) * 0.5
			_steer(hgoal)
			if (hgoal - head_pos).length() >= ROAM_NEAR:
				hspeed += ROAM_ACC * dt
			else:
				hspeed -= ROAM_ACC * dt
			hspeed = clampf(hspeed, ROAM_MIN, ROAM_MAX)
			if state != S_HEAD_ATK:
				if ht >= ROAM_T:
					ht = 0.0
					_go_pick()
			elif ht >= RECALL_T:
				ht = 0.0
				hstate = H_OPEN
		H_TURN:
			_pplay(head, P_FLY, false)
			hstate = H_TURN2
		H_TURN2:
			if head.t >= _ptotal(head) * 0.5:
				head_flip = not head_flip
				_pplay(head, P_FLY, false)
				_go_pick()
		H_RECALL:
			head_done = false
			hgoal = position + Vector2(RECALL_OFF.x * (1.0 if _right() else -1.0), RECALL_OFF.y)
			ht = 0.0
			_pplay(head, P_MOUTH, true)
			hstate = H_ROAM
		H_OPEN:
			_pplay(head, P_MOUTH, false)
			ht = 0.0
			hstate = H_AIM
		H_AIM:
			ht += dt
			if ht >= AIM_T:
				ht = 0.0
				hstate = H_SPIT
				_spit()
		H_SPIT:
			ht += dt
			if absf(recoil) > 0.00001:
				recoil -= RECOIL_DECEL * dt
				# exe: > 0 keeps moving; a remainder under 1e-5 would re-arm the 200 px/s recoil (fixed 1/60 s steps hit that), so Godot ends it there
				if recoil > 0.00001:
					head_pos.x -= float(facing) * recoil * dt   # backward (sign lane lost: INFERRED away from the facing)
				else:
					recoil = 0.0
					ht = 0.0
					hstate = H_REST
			elif ht >= RECOIL_DELAY:
				recoil = RECOIL_V
		H_REST:
			ht += dt
			if ht >= REST_T:
				head_done = true
				_go_pick()
		H_DIE:
			_pplay(head, P_BURN0, true)
			_burn_anim = P_BURN0
			ht = 0.0
			_fire_t = 0.0
			spinning = false
			hstate = H_BURN
		H_BURN:
			_fire_t += dt
			if _fire_t > FIRE_SE_T:
				_fire_t -= FIRE_SE_T
				_se(SE_FIRE, head_pos)
			_ring_t += dt
			if _ring_t >= RING_TICK:
				_ring_t -= RING_TICK
				_head_ring()
			ht += dt
			if ht >= BURN_STEP:
				_burn_anim += 1
				if _burn_anim == P_BURN_LAST:
					_pplay(head, P_BURN_LAST, false)
					hstate = H_LAST
				else:
					_pplay(head, _burn_anim, true)
				ht = 0.0
		H_LAST:
			if head.done:
				_pplay(head, P_ASH, true)
				ht = 0.0
				hstate = H_FADE
		H_FADE:
			ht += dt
			if ht < FADE_T:
				head_alpha = (FADE_T - ht) * 255.0
			else:
				head_alpha = 0.0
				hstate = H_GONE
	if spinning:
		_spin(dt)
	# the flame rings (0x82309540) now spawn in H_BURN above; the flame object's anim 0x97 is out of the com00 range (0..69) so the fire anim stands in

func _go_pick() -> void:   # head state 7
	wobble = rng.randf_range(0.0, 100.0) < 50.0
	_pplay(head, P_FLY, false)
	hspeed = ROAM_MIN
	hgoal = _roam_point()
	ht = 0.0
	if hdir == Vector2.ZERO:
		hdir = Vector2(-1.0 if _right() else 1.0, 0.0)
	hstate = H_ROAM

func _spin(dt: float) -> void:   # 0x82307530: 2 turns/s (left +, right -) until the angle has crossed 0 twice
	var prev := head_angle
	var a := head_angle + (1.0 if not _right() else -1.0) * TAU * SPIN * dt
	a = wrapf(a, -PI, PI)
	head_angle = a
	if absf(a) < PI * 0.5 and a * prev < 0.0:
		_spin_n += 1
		if _spin_n > 1:
			head_angle = 0.0
			_spin_n = 0
			spinning = false

func _spit() -> void:   # +0xf4bd -> driver 0x82301d60: 0x824d1708(0, 0x33, ..) at the head + (10 x facing, 0) (0x82103b00)
	ghosts += 1
	var cb := players_fn if players_fn.is_valid() else func() -> Array: return [target] if target != null else []
	var g := EnemyGhostChaser.launch(head_pos + Vector2(GHOST_OFF * float(facing), 0.0), facing, atk, cb)
	g.is_solid = is_solid
	CharlotteBound.tag(g, self)   # BS-C2: Ghost Chaser 1882
	if spawn_shot.is_valid():
		spawn_shot.call(g)
	elif get_parent() != null:
		get_parent().add_child(g)

# ---- effects 0x82309378 / 0x82309460 / 0x82309540 / 0x823096a0 / 0x82309bc0 -----------------------------------------------
func _fx_parent() -> Node:
	return get_parent() if get_parent() != null else self

# Flame object 0x821e3e70 (start 0x823097f0, re-read 2026-11-15): p_com00 anim 0x3b (fx +0x66; the old "anim 0x97" was the palette field),
# palette row 0x97 (fx +0x58 -> sprite +0x54), additive (fx +0x5b = sprite +0x8c = 1), flip 2 when rand(0, 100) < 50, angle = the emitter's angle
# (+0x28, copied by the emitter's place hook 0x822a7ef0) + rand(-10, +10) deg, the factory's velocity turned by that angle (0x8236e4f8).
# Layer 3 (emitter default), depth int(enemy depth) (ring) / int(skeleton depth - 0.001) (neck): just behind the body and head parts.
func _flame(at: Vector2, scale: float, v: Vector2, base_angle := 0.0) -> void:
	var f := FxSprite.spawn(_fx_parent(), FLAME_ANIM, at)
	if f == null:
		return
	if _flame_mat == null:
		_flame_mat = OpdLoader.make_material(FxSprite.DIR, OpdLoader.BLEND_ADD)
		if _flame_mat != null:
			_flame_mat.set_shader_parameter("palette_offset", FLAME_SHIFT)
			_flame_mat.set_shader_parameter("shift_all", true)
	f.material = _flame_mat
	f.z_index = DrawOrder.ENEMY - 1
	f.scale = Vector2.ONE * scale
	f.flip_x = rng.randf_range(0.0, 100.0) < 50.0
	f._place()
	var a := base_angle + deg_to_rad(rng.randf_range(-FLAME_JIT, FLAME_JIT))
	f.vel = v.rotated(a)
	f.rotation = a
	fx_n += 1

# Neck flame 0x823096a0 (death step 2, at pts4 record 8): burst radius 2, 3.5 s, 60 objects, scale 0.6, v (0, -100). Emitter +0x68 = joint 1's
# sprite angle now, +0x64 = 0; every death update (tail of 0x82305060) 0x82309b20 moves it to pts4 record 8 and sets its angle to
# joint 1's angle - +0x68 + +0x64.
func _neck_flame() -> void:
	if jp == null or jp.sk.points4.size() <= 8:
		return
	var at := _pts4_point(jp.sk.points4[8])
	_neck_fx = FxBurst.start(_fx_parent(), at, NECK_R, NECK_T, NECK_N, func(p: Vector2) -> void:
		_flame(p, NECK_SCALE, NECK_V, _burst_angle(_neck_fx)))   # the first object comes inside start(): angle 0
	if _neck_fx != null:
		_neck_fx.set_meta("start", _joint_angle(1))
		_neck_fx.set_meta("offset", 0.0)
		_neck_fx.set_meta("angle", 0.0)

# Head flame ring 0x82309540 (every 0.5 s in the burn states 0x11..0x13): 5 emitters at n x 20 deg + base + i x 72 deg + rand(-10, +10) deg
# (listing 0x8230740c..0x82307458), each radius 3, 0.6 s, 6 objects, scale 0.5, v (0, -80). Emitter +0x64 = +0x28 = that angle (wrapped
# to 0..2 pi), +0x68 = the head angle now; every head update +0x64 += pi dt and 0x82309b20 moves it to the head and sets its angle to
# head angle - +0x68 + +0x64.
func _head_ring() -> void:
	if _ring_base == 0.0:
		_ring_base = deg_to_rad(rng.randf_range(0.0, 360.0))
	for i in RING_SEGS:
		var a := fposmod(deg_to_rad(_ring_n * 20.0) + _ring_base + deg_to_rad(float(i) * 72.0) + deg_to_rad(rng.randf_range(-FLAME_JIT, FLAME_JIT)), TAU)
		var holder := {"b": null}
		var b := FxBurst.start(_fx_parent(), head_pos, RING_R, RING_T, RING_N, func(p: Vector2) -> void:
			_flame(p, RING_SCALE, RING_V, _burst_angle(holder.b) if holder.b != null else a))
		if b != null:
			holder.b = b
			b.set_meta("start", head_angle)
			b.set_meta("offset", a)
			b.set_meta("angle", a)
			_ring_fx.append(b)
	_ring_n += 1

# 0x82309b20 angle of an emitter: (owner angle now - +0x68) + +0x64, wrapped to 0..2 pi (0x821df6bc / 0x821df6c0).
func _burst_angle(b: FxBurst) -> float:
	if b == null or not is_instance_valid(b):
		return 0.0
	return b.get_meta("angle", 0.0)

func _joint_angle(j: int) -> float:
	if jp == null or jp.sprites.size() <= j or jp.sprites[j] == null:
		return 0.0
	return (jp.sprites[j] as Sprite2D).rotation

func _flame_follow(dt: float) -> void:
	if _neck_fx != null:
		if not is_instance_valid(_neck_fx):
			_neck_fx = null
		elif jp != null and jp.sk.points4.size() > 8:
			_neck_fx.position = _pts4_point(jp.sk.points4[8])
			_neck_fx.set_meta("angle", fposmod(_joint_angle(1) - float(_neck_fx.get_meta("start")) + float(_neck_fx.get_meta("offset")), TAU))
	var keep: Array = []
	for b in _ring_fx:
		if not is_instance_valid(b):
			continue
		b.set_meta("offset", float(b.get_meta("offset")) + RING_TURN * dt)
		b.position = head_pos
		b.set_meta("angle", fposmod(head_angle - float(b.get_meta("start")) + float(b.get_meta("offset")), TAU))
		keep.append(b)
	_ring_fx = keep

func _draw_parts() -> void:
	var hv := hstate != H_LOAD and hstate != H_GONE
	head.spr.visible = hv
	if hv:
		_pdraw(head, head_pos - position, head_angle, head_flip, head_alpha)
	if turn_spr.spr.visible:
		_pdraw(turn_spr, Vector2.ZERO, 0.0, _right(), 255.0)

# ---- death -------------------------------------------------------------------------------------------------------------------------
func _on_hit_alive() -> void:   # vt+0x84 0x823085d8: a hit wakes it
	awake = true

# V 2026-11-06 (play): only the flying head takes damage; the armour (the body boxes) is immortal and a hit on it deals 0 damage. The hit
# still wakes him. hit_part = index into hurt_boxes() set by the attacker (HitCheck.mark_part): body rects first, then the head box.
# Not read from the exe (which hit box slot takes the damage is the base hit 0x82246df0 with the head's slot +0x1c4): see dula00.md.
var hit_part := -1

func receive_hit(power: float, flags := 0, dragon_helm: Array = [], berserker: Array = []) -> float:
	var part := hit_part
	hit_part = -1
	if not removed and hp > 0.0 and part >= 0 and part < _body_rects().size():
		awake = true
		return 0.0
	return super.receive_hit(power, flags, dragon_helm, berserker)

func _on_death() -> void:   # vt+0x58 0x823085f8: the head starts burning; the body dies at its next decision point
	if state == S_DEATH or dying:
		return
	dying = true
	hstate = H_DIE
	sword = false

func _death(dt: float) -> void:   # 0x82305060
	match sub:
		0:
			_play(A_DEATH, false)
			vel = Vector2.ZERO
			sword = false
			sub = 1
		1:
			if _at_step(2):   # neck flame 0x823096a0 at pts4 record 8
				_neck_flame()
				_fire_t = 0.0
				sub = 2
		2:
			_fire_t += dt
			if not jp.finished or hstate != H_GONE:
				if _fire_t > FIRE_SE_T:
					_fire_t -= FIRE_SE_T
					_se(SE_FIRE)
				return
			_break_up()
			_se(SE_BREAK)
			sub = 3
		3:
			if _pieces_think(dt):
				state = S_GONE
				visible = false
				removed = true

func _break_up() -> void:   # 20 pieces (0x82309ca8), one per joint with its own OPD frame and delay
	snap = false
	for e in PIECES:
		var j: int = e[0]
		var s: Sprite2D = jp.sprites[j]
		var fr: int = e[1]
		var c := Sprite2D.new()
		c.centered = false
		c.material = s.material
		if fr < jp.frames.size() and jp.frames[fr].tex != null:
			var f = jp.frames[fr]
			c.texture = f.tex
			c.flip_h = s.flip_h
			c.offset = Vector2(-f.ox - f.w if s.flip_h else f.ox, f.oy)
		c.position = s.position
		c.rotation = s.rotation
		c.z_index = s.z_index
		add_child(c)
		jp.detached[j] = true
		_pieces.append({"n": c, "delay": float(e[2]) * PIECE_T, "t": 0.0, "v": Vector2.ZERO, "landed": false, "done": false,
			"w": rng.randf_range(PI / 12.0, PI / 4.0) * (1.0 if rng.randi() % 2 == 0 else -1.0)})
	for s in jp.sprites:
		s.visible = false

func _pieces_think(dt: float) -> bool:   # 0x82309e48 per piece; true when all are done
	var all_done := true
	for p in _pieces:
		if p.done:
			continue
		all_done = false
		var c: Sprite2D = p.n
		p.t += dt
		if not p.landed and p.t <= p.delay:   # +0x30 delay, then it falls (+0x29)
			continue
		p.v.y += PIECE_G * dt
		c.position += p.v * dt
		c.rotation += p.w * dt
		if _solid(position + c.position):
			if not p.landed:
				p.landed = true   # piece smoke 0x82309bc0 (first floor touch)
				FxSprite.smoke(_fx_parent(), position + c.position, SMOKE_LIFE, SMOKE_S0, SMOKE_S1, SMOKE_RISE, SMOKE_ALPHA)
				fx_n += 1
				p.t = 0.0
			p.v = Vector2(p.v.x * PIECE_BOUNCE.x, p.v.y * PIECE_BOUNCE.y)
			if absf(p.v.y) < PIECE_STOP:
				p.v = Vector2.ZERO
				p.w = 0.0
				c.position.y -= 1.0
		if p.landed:
			if p.t >= PIECE_FADE:
				p.done = true
				c.visible = false
			else:
				c.modulate.a = 1.0 - p.t / PIECE_FADE
	return all_done

# ---- boxes 0x82307780 --------------------------------------------------------------------------------------------------------------
# A broad rect +-90 around (x, y - 16) (0x40000000) latches +0xf410 when a player touches it. Before that the skeleton's bounds rect hurts
# only (0x40000018); after it the 9 pts8 records (all type 3: hurt + contact 0x40020019, half per frame; Godot all every frame); in the turn
# a rect over the turn sprite (0x40020019, lanes lost: INFERRED +-24 x 128). The head part's frame box: hurt + contact (0x40000009).
# While +0xf3fd: the sword's two pts4 quads on joint 17 (0x40020081; Godot: their bounding rects).
func _touch_test() -> void:
	if touched or target == null:
		return
	var c := position + Vector2(0, -16)
	if absf(target.position.x - c.x) <= TOUCH and absf(target.position.y - c.y) <= TOUCH:
		touched = true

func _body_rects() -> Array:
	if jp == null or jp.wx.is_empty() or state == S_GONE or (state == S_DEATH and sub >= 3):
		return []
	if state == S_TURN and turn_spr.spr.visible:
		return [Rect2(position.x - 24.0, position.y - 128.0, 48.0, 128.0)]
	if not touched:
		return [_bounds()]
	var out: Array = []
	for r in jp.sk.points8:
		out.append(_pts_box(r))
	return out

func _bounds() -> Rect2:   # 0x823cf748 (INFERRED: the joint points)
	var r := Rect2(position + jp.joint_pos(0), Vector2.ZERO)
	for j in jp.wx.size():
		r = r.expand(position + jp.joint_pos(j))
	return r

func _head_rect() -> Array:
	if hstate == H_LOAD or hstate == H_GONE or head.cur < 0:
		return []
	var f = jp.frames[head.cur]
	if f.boxes.is_empty():
		return []
	var b = f.boxes[0]
	var x0 := -float(b.x) - float(b.w) if head_flip else float(b.x)
	return [Rect2(head_pos + Vector2(x0, float(b.y)), Vector2(float(b.w), float(b.h)))]

func sword_rects() -> Array:
	if not sword or jp == null:
		return []
	var out: Array = []
	for q in SWORD_QUADS:
		var r := Rect2()
		for k in q.size():
			var p := _pts4_point(jp.sk.points4[q[k]])
			r = Rect2(p, Vector2.ZERO) if k == 0 else r.expand(p)
		out.append(r)
	return out

func boxes() -> Array:
	return _body_rects() + _head_rect() + sword_rects()

func hurt_boxes() -> Array:
	return _body_rects() + _head_rect()

func contact_boxes() -> Array:   # EnemyBase.contact_damage ignores a dead enemy (hp 0) while the boxes stay up through the death anim
	var out: Array = []
	if touched:
		out = _body_rects()
	return out + _head_rect() + sword_rects()

# pts8 record as Gergoth's / the Gurkha Master's (docs/JNT2.md)
func _pts_box(r: Array) -> Rect2:
	var j := int(r[5])
	var jpos := jp.joint_pos(j)
	var a: float = -float(jp.wa[j]) if jp.flip else float(jp.wa[j])
	var th := a * TAU / 65536.0 + float((int(r[0]) << 8) | int(r[1])) * TAU / 65536.0
	var b4 := int(r[4])
	var sx := -1.0 if jp.flip != (((b4 >> 3) & 1) == 1) else 1.0
	var sy := -1.0 if (b4 & 0x10) != 0 else 1.0
	var d := float(r[2])
	var cx := position.x + jpos.x + sx * cos(th) * d
	var cy := position.y + jpos.y + sy * sin(th) * d
	var hw := float(int(r[3]) >> 1)
	var hh := float(b4 >> 1)
	return Rect2(cx - hw, cy - hh, hw * 2.0, hh * 2.0)

# pts4 record (0x823cf310): u16 angle, distance, joint (INFERRED layout, as pts8 without the size bytes)
func _pts4_point(r: Array) -> Vector2:
	var j := int(r[3])
	var jpos := jp.joint_pos(j)
	var a: float = -float(jp.wa[j]) if jp.flip else float(jp.wa[j])
	var th := a * TAU / 65536.0 + float((int(r[0]) << 8) | int(r[1])) * TAU / 65536.0
	var sx := -1.0 if jp.flip else 1.0
	var d := float(r[2])
	return position + jpos + Vector2(sx * cos(th) * d, sin(th) * d)

func _reset() -> void:
	for p in _pieces:
		p.n.queue_free()
	_pieces.clear()
	jp.detached.clear()
	jp.visible = true
	jp.ground_anchor = true
	awake = false
	dying = false
	touched = false
	sword = false
	snap = true
	atk_set = false
	repeats = 0
	head_alpha = 255.0
	head_done = true
	head_angle = 0.0
	spinning = false
	sounds.clear()
	fx_n = 0
	_ring_n = 0
	_ring_base = 0.0
	_ring_t = 0.0
	position = spawn_pos
	_snap_floor()
	_init_state()

# EnemyAimPoint (AIM-2, aux 0x82301d60): the head point (+0xf45c / +0xf460) while the skeleton exists; before it is loaded the position.
func aim_point() -> Vector2:
	return head_pos if state != S_LOAD or head_pos != Vector2.ZERO else position
