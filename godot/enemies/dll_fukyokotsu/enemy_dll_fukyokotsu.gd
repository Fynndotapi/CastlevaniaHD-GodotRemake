# DLL_FuKyokotsu (Extra Stage "The Legend of Fuma", the head-like Ryukotsuki piece that patrols the ceiling room and drops katanas), docs/enemies/DLL_FuKyokotsu.md. DLL
# `The_Legend_of_Fuma/dll/enemy/DLL_FuKyokotsu.dll` (base 0x89200000, decompile `_scratch/dllpe2/FuKyokotsu.c`): factory 0x89211880 / ctor (object 0x4684 bytes, name
# "DLL_FuKyokotsu", vtable 0x892020e8), Load 0x89211988 (vt+0x8), Init 0x89211b10 (vt+0xc), event 4 0x89211d68 (vt+0x14: the spawn drop + the position record), pre-think 0x89211dc8
# (vt+0x18: the two companion records), Update 0x89211e18 (vt+0x1c), state functions 0x89211f78 (0 init) / 0x89212c68 (1 wait, + the attack scheduler of state 2) / 0x89212408 (2
# patrol + hops) / 0x892125c0 (3 death) / inline (4 hold), katana slots 0x89213d48, katana order 0x892128c8, ceiling rain 0x892129f0 / 0x89212b88, pick 0x89213140, souls 0x892136c0.
# Fields: +0x44c0 state, +0x44c4 sub, +0x44c8 clock, +0x44cc dir, +0x44d0 entered, +0x44d1 done, +0x44d2 spawn drop done, +0x44d3 / +0x44d4 hit / death requests, +0x44d8 tick clock,
# +0x44dc busy, +0x44e0 death count, +0x44e4 order index, +0x44e8.. six side bytes, +0x44f0 order timer, +0x44f4 order running, +0x44f5 order pattern, +0x44f6 order pending,
# +0x44f8 hop timer, +0x44fc hop active, +0x44fd hop count, +0x44fe hop requested, +0x4500 rain accumulator, +0x4504 rain timer, +0x4508 rain running, +0x4509 rain armed,
# +0x450a rain pattern, +0x4510.. 16 rain positions, +0x451c / +0x4520 patrol bounds, +0x4524 ceiling y, +0x4528 floor y, +0x452c published death byte, +0x4530 / +0x4534 published
# position, +0x4538 / +0x453c companion links, +0x455c souls arrived, +0x455d souls active, souls +0x4560.. / +0x4580.., slots +0x45a0 + 0x1c k, hold +0x4660 / +0x4664.
class_name EnemyDllFuKyokotsu extends EnemyDllBase
const S_INIT := 0
const S_WAIT := 1
const S_PATROL := 2
const S_DYING := 3
const S_HOLD := 4
const DIR_SOUL := "res://assets/enemies_dlc/03/dll_mbossoul/mbossoul"
const SOUL_ANIMS := [1, 3]     # Load: vt+0x388(1, 1, 2) / vt+0x388(3, 1, 2): mbossoul anims 1 and 3 (list 2)
const BOOM_DIR := "res://assets/enemies_dlc/03/dll_fumacom/fumacom"
const BOOM_ANIM := "a005"      # the death effect records: fumacom anim 5 "boss bakuhatsu", layer 5, life mode 1 (same record layout as Dokugan's anim 4)
const HOLD_T := 1.5            # Load: +0x4660 = 1.5 (Hard 1.0)
const HOLD_T_HARD := 1.0
const SPEED := 20.0            # 0x89201cd0 / Hard 40 (0x89201cd4)
const SPEED_HARD := 40.0
const BOUND_SHRINK := 172.0    # 0x89201cc8: the patrol bounds = the room walls shrunk by 172 each
const SLOT_X0 := 16.0          # the 16 rain positions: left wall + 16 + 32 k, ceiling + 32
const SLOT_DX := 32.0
const SLOT_DY := 32.0
const PROBE_STEP := 8.0
const TICK_T := 1.5            # 0x89201d60: the attack decision tick
const HOP_VY := -250.0         # 0x89201f84
const HOP_GAP := 0.2           # 0x89201f80
const HOP_WAIT := 1.5          # the hops start 1.5 s after the tick (0x89201d60)
const SEQ_START := 1.5         # 0x89213140 sets the order timer to 1.5
const SEQ_STEP := 0.5          # 0x89201d1c: one katana released per 0.5 s
const SEQ_TAIL := 1.0          # 0x89201d58: 1.0 s after the sixth
const RAIN_ACC_T := 3.0        # 0x89201d5c
const RAIN_DELAY := 1.5
const RAIN_T := 5.0            # 0x89201d6c
const SLOT_T := 3.8            # 0x89201d50 (Hard 2.8 = 0x89201d54): seconds before a free slot makes a new katana
const SLOT_T_HARD := 2.8
const ANCHORS := [Vector2(36, -16), Vector2(-36, -16), Vector2(36, -48), Vector2(-36, -48), Vector2(22, -80), Vector2(-22, -80)]   # 0x89201d20
const ORDER := [0, 1, 2, 3, 4, 5, 1, 0, 3, 2, 5, 4, 5, 4, 3, 2, 1, 0, 4, 5, 2, 3, 0, 1]   # 0x89201fb4: 4 patterns x 6 slots
const RAIN_NORMAL := [   # 0x89201d70: 4 patterns x 16 times (9.9 = never)
	[0.0, 9.9, 0.4, 9.9, 0.8, 9.9, 1.2, 9.9, 1.6, 9.9, 2.0, 9.9, 2.4, 9.9, 2.8, 9.9],
	[9.9, 0.0, 9.9, 0.4, 9.9, 0.8, 9.9, 1.2, 9.9, 1.6, 9.9, 2.0, 9.9, 2.4, 9.9, 2.8],
	[9.9, 2.8, 9.9, 2.4, 9.9, 2.0, 9.9, 1.6, 9.9, 1.2, 9.9, 0.8, 9.9, 0.4, 9.9, 0.0],
	[2.8, 9.9, 2.4, 9.9, 2.0, 9.9, 1.6, 9.9, 1.2, 9.9, 0.8, 9.9, 0.4, 9.9, 0.0, 9.9]]
const RAIN_HARD := [   # 0x89201e70
	[0.0, 1.2, 0.4, 1.6, 0.8, 2.0, 1.2, 2.4, 1.6, 2.8, 2.0, 3.2, 2.4, 3.6, 2.8, 4.0],
	[1.2, 0.0, 1.6, 0.4, 2.0, 0.8, 2.4, 1.2, 2.8, 1.6, 3.2, 2.0, 3.6, 2.4, 4.0, 2.8],
	[4.0, 2.8, 3.6, 2.4, 3.2, 2.0, 2.8, 1.6, 2.4, 1.2, 2.0, 0.8, 1.6, 0.4, 1.2, 0.0],
	[2.8, 4.0, 2.4, 3.6, 2.0, 3.2, 1.6, 2.8, 1.2, 2.4, 0.8, 2.0, 0.4, 1.6, 0.0, 1.2]]
const SHOT_FLAGS := 0x400010a2   # katanas and rain (bit 3 clear: not breakable by the project rule; see the doc, Rule 9)
const SHOT_SOUL_FLAGS := 0x40000042   # wisps / arrival flash: the spec flags word is not set in these records (host default); logged as 0
const SOUL_FOLLOW := 3.0       # 0x89201d5c
const SOUL_DX := 32.0          # 0x89201d64 / 0x89201cd8
const SOUL_DY := -48.0         # 0x89201cdc
const SOUL_WAIT := 9.0         # 0x89201fb0 (both souls)
const SOUL_PARTICLES := 20
const WISP_T := 0.1            # 0x89201fa8
const WISP_R := 16.0           # 0x89201fe0: rand(-16, 16) per axis
const FLASH_POS := [Vector2(4, 6), Vector2(3952, 1120), Vector2(3952, 1152)]   # 0x89201f90: indexed by the souls arrived (1 -> (3952, 1120), 2 -> (3952, 1152))
const DEATH_STEP := 0.1
const DEATH_N := 30            # 29 random effects, the 30th tick is the final burst
const DEATH_FINAL := [Vector2(-12, -16), Vector2(-4, -32), Vector2(4, -48), Vector2(12, -64)]   # 0x89201cf8
const SE_DEATH := 0x35         # Function_89216768: sound record {0x35, x, y}
const LINK_Y := [Vector2(416.0, 1624.0), Vector2(608.0, 688.0)]   # 0x8923108c / 0x89231094: the find points = the set.dat positions of DLL_FuDokugan / DLL_FuRyukibi
const LINK_NAMES := ["DLL_FuDokugan", "DLL_FuRyukibi"]   # 0x89202080 / 0x89202090

var sub := 0                 # +0x44c4
var hold_next := S_PATROL    # +0x4664
var hold_dur := HOLD_T       # +0x4660
var home_room := 0           # +0x21f
var bound_l := 0.0           # +0x451c (left wall x + 172)
var bound_r := 0.0           # +0x4520 (right wall x - 172)
var ceil_y := 0.0            # +0x4524
var floor_y := 0.0           # +0x4528
var rain_pos: Array = []     # +0x4510..: 16 records {x, y, fired}
var find_enemy: Callable = Callable()   # host +0x4474 = 0x8225aba0
var comp: Array = [null, null]          # +0x4538 / +0x453c: the linked companions (DLL_FuDokugan, DLL_FuRyukibi)
var comp_dead := [false, false]         # +0x4540 / +0x454c: first byte of the companion's published record
var comp_pos := [Vector2.ZERO, Vector2.ZERO]   # +0x4544 / +0x4548, +0x4550 / +0x4554
var link_wait := 0           # +0x4558 counter
var ryukibi_found := false   # +0x452d (set when the second link resolved; the DLL never reads it back)
var busy := false            # +0x44dc
var tick_clock := 0.0        # +0x44d8
var hop_req := false         # +0x44fe
var hop_active := false      # +0x44fc
var hop_count := 0           # +0x44fd
var hop_timer := 0.0         # +0x44f8
var seq_pending := false     # +0x44f6
var seq_running := false     # +0x44f4
var seq_idx := 0             # +0x44e4
var seq_timer := 0.0         # +0x44f0
var seq_pattern := 0         # +0x44f5
var seq_dirs := [false, false, false, false, false, false]   # +0x44e8..: 1 = the chosen player is to the right
var rain_acc := 0.0          # +0x4500
var rain_timer := 0.0        # +0x4504
var rain_running := false    # +0x4508
var rain_armed := false      # +0x4509
var rain_pattern := 0        # +0x450a
var death_count := 0         # +0x44e0
var souls := 0               # +0x455c: souls arrived
var souls_active := false    # +0x455d
var soul_state := [0, 0]     # +0x4560 / +0x4580
var soul_clock := [0.0, 0.0] # +0x4564 / +0x4584
var soul_spawn := [0.0, 0.0] # +0x4578 / +0x4598
var soul_count := [0, 0]     # +0x457c / +0x459c
var soul_pos := [Vector2.ZERO, Vector2.ZERO]   # +0x4568 / +0x456c, +0x4588 / +0x458c: absolute
var soul_sprite: Array = [null, null]          # part records 1 / 2 (mbossoul anims 1 / 3)
var soul_vis := [false, false]                 # part records +0xad / +0x131
# The six katana slots (0x1c-byte records at +0x45a0 + 0x1c k). The record is shared with the host katana object, which gets a pointer to it in the shot spec word [7]:
# +0 / +4 anchor offset, +8 owner-dying byte, +9 active (a katana exists), +0xc go word (the order sets it), +0x10 side float (+-1), +0x14 index, +0x15 ready byte (written by the
# host katana, unread), +0x18 re-make timer.
var slots: Array = []
var shots_requested := 0
var shot_log: Array = []     # {type, id, pos, vel, mode, flags, power, life, face_left, slot}
var spawn_shot: Callable = Callable()   # stage: adds a shot node to the stage and the damage list (StageObjects wires it)
var shots: Array = []            # shot nodes spawned (id 0x59 = DllShotFumaSoul, id 0x58 = DllShotFumaKatana)
var pub_dead := false        # +0x452c
var pub_pos := Vector2.ZERO  # +0x4530 / +0x4534
var last_dt := 0.0
var sounds: Array = []       # SE ids pushed (test hook)
var effects_made := 0        # effect records pushed (test hook)

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: part 0 record +0x18 = 3, depth u16 +0x43fe x 0.002 + 10000 (0x89231428); other parts 25000 (0x8923144c)
	walker = true
	dying_state = S_DYING
	wake_from = -1           # the damaged-alive flag (+0x44d3) is cleared every Update and never read
	want_players = true      # ctor: +0x4484 = 1
	_reset_slots()

func _reset_slots() -> void:   # ctor: slot k = {anchor 0, byte 8 = 0, index k, active 0, go 0, ready 0, timer = 3.8 (Hard 2.8)}
	slots.clear()
	for k in 6:
		slots.append({"ax": 0.0, "ay": 0.0, "dying": false, "active": false, "go": false, "side": 0.0, "idx": k, "ready": false, "timer": SLOT_T})

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_make_souls()

func _make_souls() -> void:
	var sfr := OpdLoader.load_object(DIR_SOUL)
	for i in 2:
		var s := AnimatedSprite2D.new()
		s.sprite_frames = sfr
		s.material = OpdLoader.make_material(DIR_SOUL)
		s.centered = false
		s.z_as_relative = false   # soul part records 1 / 2: Load creates them with the record defaults layer 3, depth 25000 (not overwritten): the effect band in front of the players and shots
		s.z_index = DrawOrder.layer_depth(3, 25000.0)
		s.visible = false
		add_child(s)
		var n := "a%03d" % int(SOUL_ANIMS[i])
		sfr.set_animation_loop(n, true)
		s.play(n)
		s.frame_changed.connect(_place_souls)
		soul_sprite[i] = s

func _place_souls() -> void:   # part 1 / 2 draw offset (+0xc4 / +0x148) = the soul position - the body position; soul 1 flips opposite to the body, soul 2 with it
	for i in 2:
		var s: AnimatedSprite2D = soul_sprite[i]
		if s == null or s.sprite_frames == null:
			continue
		var o: Vector2 = s.sprite_frames.get_meta("offsets")[s.animation][s.frame]
		var mirrored := (dir < 0.0) if i == 0 else (dir > 0.0)
		SpriteFlip.place(s, o + (soul_pos[i] - position), mirrored, 0.0)
		s.visible = soul_vis[i] and spr.visible

func _place_sprite() -> void:
	super()
	_place_souls()

func _init_state() -> void:   # Load 0x89211988 + Init 0x89211b10: part 0 anim 0 looped (list 0), souls hidden, gravity on, body rect = frame 0 box 0, facing from the set.dat flip
	flags = 0x40000009
	_anim(0, 1.0)
	spr.visible = true
	set_gravity(true)
	register_body_from_frame("a000", 0)
	hold_dur = HOLD_T_HARD if hard else HOLD_T
	_face(1.0 if facing >= 0 else -1.0)
	for s in slots:
		s.timer = SLOT_T_HARD if hard else SLOT_T

func _face(d: float) -> void:   # 0x89213608: d >= 0 -> dir +1, part 0 flip 2 (mirrored), soul 1 flip 0, soul 2 flip 2; floor probe (dir x 4, 6) on
	dir = 1.0 if d >= 0.0 else -1.0
	facing = int(dir)
	p_floor = true
	p_floor_ofs = Vector2(dir * 4.0, 6.0)

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

# vt+0x18 pre-think 0x89211dc8: the words of a linked companion's published record -> +0x4540.. / +0x454c.. (first byte nonzero = the companion has died; words 1 / 2 = its position).
func _pre_think() -> void:
	for i in 2:
		var c = comp[i]
		if c != null and is_instance_valid(c):
			comp_dead[i] = bool(c.get("pub_dead")) if "pub_dead" in c else false
			comp_pos[i] = c.get("pub_pos") if "pub_pos" in c else c.position

func _think(dt: float) -> void:
	if done:
		return
	last_dt = dt
	_pre_think()
	super(dt)
	if not done or state == S_DYING:   # Update 0x89211e18 runs the souls and the katana slots after the state function (also in the update that finishes the death)
		_souls(dt)
		_slot_make(dt)
	_place_sprite()

func _physics_process(dt: float) -> void:
	pub_pos = position   # event 4 0x89211d68: the position record +0x4530 / +0x4534
	super(dt)

func _run(dt: float) -> void:
	match state:
		S_INIT: _s_init()
		S_WAIT:
			_s_wait()
		S_PATROL: _s_patrol(dt)
		S_HOLD: _s_hold(dt)

func _go(s: int) -> void:
	state = s
	entered = false

# ---------------------------------------------------------------- state 0 (0x89211f78)
func _s_init() -> void:
	match sub:
		0:
			if not entered:
				clock = 0.0
				home_room = _room(position)   # vt+0xa4(+0x221)
				entered = true
			p_wall_l = true
			p_wall_r = true
			p_ceil = true
			p_floor = true
			p_wall_l_ofs = Vector2(-8.0, -16.0)
			p_wall_r_ofs = Vector2(8.0, -16.0)
			p_ceil_ofs = Vector2(0.0, -24.0)
			p_floor_ofs = Vector2(0.0, -8.0)
			sub = 1
		1:
			if r_wall_l == 0:
				p_wall_l_ofs.x -= PROBE_STEP
			if r_wall_r == 0:
				p_wall_r_ofs.x += PROBE_STEP
			if r_ceil == 0:
				p_ceil_ofs.y -= PROBE_STEP
			if r_floor == 0:
				p_floor_ofs.y += PROBE_STEP
			if r_wall_l != 0 and r_wall_r != 0 and r_ceil != 0 and r_floor != 0:
				p_wall_l = false
				p_wall_r = false
				p_ceil = false
				p_floor = false
				var lx := p_wall_l_ofs.x + r_wall_l + position.x
				var rx := p_wall_r_ofs.x + r_wall_r + position.x
				ceil_y = p_ceil_ofs.y + r_ceil + position.y
				floor_y = p_floor_ofs.y + r_floor + position.y
				rain_pos.clear()
				for k in 16:
					rain_pos.append({"x": lx + SLOT_X0 + SLOT_DX * k, "y": ceil_y + SLOT_DY, "fired": false})
				bound_r = rx - BOUND_SHRINK
				bound_l = lx + BOUND_SHRINK
				sub = 2
		2, 4:   # find DLL_FuDokugan, then DLL_FuRyukibi (repeated every update until a handle returns)
			link_wait = 0
			var k := 0 if sub == 2 else 1
			var found = find_enemy.call(LINK_NAMES[k], LINK_Y[k], self) if find_enemy.is_valid() else null
			if found == null:
				return
			comp[k] = found   # vt+0x494 stores the handle
			sub += 1
		3, 5:   # the host resolves the handle one Think later; unresolved for 10 updates = no link (Godot resolves at once)
			if sub == 5:
				ryukibi_found = true
			sub += 1
		_:
			pass
	if sub >= 6:
		_go(S_WAIT)
		sub = 0

# ---------------------------------------------------------------- states 1 / 4
func _s_wait() -> void:   # state 1 entry (0x89211e18) + the offline branch of 0x89212c68: the target in the home room -> hold (1.5 s, Hard 1.0) -> state 2
	if not entered:
		souls_active = true
		entered = true
		vel = Vector2.ZERO
		clock = 0.0
	if _room(_tp()) == _room(position):
		hold_next = S_PATROL
		_go(S_HOLD)

func _s_hold(dt: float) -> void:   # state 4: wait +0x4660, then the state in +0x4664
	if not entered:
		entered = true
		clock = 0.0
	clock += dt
	if hold_dur <= clock:
		_go(hold_next)

# ---------------------------------------------------------------- state 2 patrol (0x89212408)
func _s_patrol(dt: float) -> void:
	var sp := _speed()
	if not entered:
		entered = true
		vel.x = dir * sp
		clock = 0.0
	if dir >= 0.0:
		if bound_r < position.x:
			_face(-1.0)
	elif position.x < bound_l:
		_face(1.0)
	vel.x = sp * dir
	if seq_running:
		vel.x = 0.0
	_sched(dt)
	_seq(dt)
	if not hop_active:
		if hop_req:
			hop_timer -= dt
			if hop_timer < 0.0:
				hop_active = true
				hop_count = 0
				hop_timer = HOP_GAP
	elif vel.y > -0.00001 and not airborne:
		vel.y = 0.0
		if hop_count > 1:
			hop_active = false
			hop_req = false
			busy = false
		else:
			hop_timer += dt
			if hop_timer > HOP_GAP:
				hop_count += 1
				vel.y = HOP_VY
				hop_timer -= HOP_GAP
	_rain(dt)

func _eligible() -> Array:   # 0x89213f28: indices of the players whose room equals +0x21f (the home room)
	var out := []
	for i in player_recs.size():
		if player_recs[i].room == home_room:
			out.append(i)
	return out

func _rand10k(n: int) -> int:   # host callback +0x43f4 (0, n x 10000) / 10000
	return rng.randi_range(0, n * 10000 - 1) / 10000

# 0x89212c68 (offline half), state 2: every 1.5 s tick decide between the katana order (all six katanas ready) and the hops; the rain accumulator
func _sched(dt: float) -> void:
	var ticked := false
	if not busy:
		if tick_clock >= TICK_T:
			tick_clock -= TICK_T
			ticked = true
			var all_ready := true
			for i in 6:
				if (souls != 0 or (i != 4 and i != 5)) and (not slots[i].ready or not slots[i].active):
					all_ready = false
			if all_ready:
				busy = _pick_sides()
			else:
				hop_timer = HOP_WAIT
				hop_req = true
				busy = true
		else:
			tick_clock += dt
	if not ticked and not rain_armed and souls >= 2:
		var el := _eligible()
		if not el.is_empty():
			if rain_acc >= RAIN_ACC_T:
				rain_timer = RAIN_DELAY
				rain_armed = true
				rain_acc = 0.0
				rain_pattern = mini(rng.randi_range(0, 39999) / 10000, 3)
			else:
				rain_acc += dt

func _pick_sides() -> bool:   # 0x89213140: per slot a random eligible player; its side (x >= own x) or the facing when the record is gone; then the order pattern
	var el := _eligible()
	if el.is_empty():
		return false
	var n := el.size()
	for i in 6:
		var r := _rand10k(n)
		var idx: int = el[r] if r < n else 0
		var dx := dir
		if idx < player_recs.size():
			dx = player_recs[idx].pos.x - position.x
		seq_dirs[i] = dx >= 0.0
	seq_pattern = mini(rng.randi_range(0, 39999) / 10000, 3)
	seq_pending = true
	seq_timer = SEQ_START
	return true

# 0x892128c8: the order. 1.5 s wait, then one katana per 0.5 s in the pattern's order (go word = 1, side = +-1), 1.0 s after the sixth the busy flag clears
func _seq(dt: float) -> void:
	if not seq_running:
		if not seq_pending:
			return
		seq_timer -= dt
		if seq_timer >= 0.0:
			return
		seq_running = true
		seq_timer = 0.0
		return
	if seq_idx < 6:
		seq_timer += dt
		if seq_timer <= SEQ_STEP:
			return
		seq_timer -= SEQ_STEP
		var k: int = ORDER[seq_pattern * 6 + seq_idx]
		var s = slots[k]
		if s.ready and s.active:
			s.side = 1.0 if seq_dirs[seq_idx] else -1.0
			s.go = true
		seq_idx += 1
		return
	seq_timer += dt
	if seq_timer <= SEQ_TAIL:
		return
	seq_idx = 0
	seq_pending = false
	busy = false
	seq_timer = -1.0
	seq_running = false

# 0x892129f0: the ceiling rain. Armed: 1.5 s, then a 5 s run in which each of the 16 positions drops one shot when the run clock passes its table time
func _rain(dt: float) -> void:
	if not rain_running:
		if rain_armed:
			rain_timer -= dt
			if rain_timer < 0.0:
				rain_timer = 0.0
				rain_running = true
	elif rain_timer >= RAIN_T:
		for p in rain_pos:
			p.fired = false
		rain_running = false
		rain_armed = false
	else:
		rain_timer += dt
		var tab: Array = RAIN_HARD[rain_pattern] if hard else RAIN_NORMAL[rain_pattern]
		for u in mini(16, rain_pos.size()):
			if tab[u] < rain_timer and not rain_pos[u].fired:
				_rain_shot(Vector2(rain_pos[u].x, rain_pos[u].y))
				rain_pos[u].fired = true

# ---------------------------------------------------------------- shots (host shot object unread: the records are logged, none appears)
func _record(type: int, id: int, pos: Vector2, vel_v: Vector2, mode: int, fl: int, slot := -1) -> void:
	shots_requested += 1
	var rec := {"type": type, "id": id, "pos": pos, "vel": vel_v, "mode": mode, "flags": fl, "power": float(atk), "life": 5.0, "face_left": dir < 0.0, "slot": slot}
	shot_log.append(rec)
	if type == 0 and id == 0x59:   # dllshotSoulFumaRyukibi
		shots.append(DllShotFumaSoul.emit(self, rec))
	elif type == 0 and id == 0x58:   # dllshotSoulFumaKyokotsu: mode 1 katana (slot pointer = slots[k]), mode 2 rain drop
		shots.append(DllShotFumaKatana.emit(self, rec))

func _rain_shot(p: Vector2) -> void:   # 0x89212b88: {pos, v 0, type 0, id 0x58, facing = dir < 0, mode 2, power, flags 0x400010a2, depth, life 5}
	_record(0, 0x58, p, Vector2.ZERO, 2, SHOT_FLAGS)

func _slot_make(dt: float) -> void:   # 0x89213d48: a free slot (no katana) counts 3.8 s (Hard 2.8), then makes its katana at body + anchor; not once the object is dead
	if hp <= 0.0:
		return
	var thr := SLOT_T_HARD if hard else SLOT_T
	for k in 6:
		var s = slots[k]
		if not s.active and (souls != 0 or (k != 4 and k != 5)):
			if thr <= s.timer:
				var a: Vector2 = ANCHORS[k]
				s.ax = a.x
				s.ay = a.y
				s.go = false
				s.dying = false
				s.timer = 0.0
				s.active = true
				_record(0, 0x58, position + a, Vector2.ZERO, 1, SHOT_FLAGS, k)   # the spec carries a pointer to the slot record
			else:
				s.timer += dt

# ---------------------------------------------------------------- souls (0x892136c0)
func _souls(dt: float) -> void:
	var anchors := [Vector2(-dir * SOUL_DX, SOUL_DY), Vector2(dir * SOUL_DX, SOUL_DY)]
	if state == S_DYING:
		anchors = [Vector2.ZERO, Vector2.ZERO]
	for i in 2:
		if soul_state[i] == 4:
			soul_pos[i] += ((position + anchors[i]) - soul_pos[i]) * dt * SOUL_FOLLOW
			var d: Vector2 = soul_pos[i] - position - anchors[i]
			if state == S_DYING and absf(d.x) + absf(d.y) < 5.0:
				soul_vis[i] = false
		else:
			soul_pos[i] = position
	if souls_active:
		for i in 2:
			_soul_step(i, dt)
		for i in 2:
			if soul_state[i] == 3:
				soul_state[i] = 4
				souls += 1
				soul_vis[i] = true
				var fp: Vector2 = FLASH_POS[mini(souls, 2)]
				_record(0, 0x59, fp, Vector2.ZERO, 5, 0)   # 0x89214180: arrival flash {pos table, type 0, id 0x59, mode 5}
	_place_souls()

func _soul_step(i: int, dt: float) -> void:
	match soul_state[i]:
		0:
			soul_state[i] = 1
		1:
			if comp_dead[i]:   # the companion (soul 1: Dokugan, soul 2: Ryukibi) died
				soul_state[i] = 2
		2:
			if soul_count[i] < SOUL_PARTICLES:
				soul_spawn[i] += dt
				if soul_spawn[i] > WISP_T:
					soul_spawn[i] -= WISP_T
					var v := Vector2(rng.randf_range(-WISP_R, WISP_R), rng.randf_range(-WISP_R, WISP_R))
					_record(0, 0x59, comp_pos[i] + v, v, 0x24, 0)   # 0x59 wisp at the companion's published position
					soul_count[i] += 1
			soul_clock[i] += dt
			if soul_clock[i] > SOUL_WAIT:
				soul_clock[i] = 0.0
				soul_state[i] = 3

# ---------------------------------------------------------------- death (0x892125c0)
func _dying() -> void:
	if not entered:
		clock = 0.0
		death_count = 0
		souls_active = false
		spr.speed_scale = 0.0   # part 0 anim speed (+0x10) = 0: the frame freezes
		pub_dead = true         # +0x452c
		vel = Vector2.ZERO
		for s in slots:
			s.dying = true      # slot byte +8 = 1: the katanas know their owner is dying
		entered = true
	spr.visible = not spr.visible   # part 0 byte +0x29 toggles every Update: a flicker
	clock += last_dt
	if clock > DEATH_STEP:
		clock -= DEATH_STEP
		death_count += 1
		if death_count < DEATH_N:
			var at := position + Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-64.0, 0.0))
			spawn_effect(BOOM_DIR, BOOM_ANIM, at)
			effects_made += 1
			_sound(SE_DEATH)
		else:
			for o in DEATH_FINAL:
				spawn_effect(BOOM_DIR, BOOM_ANIM, position + o)
				effects_made += 1
			_sound(SE_DEATH)
			spr.visible = false
			soul_vis = [false, false]
			done = true
			removed = true   # the host never removes a set.dat DLL enemy; the DLL hid every part (no box): `removed` is the same on screen (DLC_ENEMIES.md "Removal")

func _sound(id: int) -> void:
	sounds.append(id)
	SePlayer.play(id, position)

func contact_flags() -> int:
	return 0x40000009

func _reset() -> void:
	super._reset()
	sub = 0
	souls = 0
	soul_state = [0, 0]
	soul_clock = [0.0, 0.0]
	soul_spawn = [0.0, 0.0]
	soul_count = [0, 0]
	soul_vis = [false, false]
	souls_active = false
	pub_dead = false
	comp = [null, null]
	comp_dead = [false, false]
	busy = false
	tick_clock = 0.0
	hop_req = false
	hop_active = false
	hop_count = 0
	seq_pending = false
	seq_running = false
	seq_idx = 0
	rain_acc = 0.0
	rain_running = false
	rain_armed = false
	death_count = 0
	shot_log.clear()
	shots_requested = 0
	_reset_slots()
	spr.speed_scale = 1.0
