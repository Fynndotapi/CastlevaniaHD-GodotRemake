# DLL_FCfishman (Extra Stage "Origins" fish man), docs/enemies/DLL_FCfishman.md. DLL `Origins/dll/enemy/DLL_FCfishman.dll` (base 0x88900000): factory 0x889113f0,
# vtable 0x88901df8, Load 0x88911588 (vt+0x8), Init 0x889116d0 (vt+0xc), Update 0x88911828 (vt+0x1c), states 0x889119b0 / 0x88911b58 / 0x88911fe8 / 0x88912200 /
# 0x88912450 / 0x88912548 / 0x88912630, death inline in the Update (state 7), fireball specs 0x889128b8 / 0x889129f0, splash records 0x88912b08, Reset 0x88912c88
# (vt+0x144). Zone-spawned walker on EnemyDllBase (walker = true): gravity OFF in Load (the jump arc is the DLL's own vy += 500 dt), the exe base resolve takes over
# after the jump registers the body rect, gravity comes on at the landing.
# States (+0x44c0): 0 wait hidden, 1 jump out, 2 walk, 3 walk toward the player, 4 shoot, 5 fall, 6 hidden after the water (3 s), 7 death flame.
# Anims (p_FCfishman.opd): 0 walk, 1 jump, 2 attack, 3 fire (unused by the DLL), 4 shibuki (the splash drop, FishmanDrop).
class_name EnemyDllFcFishman extends EnemyDllBase
const S_WAIT := 0
const S_JUMP := 1
const S_WALK := 2
const S_CHASE := 3
const S_SHOOT := 4
const S_FALL := 5
const S_SPLASH := 6
const S_DEATH := 7
const RING_MIN := 128.0        # 0x88901d34 / 0x88901d30: wake when 128 < |dx| < 144 and |dy| < 160 (same room)
const RING_MAX := 144.0
const WAKE_DY := 160.0         # 0x88901d38
const JUMP_VY := -350.0        # 0x88901cc8
const JUMP_G := 500.0          # 0x88901ccc
const ANIM2_VY := -100.0       # 0x88901d54: Hard attack pose from vy > -100 ...
const ANIM1_VY := 100.0        # 0x88901d58: ... back to the jump pose from vy > 100
const SPEED := 60.0            # 0x88901cd0; Hard 120 (0x88901cd8)
const SPEED_HARD := 120.0
const NEAR := 128.0            # 0x88901d2c / 0x88901d28: state 2 -> 3 when the player is within 128 x 128 in the room
const CHASE_T := 1.0           # 0x88901cc4; Hard 0.5 (0x88901cdc): walk time before the shot
const AWAY_T := 5.0            # 0x88901d3c: out of the player's room this long -> state 2
const SHOOT_T := 0.3           # 0x88901ce0 (before and after the shot)
const SPLASH_T := 3.0          # 0x88901cf0
const MUZZLE := Vector2(6.0, -24.0)   # 0x88901ce8 x dir, 0x88901d4c: fireball start (x + 6 dir, y - 24)
const FLAGS_BODY := 0x40000009
const FLAGS_HIDDEN := 0x40000008
const SHOT_FLAGS := 0x4000010a   # spec word 10: bit 3 = breakable (rule 9)

var prev := 0                  # +0x44c4
var timer := 0.0               # +0x44cc
var sub := 0                   # +0x44c8 (state 4 phase)
var rect_reg := false          # +0x44d8: the body rect has been handed to the host
var fired := false             # +0x44e8: the Hard falling shot has been fired
var out_t := 0.0               # +0x44dc: time out of the player's room (state 3), zeroed by every damaged flag
var start := Vector2.ZERO      # +0x44e0 / +0x44e4: the spawn point
var p_tile := false            # tile probe slot (+0x275, offset +0x26c / +0x270, result byte +0x274)
var p_tile_ofs := Vector2.ZERO
var r_tile := 0
var shots: Array = []
var drops: Array = []
var spawn_shot: Callable = Callable()   # stage_objects: adds the shot to the stage and the damage list

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88931408)
	walker = true
	dying_state = S_DEATH
	wake_from = S_WALK
	wake_state = S_CHASE

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88911588: probes (floor (0, 0), ceiling (0, -32), walls (-8, -16) / (8, -16), tile (0, -18)), gravity off, flags 0x40000009
	set_gravity(false)
	_probes_home()
	flags = FLAGS_BODY

func _probes_home() -> void:
	p_floor = true
	p_floor_ofs = Vector2.ZERO
	p_ceil = true
	p_ceil_ofs = Vector2(0.0, -32.0)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -16.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -16.0)
	p_tile = true
	p_tile_ofs = Vector2(0.0, -18.0)

func _init_state() -> void:   # Init 0x889116d0: dir from the facing vector (x >= 0: +1, flip 2), part 1 at (0, -16) hidden with a random flip, host vt+0x12c(1)
	_init_common()
	fx_off = Vector2(0.0, -16.0)
	drop_done = true     # Load clears the event masks +0x44a0 / +0x44a4: no spawn drop (vt+0x14 never runs), and gravity is off: no first-frame drop
	terrain.clear()
	_set_dir(1.0 if facing >= 0 else -1.0)
	_restart(1)

func _set_dir(d: float) -> void:   # +0x44d0 and part 0 flip (2 = mirrored when facing right)
	dir = d
	facing = int(d)

func _face_target() -> void:   # 0 <= target x - x: right
	_set_dir(1.0 if _tp().x - position.x >= 0.0 else -1.0)

func _restart(a: int, speed := 1.0) -> void:   # part record: anim id, time 0, loop, anim-ended flag cleared
	var n := "a%03d" % a
	sf.set_animation_loop(n, true)
	spr.animation = n
	spr.frame = 0
	spr.frame_progress = 0.0
	spr.speed_scale = speed
	spr.play(n)
	_place_sprite()

func _anim_is(a: int) -> bool:
	return spr.animation == "a%03d" % a

func _sync_in() -> void:
	super()
	if hit != null and p_tile:
		r_tile = hit.tile_px(int(position.x + p_tile_ofs.x), int(position.y + p_tile_ofs.y))

func _enter(s: int) -> void:   # state change: previous state kept (+0x44c4), entry code runs on the next update
	prev = state
	super(s)

func _on_hit_alive() -> void:   # vt+0x7c: damaged flag; the Update zeroes +0x44dc on every one (state 2 -> 3 is the base wake)
	hit_flag = true
	out_t = 0.0

func _water() -> bool:   # tile bit 3 under the probe (INFERRED: water, see the doc)
	return (r_tile & 8) != 0

func _same_room() -> bool:   # +0x221 == +0x220
	return _room(position) == _room(_tp())

func _run(dt: float) -> void:
	match state:
		S_WAIT: _wait()
		S_JUMP: _jump(dt)
		S_WALK: _walk(dt)
		S_CHASE: _chase(dt)
		S_SHOOT: _shoot(dt)
		S_FALL: _fall()
		S_SPLASH: _splashed(dt)

func _hide_entry() -> void:   # shared by the entries of states 0 and 6: part hidden, gravity off, host lists cleared, probes home, flags 0x40000008
	spr.visible = false
	set_gravity(false)
	terrain.clear()
	_probes_home()
	flags = FLAGS_HIDDEN

func _wait() -> void:   # 0x889119b0
	if not entered:
		vel = Vector2.ZERO
		timer = 0.0
		_restart(1)
		_hide_entry()
		start = position
		entered = true
	if _same_room():
		var dx := absf(_tp().x - position.x)
		if dx < RING_MAX and RING_MIN < dx and absf(_tp().y - position.y) < WAKE_DY:
			_enter(S_JUMP)

func _jump(dt: float) -> void:   # 0x88911b58
	if not entered:
		_face_target()
		fired = false
		rect_reg = false
		vel = Vector2(0.0, JUMP_VY)
		timer = 0.0
		flags = FLAGS_BODY
		entered = true
	vel.y += JUMP_G * dt
	if vel.y < 0.0:   # rising: shown once, from the first update the tile under the probe is not water, with the splash
		if not spr.visible and not _water():
			spr.visible = true
			_splash()
		if hard and not _anim_is(2) and vel.y > ANIM2_VY:
			_restart(2)
		return
	if hard:   # falling
		if not fired:
			fired = true
			_fire(Vector2(dir, 1.0), dir < 0.0)   # 0x889129f0: one fireball down-forward at 45 degrees
		if not _anim_is(1) and vel.y > ANIM1_VY:
			_restart(1)
	if _water():
		_into_water()
		return
	if not rect_reg:   # wait until the body is clear of floor / ceiling / walls, then hand the first-frame box to the host and use the body wall probes
		if r_floor != 0 or r_ceil != 0 or r_wall_l != 0 or r_wall_r != 0:
			return
		register_body_from_frame(spr.animation, spr.frame)
		p_wall_l_ofs = Vector2(-8.0, -14.0)
		p_wall_r_ofs = Vector2(8.0, -14.0)
		p_ceil = false
		p_floor = false
		p_wall_l = true
		p_wall_r = true
		rect_reg = true
		return
	if airborne:
		return
	vel.y = 0.0     # landed
	set_gravity(true)
	_face_target()
	_enter(S_CHASE if rng.randi_range(0, 9999) < 5000 else S_SHOOT)

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

func _blocked() -> bool:   # wall probe ahead (right when dir >= 0)
	return (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)

func _turn_at_wall() -> void:
	if _blocked():
		_set_dir(-1.0 if dir >= 0.0 else 1.0)
		vel.x = _speed() * dir

func _walk(_dt: float) -> void:   # 0x88911fe8 (state 2)
	if not entered:
		_set_dir(-1.0 if dir >= 0.0 else 1.0)   # entry turns round
		vel.x = _speed() * dir
		_restart(0)
		entered = true
	_turn_at_wall()
	if _water():
		_into_water()
		return
	if airborne:
		_enter(S_FALL)
		return
	if _same_room() and absf(_tp().x - position.x) < NEAR and absf(_tp().y - position.y) < NEAR:
		_enter(S_CHASE)

func _chase(dt: float) -> void:   # 0x88912200 (state 3)
	if not entered:
		_face_target()
		vel.x = _speed() * dir
		timer = 0.0
		_restart(0)
		entered = true
	timer += dt
	_turn_at_wall()
	if _water():
		_into_water()
		return
	if airborne:
		_enter(S_FALL)
		return
	var near := true
	if _same_room():
		out_t = 0.0
	else:
		var t := out_t
		out_t += dt
		near = t + dt <= AWAY_T
	if not near:
		_enter(S_WALK)
	elif timer > (CHASE_T * 0.5 if hard else CHASE_T):
		_enter(S_SHOOT)

func _shoot(dt: float) -> void:   # 0x88912450 (state 4): attack pose 0.3 s, fireball, 0.3 s, back to state 3
	if not entered:
		vel.x = 0.0
		timer = 0.0
		sub = 0
		_restart(2)
		entered = true
	if sub == 0:
		timer += dt
		if timer > SHOOT_T:
			sub = 1
			timer = 0.0
		return
	if sub == 1:
		timer = 0.0
		_shoot_fire()
		sub = 2
		return
	timer += dt
	if timer <= SHOOT_T:
		return
	_enter(S_CHASE)
	timer = 0.0

func _shoot_fire() -> void:   # 0x889128b8: velocity 0 (the facing flag decides, 150 px/s level); Hard adds a second one toward (dir, -0.5)
	_fire(Vector2.ZERO, dir < 0.0)
	if hard:
		_fire(Vector2(dir, -0.5), dir < 0.0)

func _fire(v: Vector2, left: bool) -> void:   # spec {pos (x + 6 dir, y - 24), v, type 8, id 0x17, facing flag, flags 0x4000010a, power vt+0x260 = ATK, life word 5}
	var shot := DllShotFireball.make(position + Vector2(MUZZLE.x * dir, MUZZLE.y), v, left, atk, rng, SHOT_FLAGS)
	shot.is_solid = is_solid
	shots.append(shot)
	if spawn_shot.is_valid():
		spawn_shot.call(shot)
	elif get_parent() != null:
		get_parent().add_child(shot)

func _fall() -> void:   # 0x88912548 (state 5)
	if not entered:
		vel.x = 0.0
		_restart(1)
		entered = true
	if _water():
		_into_water()
	elif not airborne:
		_enter(S_CHASE)

func _into_water() -> void:   # vt+0x29c(1) (host state reset: sound handle and hit regions only), vt+0x228(+0x1ec): HP := max HP, splash records, state 6
	hp = max_hp
	_splash()
	_enter(S_SPLASH)

func _splash() -> void:   # 0x88912b08
	if get_parent() != null:
		drops.append_array(FishmanDrop.splash(get_parent(), position))

func _splashed(dt: float) -> void:   # 0x88912630 (state 6)
	if not entered:
		vel = Vector2.ZERO
		timer = 0.0
		_restart(1)
		_hide_entry()
		if (prev == S_JUMP or prev == S_FALL) and has_zone:   # came back through the air: a new random x in the zone, the start y
			position = Vector2(rng.randf_range(zone_rect.position.x, zone_rect.end.x), start.y)
		else:
			position = start
		_prev_pos = Vector2.INF
		entered = true
	timer += dt
	if timer > SPLASH_T:
		_enter(S_WAIT)

func _dying() -> void:   # state 7: v = 0, part 0 hidden, flame shown, gravity and the wall probes off, done at the flame's end
	if not entered:
		set_gravity(false)
		p_wall_l = false
		p_wall_r = false
		timer = 0.0
	super()

func _reset() -> void:   # Reset 0x88912c88 (vt+0x144): fired flag and done off, start = the new spot, direction from the facing, state 6 (hidden 3 s, then 0)
	done = false
	drop_done = true
	death_flag = false
	hit_flag = false
	fired = false
	timer = 0.0
	out_t = 0.0
	if fx != null:
		fx.queue_free()
		fx = null
	fx_done = false
	start = position
	spawn_pos = position
	terrain.in_air = false
	terrain.air_t = 0.0
	_prev_pos = Vector2.INF
	vel = Vector2.ZERO
	_set_dir(1.0 if facing >= 0 else -1.0)
	prev = state
	state = S_SPLASH
	entered = false
	spr.visible = false
