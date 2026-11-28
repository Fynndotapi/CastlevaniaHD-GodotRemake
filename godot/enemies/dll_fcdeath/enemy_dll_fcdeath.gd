# DLL_FCdeath (Extra Stage "Origins" boss, name unknown), docs/enemies/DLL_FCdeath.md. DLL `Origins/dll/enemy/DLL_FCdeath.dll` (base 0x88380000, vtable 0x88381de8):
# Load 0x883917d0, Init 0x88391920, Update 0x88391a30, state 0 scan 0x88391be0, state 2 0x88391d90, state 4 0x88391ef8, state 6 0x88392118, pick 0x883923e8,
# target pick 0x88392978, wake test 0x88392ae8, shot scheduler 0x88392c98, scythe spawn 0x88393018. A floater (no gravity flag, no spawn drop): it moves only by its own
# velocity writes. The room scythes = DllShotSoulFcDeath (dll_common).
# States (+0x44c0): 0 room-bounds scan, 1 wait for the wake test, 2 blink-in (1.5 s), 3 idle + pick, 4 jump, 5 death, 6 pause (1.5 s, Hard 1.0) before the picked state.
# Anims (p_FCdeath.opd): 0 `death` (one looped frame), 1 `kama` (the scythe).
class_name EnemyDllFcDeath extends EnemyDllBase
const S_SCAN := 0
const S_WAIT := 1
const S_BLINK := 2
const S_IDLE := 3
const S_JUMP := 4
const S_DEATH := 5
const S_PAUSE := 6
const SCAN_STEP := 16.0          # state 0: 16 px per update
const WAKE_DX := 64.0            # wake test: target x < room centre x + 64
const BLINK_DROP := 80.0         # state 2: drops in from 80 px above in 0.5 s
const BLINK_T := 1.5
const G_NORMAL := 156.8
const G_HARD := 320.0
const RUN_VX := [70.0, 100.0]    # normal, Hard
const RUN_VY := [-140.0, -200.0]
const AIM_V := [105.0, 150.0]
const SHOT_INTERVAL := 2.5       # Hard 1.0; x 0.5 when mode byte is 0
const SHOT_INTERVAL_HARD := 1.0
const SHOT_DELAY := 1.0
const SCATTER := 128.0
const FLAGS_LIVE := 0x40001009
const FLAGS_BLINK := 0x40000008
const SHOT_FLAGS := 0x4000002a

var prev := 0                    # +0x44c4
var phase := 0                   # +0x44c8 scan phase
var timer := 0.0                 # +0x44cc
var side := 1.0                  # +0x4504 jump side
var mode := 1                    # +0x44e8 mode byte (ctor 1)
var next_mode := 1               # +0x4574
var next_state := S_BLINK        # +0x44dc
var face6 := 1.0                 # +0x4570
var jvec := Vector2.ZERO         # +0x4508 / +0x450c
var flight_t := 0.0              # +0x4510
var start := Vector2.ZERO        # +0x44e0 / +0x44e4
var home := 0                    # +0x21f
var b_bottom := 0.0              # +0x44ec / f0 / f4 / f8
var b_top := 0.0
var b_right := 0.0
var b_left := 0.0
var centre := Vector2.ZERO       # +0x44fc / +0x4500
var probe := Vector2.ZERO
var last_in := Vector2.ZERO
var shot_t := 0.0                # +0x4520
var clk := 0.0                   # +0x4524 (wraps at 60)
var shots_on := false            # +0x4528
var tid := -1                    # +0x452c
var pause_t := 1.5               # +0x455c
var lock := false                # +0x4575 once-per-frame lock
var queue: Array = []            # +0x454c: {pos, time}
var shots: Array = []            # specs pushed (tests)
var shot_nodes: Array = []
var spawn_shot: Callable = Callable()
var blink_vis := false           # +0x44d8

func _init() -> void:
	part_layer = 5; part_depth = 25000.0   # Init: layer 5, depth = u16 x 0.002 + [0x883b15ac] = 25000 (static resolved, RE pass 2 2026-11-13); part 1 (death fire) layer 5 depth 25000
	min_rehit = 0.33   # Load: vt+0x2a4(0.33, 1): the player's attacks re-hit no faster than 0.33 s (host 0x82254240; CharacterAttack._rehit_for), CONFIRMED in the four DLC bosses 2026-11-10
	dying_state = S_DEATH
	wake_from = -1
	fx_anim = "a004"
	art_dir = 1                   # Init: flip 0 when the host facing x >= 0 (the art faces right)
	walker = false

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	want_players = true           # Load: +0x4484 = 1
	pause_t = 1.0 if hard else 1.5
	p_floor = true                # floor probe on, offset (0, 20)
	p_floor_ofs = Vector2(0.0, 20.0)
	drop_done = true              # no spawn drop

func _init_state() -> void:       # Init 0x88391920: dir, part 0 hidden, flags 0x40000008
	dir = 1.0 if facing >= 0 else -1.0
	facing = int(dir)
	fx_mirror = rng.randi_range(0, 999) < 500
	_anim(0, 1.0)
	spr.visible = false
	flags = FLAGS_BLINK
	side = dir

func _think(dt: float) -> void:
	_sync_in()
	lock = false                  # vt+0x14: clears +0x4575 every frame
	if not done and not death_flag and tid != -1 and _rec(tid).is_empty():
		tid = _target_id()
	super(dt)

func _go(s: int) -> void:
	prev = state
	_enter(s)

func _run(dt: float) -> void:
	match state:
		S_SCAN: _scan()
		S_WAIT:
			if not entered:
				vel = Vector2.ZERO
				spr.visible = false
				entered = true
			_pick()
		S_BLINK: _blink(dt)
		S_IDLE:
			if not entered:
				shots_on = true
				vel = Vector2.ZERO
				entered = true
			_scheduler(dt)
			_pick()
		S_JUMP: _jump(dt)
		S_PAUSE: _pause(dt)

func _dying() -> void:
	if not entered:
		want_players = false
		p_floor = false
	super._dying()

# ---- state 0 (0x88391be0): room bounds sampled in 16 px steps from the placement point ----
func _scan() -> void:
	if not entered:
		vel = Vector2.ZERO
		home = _room(position)
		phase = 0
		start = position
		probe = position
		last_in = position
		entered = true
	if phase >= 4:
		return
	var d: Vector2 = [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)][phase]
	if _room(probe) == home:
		last_in = probe
		probe += d * SCAN_STEP
		return
	match phase:
		0: b_bottom = last_in.y
		1: b_top = last_in.y
		2: b_right = last_in.x
		3: b_left = last_in.x
	probe = start
	last_in = start
	phase += 1
	if phase >= 4:
		centre = Vector2((b_left + b_right) * 0.5, (b_top + b_bottom) * 0.5)
		prev = S_SCAN
		_enter(S_WAIT)

# ---- targets ----
func _pick_target() -> int:   # 0x88392978
	if player_recs.size() > 1:
		var best := -1
		var bd := 999999.0
		for r in player_recs:
			if r.room != home:
				continue
			var d2: float = (r.pos - position).length_squared()
			if d2 < bd:
				bd = d2
				best = r.id
		if best != -1:
			return best
	return _target_id()

func _t_pos() -> Vector2:
	return _rec_pos(tid, _tp())

func _t_room() -> int:
	var r := _rec(tid)
	return r.room if not r.is_empty() else _room(_tp())

func _wake() -> bool:         # 0x88392ae8
	return _room(position) == _t_room() and _t_pos().x < centre.x + WAKE_DX

# ---- pick 0x883923e8 (states 1 and 3, once per frame) ----
func _pick() -> void:
	if lock:
		return
	if state == S_WAIT:
		if not _wake():
			return
		tid = _pick_target()
		next_mode = 1
		next_state = S_BLINK
		face6 = dir
		_to_pause()
	elif state == S_IDLE:
		tid = _pick_target()
		var tp := _t_pos()
		if _t_room() == home and _room(position) == home:
			jvec = Vector2(1.0, 0.0) if side >= 0.0 else Vector2(-1.0, 0.0)
			face6 = 1.0 if tp.x - position.x >= 0.0 else -1.0
			next_mode = 1
		else:
			var v := tp - position
			v = v.normalized() if v.length() != 0.0 else Vector2.ZERO
			var deg := floorf(fposmod(atan2(v.y, v.x), TAU) * 180.0 / PI)   # whole degrees
			jvec = Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
			face6 = 1.0 if jvec.x >= 0.0 else -1.0
			next_mode = 0
		next_state = S_JUMP
		_to_pause()
		lock = true

func _to_pause() -> void:
	_go(S_PAUSE)

func _pause(dt: float) -> void:   # 0x88392118
	if not entered:
		timer = 0.0
		vel = Vector2.ZERO
		dir = 1.0 if face6 >= 0.0 else -1.0
		facing = int(dir)
		entered = true
	timer += dt
	_scheduler(dt)
	if timer >= pause_t:
		mode = next_mode
		_go(next_state)

func _blink(dt: float) -> void:   # 0x88391d90
	if not entered:
		timer = 0.0
		side = dir
		entered = true
	timer += dt
	blink_vis = not blink_vis
	spr.visible = blink_vis
	_set_off(-BLINK_DROP * (1.0 - clampf(2.0 * timer, 0.0, 1.0)))
	if timer >= BLINK_T:
		flags = FLAGS_LIVE
		spr.visible = true
		_set_off(0.0)
		_go(S_IDLE)

func _g() -> float:
	return G_HARD if hard else G_NORMAL

func _jump(dt: float) -> void:    # 0x88391ef8
	var h := 1 if hard else 0
	if not entered:
		timer = 0.0
		if mode == 1:
			vel = Vector2(jvec.x * RUN_VX[h], RUN_VY[h])
		else:
			vel = Vector2(jvec.x * AIM_V[h], jvec.y * AIM_V[h] + RUN_VY[h])
			flight_t = (RUN_VY[h] / _g()) * -2.0
		entered = true
	timer += dt
	vel.y += _g() * dt
	if mode == 1:
		if (vel.x > 0.0 and position.x > b_right) or (vel.x < 0.0 and position.x < b_left):
			vel.x = -vel.x
		if vel.y > 0.0 and position.y > start.y and position.x > b_left and position.x < b_right and r_floor != 0:
			side = 1.0 if vel.x > 0.0 else -1.0
			vel = Vector2.ZERO
			_go(S_IDLE)
			return
	else:
		if timer >= flight_t and r_floor != 0:
			side = 1.0 if vel.x >= 0.0 else -1.0
			vel = Vector2.ZERO
			_go(S_IDLE)
			return
	_scheduler(dt)

# ---- shot scheduler 0x88392c98 + spawn 0x88393018 ----
func _scheduler(dt: float) -> void:
	if not shots_on:
		return
	clk = fposmod(clk + dt, 60.0)
	shot_t += dt
	var iv := (SHOT_INTERVAL_HARD if hard else SHOT_INTERVAL) * (0.5 if mode == 0 else 1.0)
	if shot_t > iv and not lock:
		shot_t -= iv
		var p: Vector2
		if mode == 1:
			p = Vector2(rng.randf_range(b_left, b_right), rng.randf_range(b_top, b_bottom))
		else:
			p = position + Vector2(rng.randf_range(-SCATTER, SCATTER), rng.randf_range(-SCATTER, SCATTER))
		queue.append({"pos": p, "time": fposmod(clk + SHOT_DELAY, 60.0)})
	if not queue.is_empty():
		var q = queue[0]
		var diff := fposmod(clk - float(q.time), 60.0)
		if diff < 30.0:
			queue.pop_front()
			_spawn_scythe(q.pos)

# The shell's target search (0x82495ab8 -> 0x82533fa0, CONFIRMED): circles (region class 0x821e1934 kind 2) of radius 16 k px (k = 1..range/16)
# around the point, posted on the enemy-side list (enemy owner: 0x40000000); 0x82534460 queries them smallest first with mask 0x40000002
# (test only, bit 1 = the other is a player-side target: players only) and the first circle that meets a player's body box wins
# (circle vs box 0x823c59c8: centre inside the box, or the box's closest point within the radius); ties by player order. The tracker then
# takes a living player in the same room as the shot and aims at its body point.
func scythe_target(p: Vector2, rng_px: float) -> Variant:
	var best = null
	var best_k := 99
	var rings := int(rng_px / 16.0)
	for r in player_recs:
		if r.dead:   # no room test: the boss scythes call vt+0x4fc(1) (SO-G4, DLC_ENEMIES.md "Shell target search")
			continue
		var body: Rect2 = r.get("body", Rect2(r.pos, Vector2.ZERO))
		var c := Vector2(clampf(p.x, body.position.x, body.end.x), clampf(p.y, body.position.y, body.end.y))
		var k := maxi(1, int(ceilf(p.distance_to(c) / 16.0)))
		if k <= rings and k < best_k:
			best_k = k
			best = r.pos
	return best

func _spawn_scythe(p: Vector2) -> void:   # spec {pos, v 0, type 0, id 0x4e, facing flag dir <= 0, word 8 = 1, power ATK, flags 0x4000002a}
	var spec := {"type": 0, "id": 0x4e, "pos": p, "face_left": dir <= 0.0, "power": atk, "flags": SHOT_FLAGS}
	shots.append(spec)
	shot_nodes.append(DllShotSoulFcDeath.emit(self, spec))

func contact_boxes() -> Array:   # flags 0x40000008 (blink-in): hittable, no contact damage
	return [] if (flags & 1) == 0 else super.contact_boxes()

func hurt_boxes() -> Array:      # bit 3 only is enough to be hit (the blink-in is hittable)
	if not spr.visible or state == dying_state:
		return []
	return boxes().slice(0, 1)

func _reset() -> void:
	super._reset()
	prev = 0
	phase = 0
	shots_on = false
	queue.clear()
	lock = false
	tid = -1
	mode = 1
	flags = FLAGS_BLINK
	spr.visible = false
	want_players = true
	p_floor = true
