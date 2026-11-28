# DLL_FuSimon "Skeleton Simon" (Extra Stage "The Legend of Fuma" whip skeleton), docs/enemies/DLL_FuSimon.md. Class code = the DLC DLL (_scratch/dllpe2, tools/dll_params.mjs): base 0x88f00000,
# factory 0x88f113f0 (name "DLL_FuSimon", vtable 0x88f01d98), Load 0x88f11578 (vt+0x8), Init 0x88f11668 (vt+0xc), Think 0x88f11828 (vt+0x1c) with the state functions 0x88f118b0 (0 patrol) /
# 0x88f11a08 (1 approach) / 0x88f11cd8 (2 whip) / 0x88f11ed0 (3 death), direction setter 0x88f12040, player-in-range test 0x88f120a0, damaged-alive 0x88f12118 (+0x44cf), death flag 0x88f12128 (+0x44d0).
# Fields: +0x44c0 state, +0x44c4 clock, +0x44c8 dir (float +-1), +0x44cc entered, +0x44cd done, +0x44d4 lost timer, +0x44d8 whip cooldown. A ground walker on EnemyDllBase (walker = true, no spawn drop mask):
# patrols at 40 px/s (Hard 64) turning at walls and ledges, approaches a player in range, and cracks a whip (anim 1, frame 4 = a 40 x 6 attack region, flags 0x400000c1) when the player is within 80 px ahead.
class_name EnemyDllFuSimon extends EnemyDllBase
const S_PATROL := 0
const S_APPROACH := 1
const S_WHIP := 2
const S_DYING := 3
const SPEED := 40.0       # 0x88f01cc4 (Hard 64 = 0x88f01cc8)
const SPEED_HARD := 64.0
const TURN_T := 0.5       # 0x88f01ccc: the approach re-checks its facing every 0.5 s
const LOST := 5.0         # 0x88f01cd0: seconds out of range -> back to the patrol
const COOLDOWN := 0.8     # 0x88f01cd4
const RANGE_DX := 128.0   # 0x88f01ce8: in-range box |dx| < 128, -80 < dy < 80 (0x88f01cec / 0x88f01cf8)
const RANGE_DY := 80.0
const ATTACK_DX := 80.0   # 0x88f01cf4: whip when the player is ahead within 80 px and |dy| < 80
const WHIP_FRAME := 4     # OPD frame 4 of anim 1 (the extended whip): the part's current frame id
const WHIP_FLAGS := 0x400000c1
const BOOM_DIR := "res://assets/enemies_dlc/03/dll_fumacom/fumacom"
const BOOM_ANIM := "a005"

var lost := 0.0           # +0x44d4
var cooldown := 0.0       # +0x44d8
var whip_on := false      # the whip region pushed by the last update
var whip := Rect2()

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88f31428)
	walker = true
	dying_state = S_DYING
	wake_from = -1        # the damaged-alive flag has no effect (the DLL stores it, nothing reads it)

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88f11578: gravity on, walls (-+10, -14), floor (dir x 10, 4), no event mask (no DLL spawn drop)
	set_gravity(true)
	p_wall_l = true
	p_wall_l_ofs = Vector2(-10.0, -14.0)
	p_wall_r = true
	p_wall_r_ofs = Vector2(10.0, -14.0)
	p_floor = true
	p_floor_ofs = Vector2(0.0, 4.0)

func _set_dir(d: float) -> void:   # 0x88f12040: dir >= 0 -> +1, flip 2 (mirrored, art faces left); else -1, flip 0; floor probe (dir x 10, 4)
	dir = 1.0 if d >= 0.0 else -1.0
	facing = int(dir)
	p_floor = true
	p_floor_ofs = Vector2(dir * 10.0, 4.0)

func _init_state() -> void:   # Init 0x88f11668: dir from the facing vector, body rect from frame 0's first box
	_set_dir(1.0 if facing >= 0 else -1.0)
	flags = 0x40000009
	register_body_from_frame("a000", 0)

func contact_flags() -> int:
	return 0x40000009

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

func _in_range() -> bool:   # 0x88f120a0: same room, |dx| < 128, -80 < dy < 80
	if _room(position) != _room(_tp()):
		return false
	var tp := _tp()
	return absf(tp.x - position.x) < RANGE_DX and tp.y - position.y > -RANGE_DY and tp.y - position.y < RANGE_DY

func _blocked_or_ledge() -> bool:   # the wall probe on the motion side, or no ground at the floor probe (dir x 10, 4)
	var wall := (r_wall_r != 0) if dir >= 0.0 else (r_wall_l != 0)
	return wall or r_floor == 0

func _run(dt: float) -> void:
	match state:
		S_PATROL: _patrol()
		S_APPROACH: _approach(dt)
		S_WHIP: _whipping(dt)

func _patrol() -> void:   # 0x88f118b0
	var s := _speed()
	if not entered:
		_anim(0, 1.0)
		vel.x = dir * s
		clock = 0.0
		entered = true
	if _blocked_or_ledge():
		_set_dir(-1.0 if dir >= 0.0 else 1.0)
		vel.x = dir * s
	if _in_range():
		cooldown = COOLDOWN
		_enter(S_APPROACH)

func _approach(dt: float) -> void:   # 0x88f11a08
	var s := _speed()
	if not entered:
		_anim(0, 1.0)
		_set_dir(1.0 if _tp().x - position.x >= 0.0 else -1.0)
		vel.x = dir * s
		clock = 0.0
		entered = true
		lost = 0.0
	if _in_range():
		lost = 0.0
	else:
		lost += dt
		if lost > LOST:
			_enter(S_PATROL)
			return
	clock += dt
	vel.x = dir * s
	if clock > TURN_T:
		clock -= TURN_T
		if (_tp().x - position.x) * dir <= 0.0:   # the player is behind: turn toward it and stop
			_set_dir(1.0 if _tp().x - position.x >= 0.0 else -1.0)
			vel.x = 0.0
	if _blocked_or_ledge():
		vel.x = 0.0
	if cooldown < COOLDOWN:
		cooldown += dt
		return
	var d := _tp() - position
	if d.x * dir > 0.0 and absf(d.x) < ATTACK_DX and d.y > -RANGE_DY and d.y < RANGE_DY:
		cooldown = 0.0
		vel.x = 0.0
		_enter(S_WHIP)

func _whipping(dt: float) -> void:   # 0x88f11cd8
	whip_on = false
	if not entered:
		_anim_once(1)
		vel.x = 0.0
		clock = 0.0
		entered = true
		return
	if _in_range():
		lost = 0.0
	else:
		lost += dt
		if lost > LOST:
			_enter(S_PATROL)
			return
	if _frame_id() == WHIP_FRAME:   # the extended whip: an attack region 40 x 6 in front
		var c0 := Vector2(position.x + dir * 48.0, position.y - 22.0)
		var c1 := Vector2(position.x + dir * 8.0, position.y - 16.0)
		whip = Rect2(c0, Vector2.ZERO).expand(c1)
		whip_on = true
	if anim_done:
		_enter(S_APPROACH)

var anim_done := false
func _anim_once(a: int) -> void:   # part: anim a, time 0, loop 0, ended flag 0 (set again by the host when the anim has ended)
	var n := "a%03d" % a
	sf.set_animation_loop(n, false)
	anim_done = false
	if not spr.animation_finished.is_connected(_on_anim_end):
		spr.animation_finished.connect(_on_anim_end)
	spr.speed_scale = 1.0
	spr.play(n)
	spr.set_frame_and_progress(0, 0.0)
	_place_sprite()

func _on_anim_end() -> void:
	anim_done = true

func _frame_id() -> int:   # the OPD frame id of the part's current step
	var steps: Dictionary = sf.get_meta("steps") if sf.has_meta("steps") else {}
	if not steps.has(spr.animation) or spr.frame >= steps[spr.animation].size():
		return -1
	return int(steps[spr.animation][spr.frame])

# Touch damage: the host body box (ATK, flags 0x40000009) and the DLL's whip region (power = ATK, flags 0x400000c1).
func contact_damage(player_rect: Rect2, player_def: float, player_mnd: float, player_max_hp: float, p_resist: Array = [], cf := 0x40000009) -> float:
	var d := super.contact_damage(player_rect, player_def, player_mnd, player_max_hp, p_resist, cf)
	if d > 0.0:
		return d
	if whip_on and not removed and hp > 0.0 and HitCheck.overlap(whip, player_rect):
		return CvDamage.enemy_hits_player(atk, WHIP_FLAGS, player_def, player_mnd, player_max_hp, p_resist)
	return 0.0

func _dying() -> void:   # 0x88f11ed0: velocity 0, part hidden, gravity and probes off, effect record at (x, y - 8), done
	if entered:
		done = true
		return
	vel = Vector2.ZERO
	clock = 0.0
	spr.visible = false
	set_gravity(false)
	p_wall_l = false
	p_wall_r = false
	p_floor = false
	whip_on = false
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
	cooldown = 0.0
	whip_on = false
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	_prev_pos = Vector2.INF
