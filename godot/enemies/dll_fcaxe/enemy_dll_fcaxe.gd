# DLL_FCaxe (Extra Stage "Origins" axe armor), docs/enemies/DLL_FCaxe.md. Class code = the DLC DLL (re/dllFCaxe_decompiled.c): factory 0x880913e8, ctor 0x88092b00,
# Load 0x88091638 (vt+0x8), Init 0x88091758 (vt+0xc), preload hook 0x88091580 (vt+0x4: spec (0, 0x3d)), Update 0x88091a10 (vt+0x1c, state 0 inline), state 1 0x88091b80,
# death 0x88092018, spawn drop = the shared walker pre-update. Sprites = DLL_FCarmor (anim 1 "axe walk" looped all the time; anim 2 = the thrown axe, anim 3 = the lance).
# Walker on EnemyDllBase. States (+0x44c0): 0 wait, 1 patrol + throw, 2 death flame. Placed by 00_10 as enemies[] (9x).
class_name EnemyDllFcAxe extends EnemyDllBase
const S_WAIT := 0
const S_PATROL := 1
const S_DYING := 2
const NEAR := 256.0           # DAT 0x88081d00: wake and lost-timer radius (same room, |dx| < 256 and |dy| < 256)
const SPEED := 40.0           # DAT 0x88081cc8
const STEP_T := 0.2           # DAT 0x88081ccc: pause / walk length
const KEEP_AWAY := 96.0       # DAT 0x88081cd4: approach beyond 96 px, retreat within
const LOST_T := 5.0           # DAT 0x88081ce0: out of the zone for 5 s -> state 0
const THROW_T := 5.0          # DAT 0x88081ce0 (Hard 2.5 = DAT 0x88081ce4): throw period
const THROW_T_HARD := 2.5
const THROW_HIGH := 23.0      # UNK 0x88081d1c: axe height (50 %), else 5 (DAT 0x88081ce0)
const THROW_LOW := 5.0
const FLAGS_BODY := 0x40000009   # the wrapper default (Load never calls vt+0x220)
const FLAME_OFF := Vector2(0.0, -16.0)   # Init: part 1 offset (UNK 0x88081d2c)

var sub := 0                  # +0x44c4 in state 1: 0 pause, 1 walk right, 2 walk left
var timer := 0.0              # +0x44c8
var mv := 1.0                 # +0x44d0: walk direction (the facing dir +0x44cc turns to the player every update)
var pick := 0                 # +0x44dc: queued walk direction (1 right / 2 left, 0 none)
var throw_t := 0.0            # +0x44e0
var lost := 0.0               # +0x44e4
var owner_flag := false       # +0x44e8: set in the death state, read by the axe shot through the spec pointer
var spawn_shot: Callable = Callable()   # stage_objects: adds the shot to the stage and the damage list

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x880b1408), layer default 3
	walker = true
	dying_state = S_DYING

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88091638: part 0 anim 1 looped; gravity on; probes floor (mv x 4, 15), left wall (-8, -14), right wall (8, -14) (no ceiling); event 4 mask 0x24012
	set_gravity(true)
	p_floor = true
	p_floor_ofs = Vector2(0.0, 15.0)
	p_ceil = false
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -14.0)

func _init_state() -> void:   # Init 0x88091758
	fx_mirror = rng.randi_range(0, 999) < 500
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	dir = 1.0 if facing >= 0 else -1.0
	facing = int(dir)
	mv = dir
	_play(1, true)
	register_body_from_frame("a001", 0)

func _play(a: int, loop: bool) -> void:
	var n := "a%03d" % a
	sf.set_animation_loop(n, loop)
	spr.play(n)
	spr.set_frame_and_progress(0, 0.0)
	spr.speed_scale = 1.0
	_place_sprite()

func _face_target() -> void:   # 0x88091e20: dir = +1 when target.x - x >= 0 (flip 2), else -1
	dir = 1.0 if _tp().x - position.x >= 0.0 else -1.0
	facing = int(dir)

func _near() -> bool:
	if _room(position) != _room(_tp()):
		return false
	var tp := _tp()
	return absf(tp.x - position.x) < NEAR and absf(tp.y - position.y) < NEAR

func _on_hit_alive() -> void:   # 0x88091a10: damaged (not dying): any state but 1 -> state 1; the lost timer is cleared
	super()
	lost = 0.0

func _run(dt: float) -> void:
	match state:
		S_WAIT: _wait()
		S_PATROL: _patrol(dt)
	p_floor = true   # end of the Update: floor probe (mv x 4, 15)
	p_floor_ofs = Vector2(mv * 4.0, 15.0)

func _wait() -> void:
	if not entered:
		vel.x = 0.0
		entered = true
	if _near():
		_enter(S_PATROL)

func _blocked() -> bool:   # wall ahead in the walk direction, or no floor ahead
	var wall := (r_wall_r != 0) if mv >= 0.0 else (r_wall_l != 0)
	return wall or r_floor == 0

func _patrol(dt: float) -> void:
	var period := THROW_T_HARD if hard else THROW_T
	if not entered:
		vel.x = 0.0
		sub = 0
		timer = rng.randf_range(0.0, STEP_T)
		throw_t = rng.randf_range(0.0, period)
		lost = 0.0
		entered = true
	timer += dt
	var go_to_wait := false
	match sub:
		0:
			vel.x = 0.0
			if timer > STEP_T:
				if pick == 0:   # toward the player beyond 96 px (or within 96 behind it: away), else the other way
					var dx := _tp().x - position.x
					pick = 1 if (dx > KEEP_AWAY or (dx > -KEEP_AWAY and dx < 0.0)) else 2
				if pick == 1:
					mv = 1.0
					sub = 1
				elif pick == 2:
					mv = -1.0
					sub = 2
				else:
					sub = 0
				pick = 0
				timer = 0.0
		1, 2:
			vel.x = SPEED if sub == 1 else -SPEED
			if _blocked():
				pick = 2 if sub == 1 else 1
				vel.x = 0.0
			if timer > STEP_T:
				sub = 0
				timer = 0.0
	_face_target()
	if _near():
		lost = 0.0
	else:
		lost += dt
		if lost > LOST_T:
			vel.x = 0.0
			state = S_WAIT
			sub = 0
			entered = false
			go_to_wait = true
	throw_t += dt
	if throw_t > period:
		throw_t = 0.0
		_throw_axe()
	if go_to_wait:
		return

func _throw_axe() -> void:   # 0x88091b80 tail: spec at (x, y - 23 or y - 5), velocity 0, flags 0x4000002a, power = ATK, life 5
	var h := THROW_HIGH if rng.randi_range(0, 99) < 50 else THROW_LOW
	var shot := DllShotAxe.make(position + Vector2(0.0, -h), dir < 0.0, atk, self, func() -> bool: return owner_flag, rng)
	shot.hit = hit
	shot.is_solid = is_solid
	if spawn_shot.is_valid():
		spawn_shot.call(shot)
	else:
		get_parent().add_child(shot)

func _dying() -> void:   # state 2: velocity 0, part 0 hidden, part 1 (flame) shown, gravity and wall / floor probes off, owner flag +0x44e8 = 1
	if not entered:
		set_gravity(false)
		p_wall_l = false
		p_wall_r = false
		p_floor = false
		owner_flag = true
	super()

func _reset() -> void:   # Reset vt+0x144 = the base no-op: the host re-runs Load + Init
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_WAIT
	sub = 0
	pick = 0
	lost = 0.0
	owner_flag = false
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
