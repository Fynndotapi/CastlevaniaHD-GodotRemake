# DLL_FCfranc (Extra Stage "Origins" Frankenstein boss), docs/enemies/DLL_FCfranc.md. DLL `Origins/dll/enemy/DLL_FCfranc.dll` (base 0x88a00000, vtable 0x88a01dc8, object
# 0x4554 bytes): Load 0x88a11700, Init 0x88a11800, pre-update 0x88a11ac8 (spawn drop), pre-think 0x88a11b20 (dead byte for DLL_FCnomi), Update 0x88a11b60, decide 0x88a12350,
# target pick 0x88a128c8, direction 0x88a12ac0, walk 0x88a11d10, lunge 0x88a11e88, pause 0x88a11fd0. A near copy of DLL_FCmummy: walker on EnemyDllBase, gravity OFF, the
# spawn drop is the only fall. No shots (rule 9: nothing to break). Not a host boss (normal stat floats); the ROOM LOCK (+0x44b9 = 1) drops a player's hit when the attacker
# stands in another room than the boss (`hittable_by`, read by CharacterAttack.hit_targets).
# States (+0x44c0): 0 start, 1 wait for the target's room (first sight), 2 decide again after an action, 3 walk, 4 lunge, 5 death, 6 pause (1.5 s, Hard 1.0) then the action.
# Anims (p_FCfranc.opd): 0 `wait`, 1 `walk`, 2 `fire ball` (never set by this DLL). The art faces LEFT: mirrored when facing right.
class_name EnemyDllFcFranc extends EnemyDllBase
const S_START := 0
const S_WAIT := 1
const S_DECIDE := 2
const S_WALK := 3
const S_LUNGE := 4
const S_DEATH := 5
const S_PAUSE := 6
const WALK_SPEED := 50.0
const WALK_SPEED_HARD := 80.0
const LUNGE_SPEED := 160.0
const LUNGE_ANIM := 4.0          # anim speed of the lunge wind-up / run
const LUNGE_T := 1.0             # wind-up 1.0 s, run 1.0 s
const NEAR := 64.0               # |dx| < 64: walk away
const PAUSE_T := 1.5
const PAUSE_T_HARD := 1.0
const DUR_MIN := 1.0             # frand(1.0, 2.0), Hard frand(0.7, 1.5), truncated to 0.01
const DUR_MAX := 2.0
const DUR_MIN_HARD := 0.7
const DUR_MAX_HARD := 1.5
const LUNGE_CHANCE := 3000       # r < 3000 of 10000, or after 7 walks in a row
const WALKS_MAX := 7
const AWAY_MAX := 3
const FLAGS_BODY := 0x40000009   # the wrapper default (the DLL never calls vt+0x220)
const FLAME_OFF := Vector2(0.0, -24.0)

var prev := 0                    # +0x44c4
var phase := 0                   # +0x44c8 lunge phase
var timer := 0.0                 # +0x44cc
var action := S_WALK             # +0x44dc next state after the pause
var walk_t := 0.0                # +0x44e0
var move_dir := 1.0              # +0x44e4
var away_count := 0              # +0x44e8
var walks := 0                   # +0x44ec
var tid := -1                    # +0x44f0
var face_next := 1.0             # +0x4530
var pause_t := PAUSE_T           # +0x451c
var room_lock := true            # +0x44b9
var anim_speed := 1.0            # part 0 record +0x10: Init 2.0 in Hard; only the lunge writes it again (entry 4.0, exit 1.0), so Hard runs at 1.0 after its first lunge

func _init() -> void:
	part_layer = 3; part_depth = 10327.68   # Init: layer 3, depth [0x88a31408] (10000) + 5 x 65.536 = 10327.68 (statics resolved, RE pass 2 2026-11-13); part 1 (death flame) layer 5 depth 25000
	min_rehit = 0.33   # Load: vt+0x2a4(0.33, 1): the player's attacks re-hit no faster than 0.33 s (host 0x82254240; CharacterAttack._rehit_for), CONFIRMED in the four DLC bosses 2026-11-10
	walker = true
	dying_state = S_DEATH
	wake_from = -1
	fx_anim = "a004"
	art_dir = -1                         # the art faces left

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	# gravity: the DLL calls vt+0x28c only with 0 in the death state, so the host default (+0x11d = 1, copied in by the Init sync-in) stays: gravity ON
	# under the base resolve (CORRECTED 2026-11-14, as FCmummy 2026-11-09; DLC_ENEMIES.md "Gravity default and the snap list")
	want_players = true
	pause_t = PAUSE_T_HARD if hard else PAUSE_T
	anim_speed = 2.0 if hard else 1.0

func _init_state() -> void:             # Init 0x88a11800
	fx_mirror = false
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -10.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -10.0)
	_face(1.0 if facing >= 0 else -1.0)
	move_dir = dir
	face_next = dir
	anim_speed = 2.0 if hard else 1.0    # Init: record +0x10 = [0x88a01cd0] 2.0 in Hard (else the ctor default 1.0)
	_play(0)
	terrain.register_rect(-6, -8, 7, 1)  # body rect (x0, y1 - 8, x1, y1 + 1) of the frame box (-6, -45, 13 x 45)

func _speed() -> float:
	return WALK_SPEED_HARD if hard else WALK_SPEED

func _face(d: float) -> void:            # facing + floor probe (facing x 4, 15)
	dir = d
	facing = int(d)
	p_floor = true
	p_floor_ofs = Vector2(dir * 4.0, 15.0)

func _play(a: int) -> void:              # state entries write anim / time 0 / loop / restart; the speed field +0x10 is left as it is
	var n := "a%03d" % a
	sf.set_animation_loop(n, true)
	spr.play(n)
	spr.set_frame_and_progress(0, 0.0)
	spr.speed_scale = anim_speed
	_place_sprite()

func _set_speed(s: float) -> void:
	anim_speed = s
	spr.speed_scale = s

func _go(s: int) -> void:
	prev = state
	_enter(s)

func _think(dt: float) -> void:
	if not done and not death_flag and tid != -1 and _rec(tid).is_empty():   # Update: a vanished handle -> the host target
		tid = _target_id()
	super(dt)

func _run(dt: float) -> void:
	match state:
		S_START:
			_go(S_WAIT)
		S_WAIT, S_DECIDE:
			if not entered:
				timer = 0.0
				vel.x = 0.0
				_play(0)
				entered = true
			_decide()
		S_WALK: _walk(dt)
		S_LUNGE: _lunge(dt)
		S_PAUSE: _pause(dt)

func _dying() -> void:
	if not entered:
		want_players = false
		set_gravity(false)
	var first := not entered
	super._dying()
	if first and fx != null:
		fx.z_as_relative = false
		fx.z_index = DrawOrder.layer_depth(5, 25000.0)   # part 1: layer 5, depth 25000 (in front of the players)

# ---- targets ----
func _same_room() -> bool:               # +0x220 == +0x221: the host target's room vs the boss's
	return _room(_tp()) == _room(position)

func _pick_target() -> int:              # 0x88a128c8
	if player_recs.size() < 2:
		return _target_id() if _same_room() else -1
	var best := -1
	var bd := 999999.0
	for r in player_recs:
		if r.room != _room(position):
			continue
		var d2: float = (r.pos - position).length_squared()
		if d2 < bd:
			bd = d2
			best = r.id
	return best

func _dx() -> float:                      # 0x88a12ac0: the target record point (not in the list: the host target x; in the list but not found: 0)
	var r := _rec(tid)
	if not r.is_empty():
		return r.pos.x - position.x
	if tid == _target_id():
		return _tp().x - position.x
	return 0.0 - position.x

func _toward() -> float:
	return 1.0 if _dx() > 0.0 else -1.0

func _duration() -> float:
	var lo := DUR_MIN_HARD if hard else DUR_MIN
	var hi := DUR_MAX_HARD if hard else DUR_MAX
	return floorf(rng.randf_range(lo, hi) * 100.0) / 100.0

# ---- decide 0x88a12350 ----
func _decide() -> void:
	if state == S_WAIT:
		if not _same_room():
			return
		tid = _pick_target()
		action = S_WALK
		walk_t = _duration()
		face_next = _toward()
		move_dir = face_next if absf(_dx()) >= NEAR else -face_next
		_go(S_PAUSE)
		return
	tid = _pick_target()
	if tid == -1:
		action = S_WAIT
		_go(S_PAUSE)
		return
	var r := rng.randi_range(0, 9999)
	if r < LUNGE_CHANCE or walks >= WALKS_MAX:
		walks = 0
		action = S_LUNGE
		face_next = _toward()
		move_dir = face_next
	else:
		walks += 1
		action = S_WALK
		walk_t = _duration()
		face_next = _toward()
		if away_count < AWAY_MAX and absf(_dx()) < NEAR:
			away_count += 1
			move_dir = -face_next
		else:
			away_count = 0
			move_dir = face_next
	_go(S_PAUSE)

func _pause(dt: float) -> void:          # 0x88a11fd0 (offline: the position is unchanged)
	if not entered:
		timer = 0.0
		vel.x = 0.0
		_face(face_next)
		_play(0)
		entered = true
	timer += dt
	if timer >= pause_t:
		_go(action)

func _blocked() -> bool:                 # a wall on the move side or no floor ahead
	var wall := (r_wall_r != 0) if move_dir >= 0.0 else (r_wall_l != 0)
	return wall or r_floor == 0

func _walk(dt: float) -> void:           # 0x88a11d10
	if not entered:
		timer = 0.0
		vel.x = move_dir * _speed()
		_play(1)
		entered = true
	timer += dt
	if _blocked():
		move_dir = -move_dir
		vel.x = move_dir * _speed()
		p_floor_ofs = Vector2(dir * 4.0, 15.0)   # re-set to the FACING side: the facing never changes (walks backwards away from the target)
	if timer >= walk_t:
		_go(S_DECIDE)

func _lunge(dt: float) -> void:          # 0x88a11e88
	if not entered:
		timer = 0.0
		vel.x = 0.0
		phase = 0
		anim_speed = LUNGE_ANIM          # record +0x10 = [0x88a01d04] 4.0 (Normal and Hard)
		_play(1)
		entered = true
	timer += dt
	if phase == 0:
		if timer >= LUNGE_T:
			phase = 1
			vel.x = move_dir * LUNGE_SPEED
			timer = 0.0
		return
	if _blocked():
		vel.x = 0.0
		_set_speed(1.0)                  # both exits write [0x88a01ce4] = 1.0, also in Hard (the Init 2.0 is not restored)
		_go(S_DECIDE)
	elif timer >= LUNGE_T:
		_set_speed(1.0)
		_go(S_DECIDE)   # vx stays 160 until the pause entry zeroes it (state 2 -> 6 in the same update)

# ---- room lock +0x44b9: the host hit handler 0x82254240 drops a player's hit from another room (0x8225afa0) ----
func hittable_by(attacker: Node2D) -> bool:
	if not room_lock or attacker == null:
		return true
	var pt: Vector2 = attacker.target_point() if attacker.has_method("target_point") else attacker.position
	return _room(pt) == _room(position)

# vt+0x98: the block DLL_FCnomi reads in franc mode: {+0x0 dead byte (vt+0x84), +0x4 power (host ATK)}
func link_object() -> Dictionary:
	return {"dead": hp <= 0.0 or removed, "power": atk}

func _reset() -> void:
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_START
	tid = -1
	walks = 0
	away_count = 0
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
	want_players = true
