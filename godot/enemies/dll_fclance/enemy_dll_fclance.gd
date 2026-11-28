# DLL_FClance (Extra Stage "Origins" lance armor), docs/enemies/DLL_FClance.md. Class code = the DLC DLL (re/dllFClance_decompiled.c): factory 0x882113f8, ctor 0x88212aa8,
# vtable 0x88201d90: Load 0x88211580 (vt+0x8), Init 0x882116a0 (vt+0xc), Update 0x88211930 (vt+0x1c), state 0 0x88211a58, state 1 0x88211c70, turn helper 0x88211e78.
# Sprites = DLL_FCarmor (anim 0 "walk" looped all the time). Walker on EnemyDllBase. States (+0x44c0): 0 patrol, 1 chase, 2 death flame. Placed by 00_10 as enemies[] (6x).
class_name EnemyDllFcLance extends EnemyDllBase
const S_PATROL := 0
const S_CHASE := 1
const S_DYING := 2
const SPEED := 30.0           # DAT 0x88201cc8 (Hard 60 = 0x88201ccc)
const SPEED_HARD := 60.0
const TURN_MIN := 3.0         # DAT 0x88201cd0 / cdc: patrol turns every rand(3, 5) s
const TURN_MAX := 5.0
const AIM_T := 1.0            # DAT 0x88201cc4: the chase re-aims every 1 s
const LOST_T := 5.0           # DAT 0x88201cdc: out of the alert box for 5 s -> patrol
const ALERT_DX := 128.0       # DAT 0x88201cf0: same room, |dx| < 128 and -48 < (target.y - y) < 0 (DAT 0x88201cf4)
const ALERT_DY := 48.0
const FLAGS_BODY := 0x40000009   # the wrapper default (Load never calls vt+0x220)
const FLAME_OFF := Vector2(0.0, -16.0)   # Init: part 1 offset (UNK 0x88201d0c)

var timer := 0.0              # +0x44c4
var turn_t := 0.0             # +0x44d4: the patrol's next turn time
var lost := 0.0               # +0x44d8

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88231408)
	walker = true
	dying_state = S_DYING

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88211580: part 0 anim 0 looped; gravity on; probes floor (dir x 4, 12), left wall (-8, -14), right wall (8, -14) (no ceiling); event 4 mask 0x24012
	set_gravity(true)
	p_floor = true
	p_floor_ofs = Vector2(0.0, 12.0)
	p_ceil = false
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -14.0)

func _init_state() -> void:   # Init 0x882116a0
	fx_mirror = rng.randi_range(0, 999) < 500
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	_turn(1.0 if facing >= 0 else -1.0)   # dir from the facing vector (x >= 0 -> +1, flip 2)
	_play(0, true)
	register_body_from_frame("a000", 0)

func _play(a: int, loop: bool) -> void:
	var n := "a%03d" % a
	sf.set_animation_loop(n, loop)
	spr.play(n)
	spr.set_frame_and_progress(0, 0.0)
	spr.speed_scale = 1.0
	_place_sprite()

func _turn(d: float) -> void:   # 0x88211e78: dir (walk and facing), part flip (2 when dir >= 0), floor probe (dir x 4, 12)
	dir = d
	facing = int(d)
	p_floor = true
	p_floor_ofs = Vector2(dir * 4.0, 12.0)

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

func _blocked() -> bool:   # wall probe ahead (right when dir >= 0), or no floor ahead
	var wall := (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)
	return wall or r_floor == 0

func _alert() -> bool:   # same room, |dx| < 128 and the target 0..48 px above (target point = body middle)
	var tp := _tp()
	return _room(position) == _room(tp) and absf(tp.x - position.x) < ALERT_DX and tp.y - position.y > -ALERT_DY and tp.y - position.y < 0.0

func _on_hit_alive() -> void:   # 0x88211930: damaged: any state but 1 -> state 1; the lost timer is cleared
	super()
	lost = 0.0

func _run(dt: float) -> void:
	match state:
		S_PATROL: _patrol(dt)
		S_CHASE: _chase(dt)

func _patrol(dt: float) -> void:   # 0x88211a58: walks, turns at walls / ledges and every 3..5 s; the player in the alert box -> chase
	if not entered:
		vel.x = dir * _speed()
		timer = 0.0
		turn_t = rng.randf_range(TURN_MIN, TURN_MAX)
		entered = true
	if _blocked():
		_turn(-dir)
		vel.x = dir * _speed()
	else:
		timer += dt
		if timer > turn_t:
			timer = 0.0
			turn_t = rng.randf_range(TURN_MIN, TURN_MAX)
			_turn(-dir)
			vel.x = dir * _speed()
	if _alert():
		_enter(S_CHASE)

func _chase(dt: float) -> void:   # 0x88211c70: walks toward the player (re-aimed every 1 s), turns at walls / ledges; 5 s out of the alert box -> patrol
	if not entered:
		vel.x = dir * _speed()
		timer = AIM_T
		entered = true
		lost = 0.0
	if _blocked():
		timer = 0.0
		_turn(-dir)
		vel.x = dir * _speed()
	else:
		timer += dt
		if timer > AIM_T:
			timer = 0.0
			_turn(1.0 if _tp().x - position.x >= 0.0 else -1.0)
			vel.x = dir * _speed()
	if _alert():
		lost = 0.0
	else:
		lost += dt
		if lost > LOST_T:
			_enter(S_PATROL)

func _dying() -> void:   # state 2: velocity 0, part 0 hidden, part 1 (flame) shown, gravity and wall / floor probes off
	if not entered:
		set_gravity(false)
		p_wall_l = false
		p_wall_r = false
		p_floor = false
	super()

func _reset() -> void:   # Reset vt+0x144 = the base no-op: the host re-runs Load + Init
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_PATROL
	lost = 0.0
	_load_state()
	if fx != null:
		fx.queue_free()
		fx = null
	fx_done = false
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	spr.visible = true
	_prev_pos = Vector2.INF
	position = spawn_pos
