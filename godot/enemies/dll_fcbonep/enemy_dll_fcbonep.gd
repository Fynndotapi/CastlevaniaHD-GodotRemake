# DLL_FCbonep (Extra Stage "Origins" bone pillar), docs/enemies/DLL_FCbonep.md. DLL `Origins/dll/enemy/DLL_FCbonep.dll` (base 0x88100000, PE _scratch/dllpe/DLL_FCbonep.pe):
# factory 0x881113f0 (object 0x44e4 bytes, vtable 0x88101d98), preload spec 0x88111580 (vt+0x4, (8, 0x17): never spawned), Load 0x88111638 (vt+0x8), Init 0x88111710 (vt+0xc),
# spawn drop 0x88111970 (vt+0x14), Think 0x881119c8 (vt+0x1c), states 0x88111a78 / 0x88111b30 / 0x88111d28 / 0x88111e88, fire 0x88111f50, damaged 0x88111f30 (vt+0x7c),
# death 0x88111f40 (vt+0x80); set.dat param (vt+0x10) and Reset (vt+0x144) are the base no-op 0x881175e8.
# A standing walker on EnemyDllBase (gravity on, body rect, spawn drop; no probe slots, never moves). States (+0x44c0): 0 wait for the player, 1 face and count down,
# 2 flash then two fireballs (DllShotFireball, Hard 3 each), 3 death flame. Placed by 00_10 as enemies[] (11x, param 0).
class_name EnemyDllFcBonep extends EnemyDllBase
const S_WAIT := 0
const S_AIM := 1
const S_FIRE := 2
const S_DYING := 3
const NEAR_DX := 192.0       # DAT 0x88101cec: same room, |dx| < 192 ...
const NEAR_DY := 80.0        # DAT 0x88101cf0: ... and |dy| < 80
const AIM_T := 3.0           # UNK 0x88101cc8: state 1 length; Hard 1.5 (UNK 0x88101ccc); the first entry (from state 0) starts the timer at frand(0, length)
const AIM_T_HARD := 1.5
const LOST_T := 5.0          # UNK 0x88101cd4: player out of range this long -> state 0
const FLASH_T := 1.0         # DAT 0x88101ce8: anim 1 "flash" this long, then anim 0
const SHOT_T := 0.5          # UNK 0x88101cd8: the timer restarts at 0.5 (first fireball on the next update), then a fireball every 0.5 s
const SHOTS := 2             # UNK 0x88101cdc: two fireballs per state 2
const SHOT_DY := -20.0       # DAT 0x88101d08: spec position (x + dir x 0, y - 20)
const SHOT_SPREAD := 0.4     # DAT 0x88101d0c / 0x88101d10: Hard adds spec velocities (dir, 0.4) and (dir, -0.4)
const SHOT_FLAGS := 0x4000010a   # spec word 10: bit 3 = breakable
const FLAGS_BODY := 0x40000009   # +0x1dc stays 0 (never set by the DLL): the wrapper default 0x40000009
const FLAME_OFF := Vector2(0.0, -16.0)   # Init: part 1 offset (UNK 0x88101d14)

var prev := 0                # +0x44c4
var sub := 0                 # +0x44c8
var timer := 0.0             # +0x44cc
var lost := 0.0              # +0x44dc
var fired := 0               # +0x44e0
var shots: Array = []        # spawned fireballs (tests)
var spawn_shot: Callable = Callable()   # stage_objects: adds the shot to the stage and the damage list

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x88131408 = 5000 + 5000, static init 0x88121ea8)
	walker = true
	dying_state = S_DYING
	art_dir = 1   # Init / states: part 0 flip 2 (mirrored) when dir < 0: the art faces right

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_load_state()

func _load_state() -> void:   # Load 0x88111638: part 0 anim 0 (looped), part 1 FCcommon anim 3 (once, hidden), gravity on (vt+0x28c(1)), event 4 mask 0x24012 (spawn drop)
	set_gravity(true)

func _init_state() -> void:   # Init 0x88111710
	_face(1.0 if facing >= 0 else -1.0)   # the host facing vector (+0xbc) x >= 0 -> dir 1
	fx_mirror = rng.randi_range(0, 999) < 500   # callback (0, 1000) < 500 -> part 1 flip 2
	fx_off = FLAME_OFF
	flags = FLAGS_BODY
	_anim(0, 1.0)
	register_body_from_frame("a000", 0, 0)   # +0x29c..+0x2a8 = (int x0, int y0, int x1, int y1 + 1) of part 0's first frame box, +0x2b0 = 1

func _face(d: float) -> void:   # +0x44d0 and part 0 flip (0 right, 2 left)
	dir = d
	if facing != int(d):
		facing = int(d)
		_place_sprite()   # the flip changes without a frame change (one-frame anims)

func _face_target() -> void:   # target x - x >= 0 -> right
	_face(1.0 if _tp().x - position.x >= 0.0 else -1.0)

func _near() -> bool:   # +0x221 == +0x220 (own room = target room), |dx| < 192, |dy| < 80
	var tp := _tp()
	return _room(position) == _room(tp) and absf(tp.x - position.x) < NEAR_DX and absf(tp.y - position.y) < NEAR_DY

func _go(s: int) -> void:
	prev = state
	_enter(s)

func _think(_dt: float) -> void:   # Think 0x881119c8
	_sync_in()
	_fill_players()
	if done:
		return
	if death_flag:
		death_flag = false
		_go(S_DYING)
	elif hit_flag:
		if state == S_WAIT:
			prev = S_WAIT
			_enter(S_AIM)
		lost = 0.0
	hit_flag = false
	match state:
		S_WAIT: _wait()
		S_AIM: _aim(_dt)
		S_FIRE: _fire_state(_dt)
		S_DYING: _dying()

func _wait() -> void:   # 0x88111a78
	if not entered:
		_anim(0, 1.0)
		entered = true
	if _near():
		_go(S_AIM)

func _aim(dt: float) -> void:   # 0x88111b30
	var limit := AIM_T_HARD if hard else AIM_T
	if not entered:
		if prev == S_WAIT:
			timer = rng.randf_range(0.0, limit)   # callback +0x43f8 (0, limit)
			lost = 0.0
		elif prev == S_FIRE:
			timer = 0.0
		entered = true
	_face_target()
	timer += dt
	if timer > limit:
		_go(S_FIRE)
	if _near():
		lost = 0.0
	else:
		lost += dt
		if lost > LOST_T:
			vel.x = 0.0
			_go(S_WAIT)

func _fire_state(dt: float) -> void:   # 0x88111d28
	if not entered:
		_anim(1, 1.0)
		timer = 0.0
		sub = 0
		fired = 0
		entered = true
	_face_target()
	if sub == 0:
		timer += dt
		if timer > FLASH_T:
			_anim(0, 1.0)
			timer = SHOT_T
			sub = 1
	elif sub == 1:
		timer += dt
		if timer > SHOT_T:
			timer -= SHOT_T
			_fire()
			fired += 1
			if fired >= SHOTS:
				_go(S_AIM)

func _fire() -> void:   # 0x88111f50: spec {pos (x + dir x 0, y - 20), v 0, type 8, id 0x17, facing flag dir < 0, mode 0, power vt+0x260, flags 0x4000010a, depth part 0, life word 5}
	var at := position + Vector2(dir * 0.0, SHOT_DY)
	_spawn(at, Vector2.ZERO)
	if hard:
		_spawn(at, Vector2(dir, SHOT_SPREAD))
		_spawn(at, Vector2(dir, -SHOT_SPREAD))

func _spawn(at: Vector2, v: Vector2) -> void:
	var shot := DllShotFireball.make(at, v, dir < 0.0, atk, rng, SHOT_FLAGS)
	shot.is_solid = is_solid
	shots.append(shot)
	if spawn_shot.is_valid():
		spawn_shot.call(shot)
	elif get_parent() != null:
		get_parent().add_child(shot)

func _dying() -> void:   # 0x88111e88: v = 0, timer 0, part 0 hidden, part 1 shown, gravity off; done when the part 1 anim has ended
	if not entered:
		vel = Vector2.ZERO
		timer = 0.0
		set_gravity(false)
	super()

func _reset() -> void:   # Reset vt+0x144 = the base no-op: the zone / room reset re-runs Load + Init (as FCskl)
	done = false
	drop_done = false
	death_flag = false
	hit_flag = false
	entered = false
	state = S_WAIT
	prev = 0
	_load_state()
	if fx != null:
		fx.queue_free()
		fx = null
	fx_done = false
	flags = FLAGS_BODY
	lost = 0.0
	terrain.in_air = false
	terrain.air_t = 0.0
	vel = Vector2.ZERO
	spr.visible = true
	_prev_pos = Vector2.INF
	position = spawn_pos
	_first = true   # Init again
