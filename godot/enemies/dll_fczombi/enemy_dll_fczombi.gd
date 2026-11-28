# DLL_FCzombi (Extra Stage "Origins" zombie), docs/enemies/DLL_FCzombi.md. Class code = the DLC DLL (_scratch/dllpe, tools/dll_params.mjs): factory 0x88410000 /
# ctor 0x88412b28, Load 0x88411570 (vt+0x8), Init 0x88411678 (vt+0xc), spawn drop 0x884119b0 (vt+0x14), Update 0x88411a00 (vt+0x1c), state functions
# 0x88411b68 / 0x88411c80 / 0x88411db0, direction setter 0x88411f78, death request 0x88411fe8 (vt+0x80), Reset 0x88411ff8 (vt+0x144), zone rect 0x88410390 (vt+0x148).
# First walker built on EnemyDllBase (walker = true): gravity and tile push-out come from the exe base resolve through the body rect Init registers.
# States (+0x44c0): 0 wait hidden, 1 rise (1 s), 2 walk (60 px/s, Hard 90), 3 fall, 4 death flame. Zone-spawned (zones[] entry, generic zone class 0x821e15b0).
class_name EnemyDllFcZombi extends EnemyDllBase
const S_WAIT := 0
const S_RISE := 1
const S_WALK := 2
const S_FALL := 3
const S_DYING := 4
const WAKE_DX := 128.0       # 0x88401ce4: |target x - x| below this ...
const WAKE_DY := 64.0        # 0x88401ce8: ... and |target y - y| below this, same room
const SPEED := 60.0          # 0x88401cc8; Hard 90 (0x88401ccc)
const SPEED_HARD := 90.0
const RISE_TIME := 1.0       # 0x88401cf4
const TURN_WAIT := 1.0       # 0x88401cf4: cooldown of a room / zone-rect turn
const FLAGS_BODY := 0x40000009
const FLAGS_RISE := 0x40000008   # contact only, no hurt box
const FLAME_OFF := Vector2(0.0, -16.0)   # Init: part 1 offset (UNK 0x88401d14)

var turn_wait := 0.0         # +0x44d4 (no zone) / +0x44d8 (zone rect)
var blink := false           # +0x4450
var home_room := -1          # +0x21f (vt+0xa4)

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88431408)
	walker = true
	dying_state = S_DYING

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88411570: gravity on, wall probes (-8, -14) / (8, -14), event mask 0x24012
	set_gravity(true)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -14.0)

func _set_dir(d: float) -> void:   # 0x88411f78: dir, part 0 flip (2 = mirrored when facing right), floor probe (dir x 4, 6)
	dir = d
	facing = int(d)
	p_floor = true
	p_floor_ofs = Vector2(d * 4.0, 6.0)

func _init_state() -> void:   # Init 0x88411678
	fx_mirror = rng.randi_range(0, 999) < 500   # callback (0, 1000) < 500 -> part 1 flip
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	spr.visible = false   # part 0 hidden until the rise
	_anim(0, 1.0)
	_set_dir(1.0 if facing >= 0 else -1.0)
	register_body_from_frame("a000", 0)

func _run(dt: float) -> void:   # Update 0x88411a00 -> the state function
	match state:
		S_WAIT: _wait()
		S_RISE: _rise(dt)
		S_WALK: _walk(dt)
		S_FALL: _fall()

func _wait() -> void:   # 0x88411b68
	if not entered:
		home_room = _room(position)   # vt+0xa4(+0x221)
		entered = true
	var tp := _tp()
	if _room(position) == _room(tp) and absf(tp.x - position.x) < WAKE_DX and absf(tp.y - position.y) < WAKE_DY:
		_set_dir(1.0 if tp.x - position.x >= 0.0 else -1.0)
		_enter(S_RISE)

func _rise(dt: float) -> void:   # 0x88411c80: scale y 0..1 over 1 s, blinking, no hurt box
	if not entered:
		clock = 0.0
		spr.speed_scale = 0.0   # part record +0x10 = 0 (anim held)
		blink = false
		flags = FLAGS_RISE
		scale_y = 0.0
		entered = true
	clock += dt
	if clock >= RISE_TIME:
		scale_y = 1.0
		flags = FLAGS_BODY
		spr.speed_scale = 1.0
		spr.visible = true
		_place_sprite()
		_enter(S_WALK)
	else:
		blink = not blink
		spr.visible = blink
		scale_y = clampf(clock, 0.0, 1.0)
		_place_sprite()

func _walk(dt: float) -> void:   # 0x88411db0
	var speed := SPEED_HARD if hard else SPEED
	if not entered:
		vel.x = dir * speed
		clock = 0.0
		entered = true
	var blocked := (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)
	var turn := blocked
	if not blocked:
		if not has_zone:
			if turn_wait <= 0.0:
				if home_room != _room(position):   # out of its room: turn back
					turn_wait = TURN_WAIT
					turn = true
			else:
				turn_wait -= dt
		elif turn_wait > 0.0:
			turn_wait -= dt
		else:
			var out := (position.x > zone_rect.end.x) if dir >= 0.0 else (position.x < zone_rect.position.x)
			if out:
				turn_wait = TURN_WAIT
				turn = true
	if turn:
		_set_dir(-1.0 if dir >= 0.0 else 1.0)
		vel.x = speed * dir
	if airborne:
		_enter(S_FALL)

func _fall() -> void:   # state 3
	if not entered:
		vel.x = 0.0
		entered = true
	if not airborne:
		home_room = _room(position)   # vt+0xa4(+0x221)
		_enter(S_WALK)

func _dying() -> void:   # state 4: part 0 hidden, part 1 (the flame) shown, gravity and wall probes off, still
	if not entered:
		set_gravity(false)
		p_wall_l = false
		p_wall_r = false
	super()

# Host box registration (custom body region, Load sets +0x4418 = 1; DLC_ENEMIES.md "DLL part lists"): box 0 of the current frame through 0x823d3700, i.e. SCALED about the part point
# by the part scale (y: record +0x3c = scale_y, 0 -> 1 during the rise), none while the part is hidden (the rise blinks it).
func boxes() -> Array:
	var bs := super()
	var out := []
	for r in bs:
		var top: float = r.position.y - position.y
		out.append(Rect2(r.position.x, position.y + top * scale_y, r.size.x, r.size.y * scale_y))
	return out

func hurt_boxes() -> Array:   # the rise has no hurt box (flags 0x40000008)
	return super() if state != S_RISE else []

func _reset() -> void:   # Reset 0x88411ff8 (vt+0x144): done / drop flags off, gravity and wall probes on, direction from the facing, state 0 (part 0 stays hidden)
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_WAIT
	set_gravity(true)
	_load_state()
	_set_dir(1.0 if facing >= 0 else -1.0)
	if fx != null:
		fx.queue_free()
		fx = null
	fx_done = false
	flags = FLAGS_BODY
	scale_y = 1.0
	turn_wait = 0.0
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	spr.visible = false
	_prev_pos = Vector2.INF
	position = spawn_pos
