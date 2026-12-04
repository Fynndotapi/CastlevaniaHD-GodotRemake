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
const PLACE_RAY := 256.0             # driver placement ray 0x8224ecc8
const FLOOR_DX := [0.0, 16.0, -16.0] # post-think 0x82308640: the 3 anchor feet
const WALL_PROBES := [Vector2(40, 40), Vector2(40, 5), Vector2(40, -30)]   # 0x82243a78 x 3 (relative to the skeleton origin)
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
var snap := true             # +0xf430: the anchor feet are registered again each Think (post-think 0x82308640)
var touched := false         # +0xf410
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

func _init() -> void:
	exe_terrain = EnemyTerrain.new()   # BT-6d: exe_pt 0, the position is the anchor ground contact; the probes are offset from it each Think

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
	if hit != null:
		position = BodyProbe.exe_place(hit, spawn_pos, PLACE_RAY)   # driver 0x8224ecc8; no floor within the ray: unchanged, the base gravity drops it
	snap = true
	exe_terrain.gravity_on = true
	exe_terrain.clear()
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
	_register_probes()
	_draw_parts()

# Root motion of the planted foot (jnt +0x3c copied to the object while the anim is unchanged); the base collision pushes it out of walls.
func _root_move() -> void:
	var rm := jp.take_root_dx()
	if jp.ground_anchor:
		position.x += rm

# Post-think 0x82308640 (end of Think): while +0xf430 and the pose has an anchor the counts are cleared and 3 feet registered at the anchor foot x
# (int joint x) + {0, 16, -16}, one px above the anchor contact (relative to the position = the contact); else the last feet stay. Then 3 walls
# while moving and not turning (raw x; the base step mirrors them (x + 1) * s). The base step answers: landing, slope, push-out, gravity.
func _register_probes() -> void:
	if state == S_LOAD or state == S_GONE:   # gate +0xf3a9
		return
	if snap:
		_register_feet()
	if state != S_TURN and absf(vel.x) > 1e-5:
		for p in WALL_PROBES:
			exe_terrain.add_wall(Vector2(p.x, p.y + jp.anchor_off.y))

func _register_feet() -> void:
	if jp.wx.is_empty():
		return
	var pose: Dictionary = jp.sk.poses[jp.from_pose]
	var a := int(pose.anchor)
	if a < 0:
		return
	exe_terrain.clear()
	var jpos := jp.joint_pos(a)
	var ax := float(int(position.x + jpos.x) - int(position.x))
	var ay := float(int(position.y + jpos.y + float(pose.anchorY) * jp.body_scale) - 1 - int(position.y))
	for dx in FLOOR_DX:
		exe_terrain.add_foot(Vector2(ax + dx, ay))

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

var _bd := DullahanBody.new(self)   # M10 P4: dullahan_body.gd
func _decide() -> void:
	_bd._decide()
func _jump(dt: float) -> void:
	_bd._jump(dt)
func _lunge(dt: float) -> void:
	_bd._lunge(dt)
func _next(dt: float) -> void:
	_bd._next(dt)
func _pick() -> int:
	return _bd._pick()
func _throw() -> void:
	_bd._throw()
func _turn(dt: float) -> void:
	_bd._turn(dt)
func _wait(dt: float) -> void:
	_bd._wait(dt)
func _walk() -> void:
	_bd._walk()
func path_ok(d: float, dist: float) -> bool:
	return _bd.path_ok(d, dist)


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

var _hd := DullahanHead.new(self)   # M10 P4: dullahan_head.gd
func _draw_parts() -> void:
	_hd._draw_parts()
func _flame(at: Vector2, scale: float, v: Vector2, base_angle := 0.0) -> void:
	_hd._flame(at, scale, v, base_angle)
func _flame_follow(dt: float) -> void:
	_hd._flame_follow(dt)
func _fx_parent() -> Node:
	return _hd._fx_parent()
func _hand_point() -> Vector2:
	return _hd._hand_point()
func _head(dt: float) -> void:
	_hd._head(dt)
func _neck_flame() -> void:
	_hd._neck_flame()
func _spin(dt: float) -> void:
	_hd._spin(dt)
func _spit() -> void:
	_hd._spit()
func _steer(goal: Vector2) -> void:
	_hd._steer(goal)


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

var _dth := DullahanDeath.new(self)   # M10 P4: dullahan_death.gd
func _death(dt: float) -> void:
	_dth._death(dt)
func _pieces_think(dt: float) -> bool:
	return _dth._pieces_think(dt)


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
	_init_state()

# EnemyAimPoint (AIM-2, aux 0x82301d60): the head point (+0xf45c / +0xf460) while the skeleton exists; before it is loaded the position.
func aim_point() -> Vector2:
	return head_pos if state != S_LOAD or head_pos != Vector2.ZERO else position
