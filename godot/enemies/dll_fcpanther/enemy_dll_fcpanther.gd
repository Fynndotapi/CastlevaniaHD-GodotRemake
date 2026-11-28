# DLL_FCpanther (Extra Stage "Origins" panther), docs/enemies/DLL_FCpanther.md. Class code = the DLC DLL (re/dllFCpanther_decompiled.c): factory 0x882913f0, ctor 0x88292ab8,
# vtable 0x88281da8: Load 0x88291580 (vt+0x8), Init 0x882916d0 (vt+0xc), spawn drop 0x88291910 (vt+0x14), Update 0x88291960 (vt+0x1c), damaged 0x88292000 (vt+0x7c),
# death 0x88292010 (vt+0x80), states 0x88291ab8 (wait) / 0x88291ba0 (run) / 0x88291dc0 (low leap) / 0x88291ea8 (high leap), turn helper 0x88291f90.
# Walker on EnemyDllBase. States (+0x44c0): 0 wait, 1 run, 2 low leap, 3 high leap, 4 death flame. Placed by 00_10 as enemies[] (3x).
class_name EnemyDllFcPanther extends EnemyDllBase
const S_WAIT := 0
const S_RUN := 1
const S_LEAP := 2
const S_HIGH := 3
const S_DYING := 4
const WAKE_DX := 80.0         # 0x88291ab8: same room, |dx| < 80 and |dy| < 128 (DAT 0x88281cf0 / cf4)
const WAKE_DY := 128.0
const SPEED := 150.0          # DAT 0x88281ccc: run speed
const LEAP_VY := -120.0       # DAT 0x88281cd0: low leap (ledge)
const HIGH_VY := -250.0       # DAT 0x88281cd4: high leap (Hard only)
const WALL_VX := 16.0         # DAT 0x88281cd8: leap vx when a wall is ahead
const FLOOR_AHEAD := 18.0     # DAT 0x88281ce8: floor probe offset (dir x 18, 6)
const FLOOR_DY := 6.0         # DAT 0x88281cec
const HIGH_DX := 60.0         # DAT 0x88281cf8: Hard leap trigger |dx| < 60 and -80 < dy < -40 (cfc / d00)
const HIGH_DY_NEAR := -40.0
const HIGH_DY_FAR := -80.0
const LOST_TURN := 1.0        # DAT 0x88281cc8: lost timer reload (1 s)
const FLAGS_BODY := 0x40000069
const FLAME_OFF := Vector2(0.0, -8.0)   # Init: part 1 offset (0, -8)

var home_room := 0            # +0x21f (vt+0xa4 at the state 0 entry)
var lost := 0.0               # +0x44d8
var turned_after_leap := false   # +0x44d5: the first run entry after a low leap reverses the direction

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x882b1408)
	walker = true
	dying_state = S_DYING

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88291580: gravity on; probes floor (dir x 18, 6), ceiling (0, -18), left wall (-8, -14), right wall (8, -14); event 4 mask 0x24012
	set_gravity(true)
	p_floor = true
	p_floor_ofs = Vector2(0.0, FLOOR_DY)   # dir is still 0 here: Init (turn helper) sets dir x 18
	p_ceil = true
	p_ceil_ofs = Vector2(0.0, -18.0)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -14.0)
	flags = FLAGS_BODY   # vt+0x220(0x40000069)

func _init_state() -> void:   # Init 0x882916d0
	fx_mirror = rng.randi_range(0, 999) < 500
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	_face(1.0 if facing >= 0 else -1.0)   # dir from the facing vector (x >= 0 = right)
	_play(0, true)
	register_body_from_frame("a000", 0)

func _face(d: float) -> void:   # 0x88291f90: dir, part 0 flip (2 = mirrored when facing right), floor probe (dir x 18, 6)
	dir = d
	facing = int(d)
	p_floor = true
	p_floor_ofs = Vector2(dir * FLOOR_AHEAD, FLOOR_DY)

func _play(a: int, loop: bool) -> void:   # part record +0x00 anim, +0x54 time 0, +0x2b loop, +0x28 ended 0
	var n := "a%03d" % a
	sf.set_animation_loop(n, loop)
	spr.play(n)
	spr.set_frame_and_progress(0, 0.0)
	spr.speed_scale = 1.0
	_place_sprite()

func _wall_ahead() -> bool:   # +0x264 (right) when dir >= 0, else +0x260 (left)
	return (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)

func _run(dt: float) -> void:   # Update 0x88291960 -> the state function
	match state:
		S_WAIT: _wait()
		S_RUN: _running(dt)
		S_LEAP: _leap(LEAP_VY)
		S_HIGH: _leap(HIGH_VY)

func _wait() -> void:   # 0x88291ab8: still, anim 0 looped; wakes in the same room within 80 x 128
	if not entered:
		vel.x = 0.0
		_play(0, true)
		home_room = _room(position)
		entered = true
	var tp := _tp()
	if _room(position) == _room(tp) and absf(tp.x - position.x) < WAKE_DX and absf(tp.y - position.y) < WAKE_DY:
		_enter(S_RUN)

func _running(dt: float) -> void:   # 0x88291ba0
	if not entered:
		if state_prev() == S_LEAP and not turned_after_leap:
			_face(1.0 if dir < 0.0 else -1.0)
			turned_after_leap = true
		vel.x = dir * SPEED
		_play(2, true)
		entered = true
	var turn := _wall_ahead()
	if not turn:   # lost timer: 1 s reload, only while away from the home room
		if lost <= 0.0:
			if home_room != _room(position):
				lost = LOST_TURN
				turn = true
		else:
			lost -= dt
	if turn:
		_face(-dir)
		vel.x = dir * SPEED
		return
	if r_floor == 0:   # no floor ahead: low leap
		_enter(S_LEAP)
		return
	if hard:   # vt+0x40 = Hard: the player 40..80 px above, |dx| < 60 in the same room: high leap
		var tp := _tp()
		if _room(position) == _room(tp):
			var dx := absf(tp.x - position.x)
			var dy := tp.y - position.y
			if dx < HIGH_DX and dy > HIGH_DY_FAR and dy < HIGH_DY_NEAR:
				_enter(S_HIGH)

var _prev_state := 0
func state_prev() -> int:
	return _prev_state

func _enter(s: int) -> void:   # +0x44c4 = the state left
	_prev_state = state
	super(s)

func _leap(vy: float) -> void:   # 0x88291dc0 / 0x88291ea8
	if not entered:
		vel.y = vy
		_play(1, false)
		entered = true
	if _wall_ahead():
		vel.x = dir * WALL_VX
	if vel.y < 0.0 and r_ceil != 0:
		vel.y = 0.0
	if vel.y <= -0.00001:
		return
	if airborne:
		return
	_enter(S_RUN)

func _dying() -> void:   # state 4: velocity 0, part 0 hidden, part 1 (the flame) shown, gravity and ceiling / wall / floor probes off
	if not entered:
		set_gravity(false)
		p_ceil = false
		p_wall_l = false
		p_wall_r = false
		p_floor = false
	super()

func _reset() -> void:   # Reset vt+0x144 = the base default (a plain return): the host re-runs Load + Init
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_WAIT
	_prev_state = 0
	_load_state()
	if fx != null:
		fx.queue_free()
		fx = null
	fx_done = false
	lost = 0.0
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	spr.visible = true
	_prev_pos = Vector2.INF
	position = spawn_pos
