# DLL_FCskl (Extra Stage "Origins" skeleton), docs/enemies/DLL_FCskl.md. Class code = the DLC DLL (re/dllFCskl_decompiled.c): factory 0x88510000 / ctor 0x88512ed8,
# Load 0x88511670 (vt+0x8), Init 0x885117a0 (vt+0xc), param 0x88511598 (vt+0x10), spawn drop 0x88511a20 (vt+0x14), Update 0x88511a70 (vt+0x1c), state functions
# 0x88511c30 / 0x88511e38 / 0x88512068 / 0x885121c0, awareness 0x88512430, bone throw 0x885122a0, preload hook 0x885115b0 (vt+0x4, shot (8, 0x18): never spawned).
# Walker on EnemyDllBase. States (+0x44c0): 0 wait, 1 idle, 2 walk, 3 throw, 4 jump, 5 death flame. Placed by 00_10 as enemies[] (15x).
class_name EnemyDllFcSkl extends EnemyDllBase
const S_WAIT := 0
const S_IDLE := 1
const S_WALK := 2
const S_THROW := 3
const S_JUMP := 4
const S_DYING := 5
const AWARE_DX := 176.0       # 0x88512430: same room, |dx| < 176 and |dy| < 96
const AWARE_DY := 96.0
const NEAR_DX := 96.0         # idle: throw only when |dx| < 96 and |dy| < 128 (same room)
const NEAR_DY := 128.0
const IDLE_MIN := 0.1         # DAT 0x88501cd4: idle ends after 0.1 s
const COOL := 0.2             # DAT 0x88501cd8: throw cooldown clamp / threshold, walk length, throw period
const WALK_P := 6000          # rand(0, 10000) < 6000 -> walk, else throw (when the throw conditions hold)
const SPEED := 100.0          # DAT 0x88501ccc
const WALK_VY := 64.0         # DAT 0x88501cd0
const KEEP_AWAY := 64.0       # DAT 0x88501cd0 / UNK 0x88501cf4: walks toward the player beyond 64 px, away within
const SLEEP := 5.0            # DAT 0x88501d08: unaware for 5 s -> wait
const JUMP_VX := 70.0         # DAT 0x88501cfc
const JUMP_VY := -220.0       # DAT 0x88501d00
const JUMP_WALL_VX := 16.0    # DAT 0x88501d04
const FLAGS_BODY := 0x40000009
const FLAME_OFF := Vector2(0.0, -16.0)   # Init: part 1 offset (UNK 0x88501ce4)

var walk_dir := 1.0           # +0x44d0
var first_dir := 1.0          # +0x44d4 (the heading chosen at the walk entry, never changed by a turn)
var cool := 0.0               # +0x44e0
var sleep_t := 0.0            # +0x44ec
var throws := 0               # +0x44e8
var turn_at_edge := false     # +0x44f0: set.dat param bit 0
var spawn_shot: Callable = Callable()   # stage_objects: adds the shot to the stage and the damage list

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88531408)
	walker = true
	dying_state = S_DYING

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	turn_at_edge = (param & 1) != 0   # vt+0x10 0x88511598
	_load_state()

func _load_state() -> void:   # Load 0x88511670: gravity on; probes: floor (dir x 4, 12), ceiling (0, -34), left wall (-8, -14), right wall (8, -14)
	set_gravity(true)
	p_floor = true
	p_floor_ofs = Vector2(walk_dir * 4.0, 12.0)
	p_ceil = true
	p_ceil_ofs = Vector2(0.0, -34.0)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -14.0)

func _init_state() -> void:   # Init 0x885117a0
	fx_mirror = rng.randi_range(0, 999) < 500
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	_anim(0, 1.0)
	_set_dir(1.0 if _tp().x - position.x >= 0.0 else -1.0)   # dir from the target side; part 0 flip 2 when dir > 0
	walk_dir = dir
	p_floor_ofs = Vector2(walk_dir * 4.0, 12.0)
	register_body_from_frame("a000", 0)

func _set_dir(d: float) -> void:
	dir = d
	facing = int(d)

func _aware() -> bool:   # 0x88512430
	if _room(position) != _room(_tp()):
		return false
	var tp := _tp()
	return absf(tp.x - position.x) < AWARE_DX and absf(tp.y - position.y) < AWARE_DY

func _next(s: int) -> void:
	_enter(s)

func _run(dt: float) -> void:   # Update 0x88511a70 -> the state function, then the floor probe offset
	match state:
		S_WAIT: _wait()
		S_IDLE: _idle(dt)
		S_WALK: _walk(dt)
		S_THROW: _throw(dt)
		S_JUMP: _jump()
	p_floor = true
	p_floor_ofs = Vector2(walk_dir * 4.0, 12.0)

func _wait() -> void:
	if not entered:
		vel.x = 0.0
		entered = true
		sleep_t = 0.0
	if _aware():
		_next(S_IDLE)

func _idle(dt: float) -> void:   # 0x88511c30
	if not entered:
		vel.x = 0.0
		clock = 0.0
		entered = true
	clock += dt
	var tp := _tp()
	_set_dir(1.0 if tp.x - position.x >= 0.0 else -1.0)
	if cool > COOL:
		cool = COOL
	cool += dt
	if clock > IDLE_MIN:
		var near := _room(position) == _room(tp) and absf(tp.x - position.x) < NEAR_DX and absf(tp.y - position.y) < NEAR_DY
		if cool >= COOL and near:
			if rng.randi_range(0, 9999) < WALK_P:
				_next(S_WALK)
			else:
				cool = 0.0
				_next(S_THROW)
		else:
			_next(S_WALK)
	if not _aware():
		sleep_t += dt
		if sleep_t > SLEEP:
			_next(S_WAIT)
	else:
		sleep_t = 0.0

func _wall_ahead(d: float) -> bool:
	return (r_wall_r != 0) if d >= 0.0 else (r_wall_l != 0)

func _walk(dt: float) -> void:   # 0x88511e38
	var left_state := false
	if not entered:
		clock = 0.0
		var dx := _tp().x - position.x
		_set_dir(1.0 if dx >= 0.0 else -1.0)
		var s := 1.0
		if dx <= KEEP_AWAY and (dx <= -KEEP_AWAY or dx >= 0.0):
			s = -1.0   # within 64 px: away from the player
		first_dir = s
		walk_dir = s
		p_floor_ofs = Vector2(s * 4.0, 12.0)
		p_floor = true
		entered = true
		vel = Vector2(s * SPEED, WALK_VY)
	clock += dt
	var turn := false
	if _wall_ahead(walk_dir):
		turn = true
	elif r_floor == 0:   # no floor ahead
		if not turn_at_edge:
			vel.x = 0.0
			if first_dir * walk_dir > 0.0:
				_next(S_JUMP)
				left_state = true
		else:
			turn = true
	if turn:
		walk_dir = -walk_dir
		p_floor_ofs = Vector2(walk_dir * 4.0, 12.0)
		p_floor = true
		vel.x = walk_dir * SPEED
	if clock > COOL and not left_state:
		_next(S_IDLE)
		left_state = true
	if not _aware():
		sleep_t += dt
		if sleep_t > SLEEP and not left_state:
			_next(S_WAIT)
	else:
		sleep_t = 0.0

func _throw(dt: float) -> void:   # 0x88512068
	if not entered:
		clock = COOL
		vel.x = 0.0
		throws = rng.randi_range(2, 4) if hard else rng.randi_range(1, 2)
		entered = true
	clock += dt
	_set_dir(1.0 if _tp().x - position.x >= 0.0 else -1.0)
	if clock > COOL:
		clock -= COOL
		throws -= 1
		_throw_bone()
	if throws < 1:
		_next(S_IDLE)

func _throw_bone() -> void:   # 0x885122a0: spec at (x, y - 16); lands rand(48, 80) px away at the same height, apex rand(64, 96) px (gravity 640)
	var a := rng.randf_range(48.0, 80.0)
	var b := rng.randf_range(-96.0, -64.0)
	var sq := sqrt(b * -1280.0)
	var v := Vector2(dir * a / (sq * 0.0015625 * 2.0), -sq)
	var shot := DllShotBone.make(position + Vector2(0.0, -16.0), v, dir < 0.0, atk, rng)
	shot.is_solid = is_solid
	shot.hit = hit
	if spawn_shot.is_valid():
		spawn_shot.call(shot)
	else:
		get_parent().add_child(shot)

func _jump() -> void:   # 0x885121c0
	if not entered:
		entered = true
		vel = Vector2(walk_dir * JUMP_VX, JUMP_VY)
	if _wall_ahead(walk_dir):
		vel.x = walk_dir * JUMP_WALL_VX
	if vel.y < 0.0 and r_ceil != 0:
		vel.y = 0.0
	if vel.y <= -0.00001:
		return
	if airborne:
		return
	_next(S_IDLE)

func _dying() -> void:   # state 5: velocity 0, part 0 hidden, part 1 (the flame) shown, gravity and ceiling / wall / floor probes off
	if not entered:
		set_gravity(false)
		p_ceil = false
		p_wall_l = false
		p_wall_r = false
		p_floor = false
	super()

func _reset() -> void:   # Reset vt+0x144 (the base ctor default 0x88510040: a plain return): the zone / room reset re-runs Load + Init
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_WAIT
	_load_state()
	if fx != null:
		fx.queue_free()
		fx = null
	fx_done = false
	flags = FLAGS_BODY
	cool = 0.0
	sleep_t = 0.0
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	spr.visible = true
	_prev_pos = Vector2.INF
	position = spawn_pos
