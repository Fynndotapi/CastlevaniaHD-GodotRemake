# DLL_FuFugubara (Extra Stage "The Legend of Fuma" walker that stops to fire a shot), docs/enemies/DLL_FuFugubara.md. DLL `The_Legend_of_Fuma/dll/enemy/DLL_FuFugubara.dll` (base 0x88e80000,
# decompile `_scratch/dllpe2/FuFugubara.c`): factory 0x88e913f0 (name "DLL_FuFugubara", vtable 0x88e81d88), Load 0x88e91578 (vt+0x8), Init 0x88e91668 (vt+0xc), spawn drop 0x88e91830 (vt+0x14),
# Think 0x88e91880 (vt+0x1c) with the state functions 0x88e91998 (0 walk) / inline (1 shoot) / 0x88e91b78 (2 death), direction setter 0x88e91ce8, shot record builder 0x88e91e20, damaged-alive 0x88e91d50
# (+0x44cf), death flag 0x88e91d60 (+0x44d0). Fields: +0x44c0 state, +0x44c4 timer, +0x44c8 dir (float +-1), +0x44cc entered, +0x44cd done. A ground walker on EnemyDllBase (walker = true, spawn drop
# mask 0x24012): walks at 40 px/s (Hard 64) turning at walls / ledges, and when the player is ahead within 128 px (dy -32..80) after 1 s of walking it stands still for 1 s and pushes a shot record
# (id 0x50, flags 0x40000042) = DllShotFumaFugubara (dll_common).
class_name EnemyDllFuFugubara extends EnemyDllBase
const S_WALK := 0
const S_SHOOT := 1
const S_DYING := 2
const SPEED := 40.0       # 0x88e81cc4 (Hard 64 = 0x88e81cc8)
const SPEED_HARD := 64.0
const SHOOT_WAIT := 1.0   # 0x88e81ccc: walk time before a shot is allowed, and the standing time of the shot state
const RANGE_DX := 128.0   # 0x88e81cec: the player is ahead within 128 px ...
const RANGE_DY_LO := -32.0  # 0x88e81cf0: ... and -32 < dy < 80 (0x88e81cf4)
const RANGE_DY_HI := 80.0
const SHOT_ID := 0x50     # spec word 5 of the pushed record (type 0, flags 0x40000042, life 5 s, power vt+0x260)
const BOOM_DIR := "res://assets/enemies_dlc/03/dll_fumacom/fumacom"
const BOOM_ANIM := "a005"

var timer := 0.0          # +0x44c4
var shots_requested := 0  # shot records the DLL pushed
var shot_log: Array = []
var shots: Array = []     # DllShotFumaFugubara nodes spawned
var spawn_shot: Callable = Callable()   # stage: adds the shot node to the stage and the damage list (StageObjects wires it)

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88eb1408)
	walker = true
	dying_state = S_DYING
	wake_from = -1        # the damaged-alive flag is cleared and never read

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88e91578: gravity on, walls (-8, -14) / (8, -14), floor (dir x 4, 6); event 4 mask 0x24012 (the spawn drop of the base)
	set_gravity(true)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-8.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(8.0, -14.0)
	p_floor = true
	p_floor_ofs = Vector2(0.0, 6.0)

func _set_dir(d: float) -> void:   # 0x88e91ce8: d >= 0 -> dir +1, part flip 2 (mirrored, art faces left); else -1, flip 0; floor probe (dir x 4, 6)
	dir = 1.0 if d >= 0.0 else -1.0
	facing = int(dir)
	p_floor = true
	p_floor_ofs = Vector2(dir * 4.0, 6.0)

func _init_state() -> void:   # Init 0x88e91668: dir from the facing vector, body rect from frame 0's first box
	_set_dir(1.0 if facing >= 0 else -1.0)
	flags = 0x40000009
	register_body_from_frame("a000", 0)

func contact_flags() -> int:
	return 0x40000009

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

func _blocked_or_ledge() -> bool:   # the wall probe on the motion side, or no ground at the floor probe
	var wall := (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)
	return wall or r_floor == 0

func _run(dt: float) -> void:
	match state:
		S_WALK: _walk(dt)
		S_SHOOT: _shoot(dt)

func _walk(dt: float) -> void:   # 0x88e91998
	var s := _speed()
	if not entered:
		_anim(0, 1.0)
		vel.x = dir * s
		timer = 0.0
		entered = true
	if _blocked_or_ledge():
		_set_dir(-1.0 if dir >= 0.0 else 1.0)
		vel.x = dir * s
	if timer < SHOOT_WAIT:
		timer += dt
		return
	if _room(position) == _room(_tp()):
		var d := _tp() - position
		if dir * d.x > 0.0 and absf(d.x) < RANGE_DX and d.y > RANGE_DY_LO and d.y < RANGE_DY_HI:
			_enter(S_SHOOT)

func _shoot(dt: float) -> void:   # inline in 0x88e91880: stands still 1 s with anim 1 looping, pushes the shot record once at the entry
	if not entered:
		_anim(1, 1.0)
		vel.x = 0.0
		timer = 0.0
		_push_shot()
		entered = true
	timer += dt
	if timer > SHOOT_WAIT:
		_enter(S_WALK)

func _push_shot() -> void:   # 0x88e91e20: spec {pos (x, y - 8), velocity 0, id 0x50, facing flag dir < 0, power vt+0x260, flags 0x40000042, life 5 s} -> DllShotFumaFugubara
	shots_requested += 1
	var rec := {"id": SHOT_ID, "pos": position + Vector2(0.0, -8.0), "vel": Vector2.ZERO, "flags": 0x40000042, "power": float(atk), "life": 5.0, "face_left": dir < 0.0}
	shot_log.append(rec)
	shots.append(DllShotFumaFugubara.emit(self, rec))

func _dying() -> void:   # 0x88e91b78: v 0, part hidden, gravity and the three probes off, effect record at (x, y - 8), done
	if entered:
		done = true
		return
	vel = Vector2.ZERO
	timer = 0.0
	spr.visible = false
	set_gravity(false)
	p_wall_l = false
	p_wall_r = false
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
	timer = 0.0
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	_prev_pos = Vector2.INF
