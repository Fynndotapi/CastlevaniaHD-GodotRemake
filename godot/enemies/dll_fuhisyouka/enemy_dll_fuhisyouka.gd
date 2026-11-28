# DLL_FuHisyouka (Extra Stage "The Legend of Fuma" jumping spirit), docs/enemies/DLL_FuHisyouka.md. Class code = the DLC DLL (_scratch/dllpe2, tools/dll_params.mjs): base 0x88f80000,
# factory 0x88f913f0 (name "DLL_FuHisyouka", vtable 0x88f81d88), Load 0x88f91588 (vt+0x8), Init 0x88f916b0 (vt+0xc), spawn drop 0x88f918c8 (vt+0x14), Think 0x88f91920 (vt+0x1c) with the state
# functions 0x88f919e8 (0 wait) / 0x88f91ad0 (1 crouch) / 0x88f91bd0 (2 jump; 3 runs the same code) / 0x88f91df8 (4 death), damaged-alive 0x88f91f70 (+0x44d3), death flag 0x88f91f80 (+0x44d4).
# Fields: +0x44c0 state, +0x44c4 previous state, +0x44c8 clock, +0x44cc dir (+-1), +0x44d0 entered, +0x44d1 done, +0x44d2 drop done, +0x44e4 time with the player in another room.
# A ground walker on EnemyDllBase (walker = true) whose jump does its own gravity: it waits until the player is within 128 px in its room, crouches 0.1 s, then jumps (vx 80 toward the player,
# vy -110, gravity 320) again and again; it loses interest after 5 s with the player in another room. OPD anims (p_hisyouka.opd): 0 "nobi" (stretched, jump), 1 "tijimi" (crouched). Art faces right.
class_name EnemyDllFuHisyouka extends EnemyDllBase
const S_WAIT := 0
const S_CROUCH := 1
const S_JUMP := 2
const S_JUMP_B := 3       # runs the jump code, never entered
const S_DYING := 4
const WAKE_D := 128.0     # 0x88f81ce4 / 0x88f81ce8: |dx| and |dy| to the target below this, same room
const CROUCH := 0.1       # 0x88f81cc4
const LOST := 5.0         # 0x88f81cec: seconds with the player in another room
const JUMP_VX := 80.0     # 0x88f81cc8
const JUMP_VY := -110.0   # 0x88f81ccc
const GRAVITY := 320.0    # 0x88f81cd0 (the DLL's own, host gravity is off in the jump)
const FACE_PLAYER := 6000   # callback (0, 10000) < 6000 (always in Hard)
const LAND_VY := 0.0
const BOOM_DIR := "res://assets/enemies_dlc/03/dll_fumacom/fumacom"
const BOOM_ANIM := "a005"

var lost := 0.0           # +0x44e4

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88fb1408)
	walker = true
	art_dir = 1           # the art faces right: part flip 2 (mirrored) when dir = -1
	dying_state = S_DYING
	wake_from = S_WAIT
	wake_state = S_CROUCH

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88f91588: gravity on, walls (-+10, -12), ceiling (0, -35), floor (0, 1), event masks 0x24012 / 0x4002
	set_gravity(true)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-10.0, -12.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(10.0, -12.0)
	p_ceil = true
	p_ceil_ofs = Vector2(0.0, -35.0)
	p_floor = true
	p_floor_ofs = Vector2(0.0, 1.0)

func _set_dir(d: float) -> void:   # part 0 flip: 0 facing right, 2 (mirrored) facing left
	dir = d
	facing = int(d)

func _init_state() -> void:   # Init 0x88f916b0: dir from the facing vector, body rect from the first frame's box (anim 0 = "nobi"), then anim 1 looped
	_set_dir(1.0 if facing >= 0 else -1.0)
	register_body_from_frame("a000", 0)
	_anim(1, 1.0)
	set_gravity(true)

func _enter_pose(anim: int, gravity: bool) -> void:   # the entry code of states 0 / 1 (anim 1) and of the jump (anim 0)
	_anim(anim, 1.0)
	set_gravity(gravity)

func _run(dt: float) -> void:
	match state:
		S_WAIT: _wait()
		S_CROUCH: _crouch(dt)
		S_JUMP, S_JUMP_B: _jump(dt)

func _same_room() -> bool:
	return _room(position) == _room(_tp())

func _wait() -> void:   # 0x88f919e8
	if not entered:
		clock = 0.0
		vel.x = 0.0
		_enter_pose(1, true)
		entered = true
	var tp := _tp()
	if _same_room() and absf(tp.x - position.x) < WAKE_D and absf(tp.y - position.y) < WAKE_D:
		_enter(S_CROUCH)

func _crouch(dt: float) -> void:   # 0x88f91ad0
	if not entered:
		clock = 0.0
		vel.x = 0.0
		_enter_pose(1, true)
		entered = true
	clock += dt
	var gone := false
	if _same_room():
		lost = 0.0
	else:
		lost += dt
		gone = lost > LOST
	if gone:
		_enter(S_WAIT)
	elif clock > CROUCH:
		_enter(S_JUMP)

func _jump(dt: float) -> void:   # 0x88f91bd0
	if not entered:
		if hard or rng.randi_range(0, 9999) < FACE_PLAYER:
			_set_dir(1.0 if _tp().x - position.x >= 0.0 else -1.0)
		vel = Vector2(dir * JUMP_VX, JUMP_VY)
		_enter_pose(0, false)   # anim 0, not looped, host gravity off
		entered = true
	vel.y += GRAVITY * dt
	var blocked := (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)
	if blocked:
		_set_dir(-1.0 if dir >= 0.0 else 1.0)
		vel.x = dir * JUMP_VX
	if vel.y < 0.0 and r_ceil != 0:
		vel.y = 0.0
	if vel.y > LAND_VY and not airborne:
		_enter(S_CROUCH)
	if _same_room():
		lost = 0.0
	else:
		lost += dt

func _dying() -> void:   # 0x88f91df8: velocity 0, part hidden, gravity and probes off, effect record at (x, y - 8), done
	if entered:
		done = true
		return
	vel = Vector2.ZERO
	clock = 0.0
	spr.visible = false
	set_gravity(false)
	p_wall_l = false
	p_wall_r = false
	p_ceil = false
	p_floor = false
	spawn_effect(BOOM_DIR, BOOM_ANIM, position + Vector2(0.0, -8.0))
	entered = true
	done = true
	removed = true   # INFERRED: the DLL never requests removal (vt+0x29c); the dead, hidden object is dropped here

func _reset() -> void:
	super._reset()
	set_gravity(true)
	_load_state()
	_set_dir(1.0 if facing >= 0 else -1.0)
	drop_done = false
	lost = 0.0
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	_prev_pos = Vector2.INF
