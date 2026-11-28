# DLL_FCbigbat (Extra Stage "Origins" giant bat), docs/enemies/DLL_FCbigbat.md. DLL `Origins/dll/enemy/DLL_FCbigbat.dll` (base 0x88a80000): factory 0x88a913f0
# (object 0x454c bytes), Load 0x88a917e0, Init 0x88a919f8, set.dat param 0x88a91710 (bit 0 -> variant +0x44fc), Think 0x88a91ab0, pick 0x88a922b0, fly 0x88a91ce0,
# dive 0x88a91d90, shoot 0x88a91f70 (+ spec 0x88a92c70), wait 0x88a92020, death in the Think (state 5).
# The "node graph" of the earlier outline is the host's PLAYER record list (+0x448c, EnemyDllBase._fill_players): the bat chases player records.
# States (+0x44c0): 0 hang / wake, 1 hover / pick, 2 fly toward the target, 3 dive, 4 shoot, 5 death (FCcommon anim 4 "bossfire"), 6 wait (variant 1; the online
# copy also interpolates here: not built, +0x440a = 0 offline). Anims (p_FCbigbat.opd): 0 wait, 1 fly.
class_name EnemyDllFcBigbat extends EnemyDllBase
const S_HANG := 0
const S_HOVER := 1
const S_FLY := 2
const S_DIVE := 3
const S_SHOOT := 4
const S_DEATH := 5
const S_WAIT := 6
const WAKE := 192.0          # 0x88a81d2c: |dx| and |dy| < 192 in the bat's room (0x88a92990)
const AIM_UP := 32.0         # 0x88a81d64: the fly direction aims 32 px above the target point (0x88a92b30)
const FLY_SPEED := 120.0     # 0x88a81d08
const FLY_T := 0.5           # 0x88a81d0c
const HOVER_T := 1.0         # 0x88a81cf8 (variant 0 state 1)
const BELOW := [Vector2(80.0, 80.0), Vector2(100.0, 160.0)]   # 0x88a92a60: dive when 0 < dy < y and |dx| < x (variant 0 / 1)
const DIVE_WAIT := 1.0       # 0x88a81cf8: flaps at anim speed 2 (0x88a81d20) first
const DIVE_SPEED := 200.0    # 0x88a81cfc
const DIVE_ACC := -180.0     # 0x88a81d04: vy += -180 dt (the dive curves back up)
const DIVE_T := 1.2          # 0x88a81d00
const SHOOT_T := 0.3         # 0x88a81d10
const SPREAD := 0.5235988    # 0x88ab120c: Hard adds two shots at +-30 degrees
const UP_MIN := PI / 6.0     # 0x88ab15b4 = pi/2 x 1/3 (static init 0x88aa3338): random up direction for the dive pick (0x88a92bb8)
const UP_MAX := PI - PI / 6.0   # 0x88ab15b8 (0x88aa3360)
const WAIT6 := 1.5           # 0x88a81d14; Hard 1.0 (0x88a81cf8)
const FLAGS_BODY := 0x40000029
const SHOT_FLAGS := 0x4000010a   # spec word 10: bit 3 = breakable

var variant := 0             # +0x44fc
var prev := 0                # +0x44c4
var sub := 0                 # +0x44c8
var timer := 0.0             # +0x44cc
var hit_now := false         # +0x44d9: damaged this Think (wakes variant 0)
var room_lock := false       # +0x44d8: leaving the home room ends fly / dive (variant 1)
var dvec := Vector2.ZERO     # +0x44e0 / +0x44e4
var speed := FLY_SPEED       # +0x44e8
var fly_t := FLY_T           # +0x44ec
var aim := Vector2.ZERO      # +0x44f0 / +0x44f4: the target record point taken at the pick
var tid := -1                # +0x44f8: the chosen player record
var acc_y := 0.0             # +0x44dc
var wait6 := WAIT6           # +0x4530
var next6 := 7               # +0x453c
var same6 := true            # +0x4549
var home := 0                # +0x21f
var shots: Array = []        # spawned fireballs (tests)
var spawn_shot: Callable = Callable()   # stage_objects: adds the shot to the stage and the damage list

func _init() -> void:
	part_layer = 5; part_depth = 25000.0   # Init 0x88a91a3c (listing; not in the decompile): record +0x18 = 5, depth u16 +0x43fe x 0.002 + 25000 (0x88ab15ac)
	dying_state = S_DEATH
	fx_anim = "a004"

func _load_state() -> void:   # Load 0x88a917e0 (variant from the set.dat param, vt+0x10 0x88a91710 runs first)
	variant = param & 1
	if variant == 1:   # vt+0x2a4(0.33, 1): hits it takes re-hit no sooner than 0.33 s (host 0x82254240, built 2026-11-09: min_rehit); HP / max HP x2, ATK x1.2
		min_rehit = 0.33   # UNK 0x88a81d1c
		want_players = true
		hp *= 2.0
		max_hp *= 2.0
		atk *= 1.2
		base_atk = atk
		room_lock = true
	wait6 = 1.0 if hard else WAIT6
	flags = FLAGS_BODY

func _init_state() -> void:   # Init 0x88a919f8: part 0 layer 5 / depth / scale 1, part 1 hidden at (0, 0); no facing, no flip (never mirrored)
	_load_state()
	facing = art_dir
	dir = 1.0
	fx_mirror = false
	_anim(1 if variant == 0 else 0, 1.0)

func _go(s: int) -> void:
	prev = state
	_enter(s)

func _think(dt: float) -> void:   # 0x88a91ab0
	_fill_players()
	if done:
		return
	if death_flag:
		death_flag = false
		_go(S_DEATH)
	elif hit_flag:
		hit_now = true
	elif tid != -1 and _rec(tid).is_empty():   # the chosen record is gone: back to the host's target
		tid = _target_id()
	hit_flag = false
	match state:
		S_HANG:
			if not entered:
				vel = Vector2.ZERO
				home = _room(position)   # vt+0xa4(+0x221)
				entered = true
			_pick(dt)
		S_HOVER:
			if not entered:
				_anim(1, spr.speed_scale)
				timer = 0.0
				vel = Vector2.ZERO
				entered = true
			_pick(dt)
		S_FLY: _fly(dt)
		S_DIVE: _dive(dt)
		S_SHOOT: _shoot(dt)
		S_DEATH: _dying()
		S_WAIT: _wait(dt)
	hit_now = false

func _dying() -> void:   # state 5: part 0 hidden, part 1 (bossfire) shown, the drop flag off, the player list off; done at the anim end
	if not entered:
		want_players = false
	super._dying()

func _wake() -> bool:   # 0x88a92990: the record (or the target point / target room) is in the bat's room within 192 x 192
	var r := _rec(tid)
	var p: Vector2 = r.pos if not r.is_empty() else _tp()
	var room: int = r.room if not r.is_empty() else _room(_tp())
	return _room(position) == room and absf(p.x - position.x) < WAKE and absf(p.y - position.y) < WAKE

func _below(id: int) -> bool:   # 0x88a92a60
	var p := _rec_pos(id, _tp())
	var b: Vector2 = BELOW[variant]
	var dy := p.y - position.y
	return dy > 0.0 and dy < b.y and absf(p.x - position.x) < b.x

func _toward(id: int) -> Vector2:   # 0x88a92b30: unit vector to (record point or +0x9c) - (0, 32)
	var p := _rec_pos(id, _tp()) - Vector2(0.0, AIM_UP)
	var d := p - position
	return d.normalized() if d.length() != 0.0 else Vector2.ZERO

func _rand_up() -> Vector2:   # 0x88a92bb8: a = frand(pi/6, 5 pi/6), (cos a, -sin a)
	var a := rng.randf_range(UP_MIN, UP_MAX)
	return Vector2(cos(a), -sin(a))

func _nearest() -> int:   # 0x88a927a0: with 2+ records, the nearest live record in the home room; else the host's target
	if player_recs.size() > 1:
		var best := -1
		var bd := 999999.0   # 0x88a81d68
		for r in player_recs:
			if r.room != home:
				continue
			var d: float = (r.pos - position).length_squared()
			if d < bd:
				bd = d
				best = r.id
		if best != -1:
			return best
	return _target_id()

func _take_aim(id: int) -> void:   # 0x88a95258 writes +0x44f0 only when the record exists
	var r := _rec(id)
	if not r.is_empty():
		aim = r.pos

func _pick(dt: float) -> void:   # 0x88a922b0 (offline branches; +0x440a = 0)
	if variant == 0:
		if state == S_HANG:
			if not (_wake() or hit_now):
				return
			var t := _target_id()
			if t == -1:
				return
			tid = t
			want_players = true   # +0x4484
			dvec = _toward(tid)
			speed = FLY_SPEED
			fly_t = FLY_T
			_go(S_FLY)
			return
		timer += dt
		if timer < HOVER_T:
			return
		if _below(tid):
			_take_aim(tid)
			dvec = _rand_up()
			_go(S_DIVE)
		else:
			_take_aim(tid)
			dvec = _toward(tid)
			_go(S_SHOOT)
		speed = FLY_SPEED
		fly_t = FLY_T
		return
	if state == S_HANG:
		if not _wake():
			return
		tid = _nearest()
		dvec = _toward(tid)
		next6 = S_FLY
		same6 = true
	else:
		tid = _nearest()
		var r := _rec(tid)
		var rroom: int = r.room if not r.is_empty() else 0
		same6 = home == rroom and home == _room(position)
		_take_aim(tid)
		if _below(tid):
			dvec = _rand_up()
			next6 = S_DIVE
		else:
			dvec = _toward(tid)
			next6 = S_SHOOT
	speed = FLY_SPEED
	fly_t = FLY_T
	_go(S_WAIT)

func _fly(dt: float) -> void:   # 0x88a91ce0
	if not entered:
		_anim(1, spr.speed_scale)
		entered = true
		timer = 0.0
		vel = dvec * speed
	timer += dt
	if timer < fly_t and (not room_lock or home == _room(position)):
		return
	_go(S_HOVER)

func _dive(dt: float) -> void:   # 0x88a91d90
	if not entered:
		_anim(1, 2.0)
		sub = 0
		timer = 0.0
		entered = true
		vel = Vector2.ZERO
	if sub == 0:
		timer += dt
		if timer < DIVE_WAIT:
			return
		timer = 0.0
		var d := aim - position
		d = d.normalized() if d.length() != 0.0 else Vector2.ZERO
		var a := atan2(d.x, d.y)   # 0x88a969e0(dx, dy): the angle from straight down
		if a > PI / 2.0 or a < -PI / 2.0:   # 0x88ab15bc = pi/2: never upward; a target above -> sideways
			var c := PI / 2.0 if a > 0.0 else -PI / 2.0
			d = Vector2(sin(c), cos(c))
		sub = 1
		vel = d * DIVE_SPEED
		acc_y = DIVE_ACC
		return
	timer += dt
	if timer >= DIVE_T:
		spr.speed_scale = 1.0
		_go(S_HOVER)
		return
	vel.y += acc_y * dt
	if room_lock and home != _room(position):
		spr.speed_scale = 1.0
		_go(S_HOVER)

func _shoot(dt: float) -> void:   # 0x88a91f70
	if not entered:
		_anim(1, spr.speed_scale)
		timer = 0.0
		vel = Vector2.ZERO
		_fire()
		entered = true
	timer += dt
	if timer >= SHOOT_T:
		_go(S_FLY)

func _fire() -> void:   # 0x88a92c70: spec {pos, v = unit(aim - pos), type 8, id 0x17, facing flag (+0x44d0 < 0) = 0, flags 0x4000010a, power vt+0x260, life word 5}
	var d := aim - position
	d = d.normalized() if d.length() != 0.0 else Vector2.ZERO
	_spawn(d)
	if hard:
		for s in [SPREAD, -SPREAD]:
			var c := cos(s)
			var n := sin(s)
			_spawn(Vector2(d.x * c - d.y * n, d.y * c + d.x * n))

func _spawn(v: Vector2) -> void:
	var shot := DllShotFireball.make(position, v, false, atk, rng, SHOT_FLAGS)
	shot.is_solid = is_solid
	shots.append(shot)
	if spawn_shot.is_valid():
		spawn_shot.call(shot)
	elif get_parent() != null:
		get_parent().add_child(shot)

func _wait(dt: float) -> void:   # 0x88a92020 (offline: no interpolation, +0x4548 = 0)
	if not entered:
		timer = 0.0
		vel = Vector2.ZERO
		entered = true
	timer += dt
	if timer >= wait6:
		room_lock = same6
		_go(next6)

func _reset() -> void:
	super._reset()
	prev = 0
	tid = -1
	hit_now = false
	want_players = variant == 1
	room_lock = variant == 1
	spr.speed_scale = 1.0
	_anim(1 if variant == 0 else 0, 1.0)
