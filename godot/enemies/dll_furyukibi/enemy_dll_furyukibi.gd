# DLL_FuRyukibi (Extra Stage "The Legend of Fuma", the dragon-head piece of the Ryukotsuki group that hovers in the room above the floor), docs/enemies/DLL_FuRyukibi.md. DLL
# `The_Legend_of_Fuma/dll/enemy/DLL_FuRyukibi.dll` (base 0x89280000, decompile `_scratch/dllpe2/FuRyukibi.c`): factory 0x892913f8 / ctor 0x892914b8 (object 0x45cc bytes, name
# "DLL_FuRyukibi", vtable 0x89281ef0), Load 0x892917a8 (vt+0x8), Init 0x892918e8 (vt+0xc), event 4 0x89291a68 (vt+0x14: the position record), pre-think 0x89291a80 (vt+0x18: the two
# companion records), Update 0x89291ad0 (vt+0x1c), vertex hook 0x89292788 (vt+0x20), state functions 0x89291cf8 (0 init) / inline (1 wait) / 0x892920e0 (2 intro) / inline + 0x89293200
# (3 pick) / 0x892921a0 (4 column drop) / 0x892923f8 (5 turn over) / 0x89292960 (6 wall dash) / 0x89292c18 (7 wall fan) / 0x89292f00 (8 death) / inline (9 hold), periodic shots 0x89294080
# / 0x89294190, fan shot 0x89294348, flash 0x89294298, souls 0x89293a10.
# Fields: +0x44c0 state, +0x44c4 sub, +0x44c8 clock, +0x44cc dir, +0x44d0 entered, +0x44d1 done, +0x44d2 / +0x44d3 hit / death requests, +0x44d4 vertical sign (1.0 = upright),
# +0x44d8 death count, +0x44dc / +0x44e0 saved position, +0x44e4 hover y, +0x44e8 column, +0x44ec column x, +0x44f0 shot clock, +0x44f4 shot clock on, +0x44f5 shots on,
# +0x44f8 / +0x44fc side bounds, +0x4500 side byte, +0x4504 fan counter, +0x4508 repeat counter, +0x450c souls arrived, +0x450d souls active, +0x4510.. soul A (Kyokotsu),
# +0x4530.. soul B (Dokugan), +0x4550 / +0x4554 column bounds, +0x4558 ceiling y, +0x455c floor y, +0x4560 published death byte, +0x4564 / +0x4568 published position,
# +0x456c / +0x4570 companion links, +0x4574.. / +0x4580.. companion records, +0x45a8 hold time, +0x45ac next state.
class_name EnemyDllFuRyukibi extends EnemyDllBase
const S_INIT := 0
const S_WAIT := 1
const S_INTRO := 2
const S_PICK := 3
const S_COLUMN := 4
const S_TURN := 5
const S_DASH := 6
const S_FAN := 7
const S_DYING := 8
const S_HOLD := 9
const DIR_SOUL := "res://assets/enemies_dlc/03/dll_mbossoul/mbossoul"
const SOUL_ANIMS := [2, 1]      # Load: vt+0x388(2, 1, 2) = part 1 (soul A), vt+0x388(1, 1, 2) = part 2 (soul B): mbossoul list 2
const BOOM_DIR := "res://assets/enemies_dlc/03/dll_fumacom/fumacom"
const BOOM_ANIM := "a005"       # the death effect records: fumacom anim 5 "boss bakuhatsu", layer 5, life mode 1 (same record as DLL_FuKyokotsu 0x89216c28)
const HOLD_T := 1.5             # Load: +0x45a8 = 1.5 (Hard 1.0)
const HOLD_T_HARD := 1.0
const PROBE_STEP := 8.0
const HOVER_DY := 100.0         # 0x89281d40: hover y = floor y - 100
const BOUND_IN := 32.0          # 0x89281d84: side bounds = walls -+ 32
const COLUMN_IN := 64.0         # 0x89281ce4: column bounds = walls -+ 64
const COLUMNS := 16.0           # 0x89281e0c = 1/16
const FLY_SPEED := 100.0        # 0x89281d40 / Hard 150 (0x89281d44)
const FLY_SPEED_HARD := 150.0
const DASH_SPEED := 300.0       # 0x89281d98
const INTRO_T := 1.0
const COL_WAIT1 := 1.0
const COL_DROP_T := 0.3         # 0x89281d14
const COL_DROP := 56.0          # 0x89281d70
const COL_WAIT2 := 0.5          # 0x89281d8c
const TURN_DOWN_T := 0.35       # 0x89281d6c
const TURN_SQ_T := 0.4          # 0x89281d74
const TURN_WAIT := 0.5
const TURN_SQ_DY := 48.0        # 0x89281d90
const SIDE_DROP := 48.0         # state 6: 0x89281d90
const FAN_DROP := 24.0          # state 7: 0x89281dbc
const SIDE_T := 0.5
const SIDE_WAIT := 1.0
const FAN_STEP := 0.35          # 0x89281d6c
const FAN_N := 14               # 0xe shot pairs
const FAN_A0 := PI * 0.25       # 0x892b1514 = 1.5708 x 0.5
const FAN_A1 := -PI * 0.25      # 0x892b1518 = 1.5708 x -0.5
const SHOT_T := 2.0             # 0x89281d48: the periodic shot clock
const SHOT_FLAGS := 0x40001042  # the shots' flags (bit 3 clear)
const SOUL_FLAGS := 0x40000042
const SOUL_FOLLOW := 3.0        # 0x89281d00
const SOUL_DX := 32.0           # 0x89281d84 / 0x89281d88
const SOUL_DY := -48.0          # 0x89281cf4
const SOUL_WAIT := [9.0, 4.0]   # 0x89281d3c (soul A), 0x89281d38 (soul B)
const SOUL_PARTICLES := 20
const WISP_T := 0.1             # 0x89281d34
const WISP_R := 16.0            # 0x89281e28 / 0x89281e24: rand(-16, 16) per axis
const WISP_DY := [-32.0, 0.0]   # soul A's wisps are 32 px above the companion point (0x89281d84), soul B's at it
const FLASH_POS := [Vector2.ZERO, Vector2(576, 624), Vector2(576, 656)]   # 0x89281d1c table indexed by the souls arrived (1, 2)
const DEATH_STEP := 0.1
const DEATH_N := 30             # 29 random effects, the 30th tick is the final burst
const DEATH_FINAL := [Vector2(-12, 24), Vector2(-4, 8), Vector2(4, -8), Vector2(12, -24)]   # 0x89281dc4
const SE_DEATH := 0x35          # Function_89296360: sound record {0x35, x, y}
const LINK_NAMES := ["DLL_FuKyokotsu", "DLL_FuDokugan"]   # 0x89281ebc / 0x89281ecc
const LINK_PT := [Vector2(3872.0, 1248.0), Vector2(416.0, 1624.0)]   # DAT_892b114c / DAT_892b1154: the find points = the set.dat positions

var sub := 0                 # +0x44c4
var hold_dur := HOLD_T       # +0x45a8
var hold_next := S_INTRO     # +0x45ac
var vert := 1.0              # +0x44d4: 1 = upright, -1 = turned over (part flip bit 0)
var vflip := false           # part flip bit 0 (set while vert <= 0)
var home_room := 0           # +0x21f
var bound_l := 0.0           # +0x44f8 (left wall + 32)
var bound_r := 0.0           # +0x44fc (right wall - 32)
var col_l := 0.0             # +0x4550 (left wall + 64)
var col_r := 0.0             # +0x4554 (right wall - 64)
var ceil_y := 0.0            # +0x4558
var floor_y := 0.0           # +0x455c
var base_y := 0.0            # +0x44e4: hover y (floor y - 100)
var col := 0                 # +0x44e8: the last column
var col_x := 0.0             # +0x44ec
var save_pos := Vector2.ZERO # +0x44dc / +0x44e0
var side := false            # +0x4500: 0 = the right wall is the nearer one (fly there, dash left)
var fan_n := 0               # +0x4504
var repeat := 0              # +0x4508
var shot_clk_on := false     # +0x44f4
var shots_on := false        # +0x44f5
var shot_clk := 0.0          # +0x44f0
var find_enemy: Callable = Callable()   # host +0x4474 = 0x8225aba0
var comp: Array = [null, null]          # +0x456c / +0x4570: the linked companions (DLL_FuKyokotsu, DLL_FuDokugan)
var comp_dead := [false, false]         # +0x4574 / +0x4580: first byte of the companion's published record
var comp_pos := [Vector2.ZERO, Vector2.ZERO]   # +0x4578.. / +0x4584..
var link_wait := 0           # +0x458c counter
var dokugan_found := false   # +0x4561 (set when the second link resolved; the DLL never reads it back)
var death_count := 0         # +0x44d8
var souls := 0               # +0x450c: souls arrived
var souls_active := false    # +0x450d
var soul_state := [0, 0]     # +0x4510 / +0x4530
var soul_clock := [0.0, 0.0] # +0x4514 / +0x4534
var soul_spawn := [0.0, 0.0] # +0x4528 / +0x4548
var soul_count := [0, 0]     # +0x452c / +0x454c
var soul_pos := [Vector2.ZERO, Vector2.ZERO]   # +0x4518 / +0x451c, +0x4538 / +0x453c: absolute
var soul_sprite: Array = [null, null]          # part records 1 / 2 (mbossoul anims 2 / 1)
var soul_vis := [false, false]                 # part records +0xad / +0x131
var part_b := false          # part B (+0x2c8 static piece 0 = frame 9 of list 0, the anim 3 picture): shown from the turn-over entry to sub 5 (+0x29)
var part_b_spr: Sprite2D = null
var crop_g := 1.0            # vertex hook 0x89292788 factor on part B while its record byte +0x1f is set (subs 1..3): 1 - u (sub 1), 0 (sub 2), u (sub 3)
var part0_clear := false     # part 0 record +0x0c (colour) = 0 at the turn-over entry, 0xffffffff at sub 5: part 0 is not seen, only its box
var part_b_flag := false     # part B record byte +0x1f (host meaning unread)
var scale_x := 1.0           # part record +0x38 (x scale): state 5 never writes it (the vertex hook works on part B only)
var shots_requested := 0
var shot_log: Array = []     # {type, id, pos, vel, mode, flags, power, life, face_left}
var spawn_shot: Callable = Callable()   # stage: adds a shot node to the stage and the damage list (StageObjects wires it)
var shots: Array = []            # shot nodes spawned (id 0x59 = DllShotFumaSoul)
var pub_dead := false        # +0x4560
var pub_pos := Vector2.ZERO  # +0x4564 / +0x4568
var last_dt := 0.0
var sounds: Array = []       # SE ids pushed (test hook)
var effects_made := 0        # effect records pushed (test hook)

func _init() -> void:
	part_layer = 3; part_depth = 10000.0   # Init: depth u16 +0x43fe x 0.002 + 10000 (0x892b14e8) on part 0; other parts 25000 (0x892b150c)
	dying_state = S_DYING
	wake_from = -1           # the damaged-alive flag (+0x44d2) is cleared every Update and never read

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	_make_souls()

func _make_souls() -> void:
	var sfr := OpdLoader.load_object(DIR_SOUL)
	for i in 2:
		var s := StepSprite.new()
		s.sprite_frames = sfr
		s.material = OpdLoader.make_material(DIR_SOUL)
		s.centered = false
		s.z_as_relative = false   # soul part records 1 / 2: Load creates them with the record defaults layer 3, depth 25000 (Init writes the depth for part 0 only): effect band, in front of part 0 (layer 3, depth 10000)
		s.z_index = DrawOrder.layer_depth(3, 25000.0)
		s.visible = false
		add_child(s)
		var n := "a%03d" % int(SOUL_ANIMS[i])
		sfr.set_animation_loop(n, true)
		s.play(n)
		s.frame_changed.connect(_place_souls)
		soul_sprite[i] = s

func _place_souls() -> void:   # part 1 / 2 draw offset (+0xc4 / +0x148) = the soul position - the body position; soul A mirrors with the body (flip 2 when dir >= 0), soul B opposite
	for i in 2:
		var s: AnimatedSprite2D = soul_sprite[i]
		if s == null or s.sprite_frames == null:
			continue
		var o: Vector2 = s.sprite_frames.get_meta("offsets")[s.animation][s.frame]
		var mirrored := (dir > 0.0) if i == 0 else (dir < 0.0)
		SpriteFlip.place(s, o + (soul_pos[i] - position), mirrored, 0.0)
		s.visible = soul_vis[i]

# Part 0: flip bit 1 (mirrored when dir >= 0, art faces left) via the base, flip bit 0 = turned over (vertical flip about the object point, INFERRED from the sign +0x44d4
# that also mirrors the shot spawn y), and the turn-over scale (y = part record +0x3c, x = the vertex hook) about the object point.
func _place_sprite() -> void:
	super()
	if spr.sprite_frames != null and sf.get_meta("offsets").has(spr.animation) and spr.frame < sf.get_meta("offsets")[spr.animation].size():
		var o: Vector2 = sf.get_meta("offsets")[spr.animation][spr.frame]
		var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
		var h := float(tex.get_height()) if tex else 0.0
		spr.flip_v = vflip
		if vflip:
			spr.position.y = -(o.y + origin_shift.y + h) * scale_y
		spr.scale.x = scale_x
		spr.position.x *= scale_x
	spr.self_modulate.a = 0.0 if part0_clear else 1.0
	_place_part_b()
	_place_souls()

# Part B (wrapper draw 0x82253d50, static list +0xf8, drawn before part 0 at the same depth): frame 9 with part 0's flip (facing function 0x89293940 copies it).
# While its record byte +0x1f is set the wrapper builds its packet and hands the 4 vertices to the DLL hook vt+0x20 = 0x89292788, which (state 5, piece 0 only)
# multiplies every vertex y (y-up packet space about the object point) and the v of the far edge by g: the quad keeps the top g of the shown picture
# (flipped or not), drawn from top x g to bottom x g; g = 0 collapses it. x is untouched.
func _place_part_b() -> void:
	if part_b_spr == null:
		if spr.sprite_frames == null or not spr.sprite_frames.has_animation(&"a003"):
			return
		part_b_spr = Sprite2D.new()
		part_b_spr.texture = spr.sprite_frames.get_frame_texture(&"a003", 0)
		part_b_spr.material = spr.material
		part_b_spr.centered = false
		part_b_spr.region_enabled = true
		part_b_spr.z_index = spr.z_index
		part_b_spr.z_as_relative = spr.z_as_relative
		add_child(part_b_spr)
		move_child(part_b_spr, spr.get_index())   # submitted before part 0 (equal depth: part 0 on top)
	part_b_spr.visible = part_b and crop_g > 0.0 and not done
	if not part_b_spr.visible or part_b_spr.texture == null:
		return
	var w := float(part_b_spr.texture.get_width())
	var h := float(part_b_spr.texture.get_height())
	var o: Vector2 = sf.get_meta("offsets")[&"a003"][0] if sf.get_meta("offsets").has(&"a003") else Vector2(-32, -48)
	var x0 := o.x + origin_shift.x
	var y0 := o.y + origin_shift.y
	var mirrored := dir > 0.0
	if mirrored:
		x0 = -(x0 + w)
	if vflip:
		y0 = -(y0 + h)
	part_b_spr.flip_h = mirrored
	part_b_spr.flip_v = vflip
	var gh := h * crop_g
	part_b_spr.region_rect = Rect2(0.0, h - gh if vflip else 0.0, w, gh)   # the shown top g of the picture (a flipped picture shows its bottom texture rows on top)
	part_b_spr.position = Vector2(x0, y0 * crop_g)

func _face(d: float) -> void:   # 0x89293940: d >= 0 -> dir +1, part 0 flip 2 (3 when turned over), soul A flip 2 / soul B 0; else dir -1, flip 0 (1), soul A 0 / soul B 2
	dir = 1.0 if d >= 0.0 else -1.0
	facing = int(dir)
	vflip = vert <= 0.0

func _init_state() -> void:   # Load 0x892917a8 + Init 0x892918e8: part 0 anim 3 looped (list 0), soul parts hidden, part B hidden, vt+0x28c never called (gravity stays on, no lists, so nothing falls), facing from the set.dat flip
	flags = 0x40000009
	_anim(3, 1.0)
	spr.visible = true
	set_gravity(false)
	hold_dur = HOLD_T_HARD if hard else HOLD_T
	_face(1.0 if facing >= 0 else -1.0)

func _speed() -> float:
	return FLY_SPEED_HARD if hard else FLY_SPEED

# vt+0x18 pre-think 0x89291a80: the words of a linked companion's published record -> +0x4574.. / +0x4580.. (word 0 nonzero = the companion has died; words 1 / 2 = its position).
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
	if not done or state == S_DYING:   # Update 0x89291ad0 runs the periodic shots and the souls after the state function (also in the update that finishes the death)
		_periodic(dt)
		_souls(dt)
	_place_sprite()

func _physics_process(dt: float) -> void:
	pub_pos = position   # event 4 0x89291a68: the position record +0x4564 / +0x4568
	super(dt)

func _run(dt: float) -> void:
	_sync_in()   # the probe slots are filled before the DLL Update (wrapper Think 0x82252e88)
	match state:
		S_INIT: _s_init()
		S_WAIT:
			if not entered:
				souls_active = true
				entered = true
			_pick()
		S_INTRO: _s_intro(dt)
		S_PICK:
			if not entered:
				_anim(5, 1.0)   # part 0 anim 5 (open / close) unless already
				vel = Vector2.ZERO
				shot_clk_on = true
				shots_on = true
				entered = true
			_pick()
		S_COLUMN: _s_column(dt)
		S_TURN: _s_turn(dt)
		S_DASH: _s_dash(dt, false)
		S_FAN: _s_dash(dt, true)
		S_HOLD: _s_hold(dt)

func _go(s: int) -> void:
	state = s
	entered = false

# ---------------------------------------------------------------- state 0 (0x89291cf8)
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
			p_wall_l_ofs = Vector2(-8.0, 0.0)
			p_wall_r_ofs = Vector2(8.0, 0.0)
			p_ceil_ofs = Vector2(0.0, -8.0)
			p_floor_ofs = Vector2(0.0, 8.0)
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
				floor_y = p_floor_ofs.y + r_floor + position.y
				ceil_y = p_ceil_ofs.y + r_ceil + position.y
				base_y = floor_y - HOVER_DY
				bound_r = rx - BOUND_IN
				bound_l = lx + BOUND_IN
				col_r = rx - COLUMN_IN
				col_l = lx + COLUMN_IN
				sub = 2
		2, 4:   # find DLL_FuKyokotsu, then DLL_FuDokugan (repeated every update until a handle returns)
			link_wait = 0
			var k := 0 if sub == 2 else 1
			var found = find_enemy.call(LINK_NAMES[k], LINK_PT[k], self) if find_enemy.is_valid() else null
			if found == null:
				return
			comp[k] = found   # vt+0x494 stores the handle
			sub += 1
		3, 5:   # the host resolves the handle one Think later; unresolved for 10 updates = no link (Godot resolves at once)
			if sub == 5:
				dokugan_found = true
			sub += 1
		_:
			pass
	if sub >= 6:
		_go(S_WAIT)
		sub = 0

# ---------------------------------------------------------------- the pick (0x89293200, offline half) and the hold (state 9)
func _hold(next_state: int) -> void:   # +0x45ac = next, +0x44d0 = 0, state 9 (hold time +0x45a8)
	hold_next = next_state
	entered = false
	state = S_HOLD

func _s_hold(dt: float) -> void:
	if not entered:
		entered = true
		clock = 0.0
	clock += dt
	if hold_dur <= clock:
		entered = false
		state = hold_next

func _column_pick() -> void:   # rand(0, 150000) / 10000, +1 when >= the last column: 16 columns (0 .. 15)
	var c := rng.randi_range(0, 149999) / 10000
	if col <= c:
		c += 1
	col = c

func _nearer_side() -> void:   # byte +0x4500 = 0 when the right bound is at least as near as the left one
	side = absf(bound_r - position.x) > absf(bound_l - position.x)

func _pick() -> void:
	if state == S_WAIT:
		if _room(_tp()) == _room(position):   # +0x220 == +0x221
			_hold(S_INTRO)
		return
	if state != S_PICK:
		return
	match mini(souls, 3):
		0:
			if rng.randi_range(0, 999999) < 700000:
				_column_pick()
				_hold(S_COLUMN)
			else:
				_nearer_side()
				_hold(S_FAN)
		1:
			var m := 1000000
			if repeat < 3:
				m = 800000
			else:
				repeat = 3
			var r := rng.randi_range(0, m - 1)
			if r < 400000:
				_column_pick()
				_hold(S_COLUMN)
				repeat += 1
			elif r >= 650000:
				if r >= 900000:
					_hold(S_TURN)
					repeat = 0
				else:
					_nearer_side()
					_hold(S_DASH)
					repeat += 1
			else:
				_nearer_side()
				_hold(S_FAN)
		2:
			if vert > 0.0:   # upright: turn over first
				_hold(S_TURN)
				return
			var r2 := rng.randi_range(0, 999999)
			if r2 < 400000:
				_column_pick()
				_hold(S_COLUMN)
			elif r2 >= 700000:
				_nearer_side()
				_hold(S_DASH)
			else:
				_nearer_side()
				_hold(S_FAN)
		_:
			pass

# ---------------------------------------------------------------- state 2 intro (0x892920e0): 1 s linear ease of y from the current y to the hover y
func _s_intro(dt: float) -> void:
	if not entered:
		clock = 0.0
		souls_active = true
		sub = 0
		entered = true
		save_pos = position
	if sub == 0:
		clock += dt
		var y: float
		if 1.0 <= clock:
			y = base_y
			sub = 1
			clock = 0.0
		else:
			var t := clampf(clock, 0.0, 1.0)
			y = (1.0 - t) * save_pos.y + base_y * t
		position.y = y
	elif sub == 1:
		_go(S_PICK)

# ---------------------------------------------------------------- state 4 column drop (0x892921a0)
func _s_column(dt: float) -> void:
	if not entered:
		var sp := _speed()
		col_x = (col_r - col_l) * (1.0 / COLUMNS) * float(col) + col_l
		clock = 0.0
		sub = 0
		_face(col_x - position.x)
		vel = Vector2(dir * sp, 0.0)
		entered = true
	match sub:
		0:
			if 0.0 < (col_x - (dt * vel.x + position.x)) * dir:
				return
			position.x = col_x
			sub = 1
			vel.x = 0.0
			clock = 0.0
		1:
			clock += dt
			if clock < COL_WAIT1:
				return
			sub = 2
			clock = 0.0
		2:
			clock += dt
			if clock < COL_DROP_T:
				position.y = clampf(clock * (1.0 / 0.3) , 0.0, 1.0) * COL_DROP + base_y
			else:
				position.y = base_y + COL_DROP
				sub = 3
				clock = 0.0
		3:
			clock += dt
			if clock < COL_WAIT2:
				return
			sub = 4
			clock = 0.0
		4:
			clock += dt
			if clock < COL_DROP_T:
				position.y = (1.0 - clampf(clock * (1.0 / 0.3), 0.0, 1.0)) * COL_DROP + base_y
			else:
				position.y = base_y
				sub = 5
				clock = 0.0
		5:
			_go(S_PICK)

# ---------------------------------------------------------------- state 5 turn over (0x892923f8 + vertex hook 0x89292788)
func _steps(t: float) -> float:   # u = trunc(clamp(t x 2.5) x 10) x 0.1: the squash advances in ten steps over 0.4 s
	return float(int(clampf(t * 2.5, 0.0, 1.0) * 10.0)) * 0.1

func _s_turn(dt: float) -> void:
	if not entered:
		clock = 0.0
		sub = 0
		shots_on = false
		_anim(3, 1.0)
		part_b = true
		part0_clear = true   # part 0 record +0x0c = 0
		crop_g = 1.0
		vel = Vector2.ZERO
		entered = true
	match sub:
		0:
			clock += dt
			if TURN_DOWN_T <= clock:
				position.y = base_y + COL_DROP
				clock = 0.0
				sub = 1
				save_pos = position
				part_b_flag = true
				return
			position.y = clampf(clock * (1.0 / 0.35), 0.0, 1.0) * COL_DROP + base_y
		1:
			clock += dt
			if clock < TURN_SQ_T:
				var u := _steps(clock)
				position.y = u * TURN_SQ_DY + save_pos.y
				scale_y = 1.0 - u
				crop_g = 1.0 - u
				return
			sub = 2
			position.y = save_pos.y + TURN_SQ_DY
			scale_y = 0.0
			crop_g = 0.0
			clock = 0.0
			spr.visible = false
		2:
			clock += dt
			if clock < TURN_WAIT:
				return
			vert = -1.0 if vert > 0.0 else 1.0
			_face(dir)
			clock = 0.0
			spr.visible = true
			sub = 3
		3:
			clock += dt
			if clock < TURN_SQ_T:
				var u2 := _steps(clock)
				position.y = (1.0 - u2) * TURN_SQ_DY + save_pos.y
				scale_y = u2
				crop_g = u2
				return
			sub = 4
			scale_y = 1.0
			crop_g = 1.0
			clock = 0.0
			position.y = save_pos.y
			part_b_flag = false
		4:
			clock += dt
			if clock < TURN_DOWN_T:
				position.y = (1.0 - clampf(clock * (1.0 / 0.35), 0.0, 1.0)) * COL_DROP + base_y
				return
			position.y = base_y
			clock = 0.0
			sub = 5
		5:
			part_b = false
			part0_clear = false   # +0x0c = 0xffffffff
			_go(S_PICK)

# ---------------------------------------------------------------- states 6 / 7: fly to a side bound, drop, then dash across (6) or fire a fan (7)
func _s_dash(dt: float, fan: bool) -> void:
	var drop := FAN_DROP if fan else SIDE_DROP
	if not entered:
		var sp := _speed()
		clock = 0.0
		_face(1.0 if side else -1.0)   # byte 0 -> faces left and flies right (v.x = -dir x speed)
		vel.y = 0.0
		shots_on = false
		vel.x = -(dir * sp)
		_anim(3, 1.0)
		sub = 0
		entered = true
	match sub:
		0:
			var tgt := bound_l if side else bound_r
			if (tgt - (dt * vel.x + position.x)) * dir < 0.0:
				return
			sub = 1
			vel.x = 0.0
			position.x = tgt
			clock = 0.0
		1:
			clock += dt
			if clock < SIDE_T:
				position.y = clampf(clock * 2.0, 0.0, 1.0) * drop + base_y
				return
			sub = 2
			position.y = base_y + drop
			clock = 0.0
		2:
			clock += dt
			if clock < 1.0:
				return
			if fan:
				vel.x = 0.0
				sub = 3
				clock = 0.0
				fan_n = 0
				_anim(4, 1.0)   # open
			else:
				sub = 3
				vel.x = dir * DASH_SPEED
				clock = 0.0
		3:
			if fan:
				clock += dt
				if clock > FAN_STEP:
					clock -= FAN_STEP
					_fan_shot(fan_n)
					fan_n += 1
				if fan_n < FAN_N:
					return
				clock = 0.0
				fan_n = 0
				sub = 4
				_anim(3, 1.0)
			else:
				var tgt2 := bound_r if side else bound_l
				if 0.0 <= (tgt2 - (dt * vel.x + position.x)) * dir:
					return
				sub = 4
				vel.x = 0.0
				position.x = tgt2
				clock = 0.0
		4:
			clock += dt
			if clock < 1.0:
				return
			sub = 5
			clock = 0.0
		5:
			clock += dt
			if clock < 1.0:
				position.y = (1.0 - clampf(clock, 0.0, 1.0)) * drop + base_y
				return
			position.y = base_y
			sub = 6
			clock = 0.0
		6:
			_go(S_PICK)

# ---------------------------------------------------------------- shots (host shot object unread: the records are logged, none appears)
func _record(type: int, id: int, pos: Vector2, vel_v: Vector2, mode: int, fl: int) -> void:
	shots_requested += 1
	var rec := {"type": type, "id": id, "pos": pos, "vel": vel_v, "mode": mode, "flags": fl, "power": float(atk), "life": 5.0, "face_left": dir < 0.0}
	shot_log.append(rec)
	if type == 0 and id == 0x59:   # dllshotSoulFumaRyukibi (docs/enemies/DLL_FuRyukibi.md "Shots")
		shots.append(DllShotFumaSoul.emit(self, rec))

func _periodic(dt: float) -> void:   # Update: +0x44f4 runs a 2 s clock; at each period with +0x44f5 on the two shot records 0x89294080 / 0x89294190
	if not shot_clk_on:
		return
	shot_clk += dt
	if shot_clk > SHOT_T:
		shot_clk -= SHOT_T
		if shots_on:
			var m1 := 0x111 if vert > 0.0 else 0x11
			if souls == 2:
				m1 |= 0x200
			_record(0, 0x59, position + Vector2(0.0, vert * 36.0), Vector2(dir, 0.0), m1, SHOT_FLAGS)
			var m2 := 0x121 if vert < 0.0 else 0x21
			_record(0, 0x59, position + Vector2(dir * 8.0, -vert * 32.0), Vector2(dir, 0.0), m2, SHOT_FLAGS)

func _fan_shot(k: int) -> void:   # 0x89294348: two records, angle pi/4 - k pi/24, direction (dir cos, +-vert sin), mode 6
	var a := (FAN_A1 - FAN_A0) / 12.0 * float(k) + FAN_A0
	var vx := dir * cos(a)
	var vy := vert * sin(a)
	_record(0, 0x59, position + Vector2(0.0, vert * 36.0), Vector2(vx, vy), 6, SHOT_FLAGS)
	_record(0, 0x59, position + Vector2(0.0, -vert * 32.0), Vector2(vx, -vy), 6, SHOT_FLAGS)

# ---------------------------------------------------------------- souls (0x89293a10)
func _souls(dt: float) -> void:
	var anchors := [Vector2(dir * SOUL_DX, SOUL_DY), Vector2(-dir * SOUL_DX, SOUL_DY)]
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
				_record(0, 0x59, FLASH_POS[mini(souls, 2)], Vector2.ZERO, 5, SOUL_FLAGS)   # 0x89294298: arrival flash {pos table, type 0, id 0x59, mode 5}
	_place_souls()

func _soul_step(i: int, dt: float) -> void:
	match soul_state[i]:
		0:
			soul_state[i] = 1
		1:
			if comp_dead[i]:   # the companion (soul A: DLL_FuKyokotsu, soul B: DLL_FuDokugan) died
				soul_state[i] = 2
		2:
			if soul_count[i] < SOUL_PARTICLES:
				soul_spawn[i] += dt
				if soul_spawn[i] > WISP_T:
					soul_spawn[i] -= WISP_T
					var v := Vector2(rng.randf_range(-WISP_R, WISP_R), rng.randf_range(-WISP_R, WISP_R))
					_record(0, 0x59, comp_pos[i] + v + Vector2(0.0, WISP_DY[i]), v, 4, SOUL_FLAGS)   # wisp at the companion's published position
					soul_count[i] += 1
			soul_clock[i] += dt
			if soul_clock[i] > SOUL_WAIT[i]:
				soul_clock[i] = 0.0
				soul_state[i] = 3

# ---------------------------------------------------------------- death (0x89292f00)
func _dying() -> void:
	if not entered:
		clock = 0.0
		death_count = 0
		souls_active = false
		spr.speed_scale = 0.0   # part 0 anim speed (+0x10) = 0: the frame freezes
		pub_dead = true         # +0x4560
		vel = Vector2.ZERO
		shots_on = false
		entered = true
	spr.visible = not spr.visible   # part 0 byte +0x29 toggles every Update: a flicker
	clock += last_dt
	if clock > DEATH_STEP:
		clock -= DEATH_STEP
		death_count += 1
		if death_count < DEATH_N:
			var at := position + Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-32.0, 32.0))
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
			part_b = false
			done = true
			removed = true   # INFERRED: the DLL never requests removal (vt+0x29c); the dead, hidden object is dropped here

func _sound(id: int) -> void:
	sounds.append(id)
	SePlayer.play(id, position)

func boxes() -> Array:   # host registration 0x82256b88, list +0x108 branch (Load sets the custom region record: +0x4418 = 1, part 0): box 0 of the current frame through 0x8225d078 -> 0x823d3700:
	# the frame box (sprite draw offset added, frame pivot subtracted), flipped by the part flip bits (bit 0 = about the object point for a pivot (0, 0) OPD: top = -(top + h)), then SCALED
	# about the part point by the part scale (x: record +0x38 stays 1, the squash widens only through the vertex hook; y: record +0x3c = scale_y), then moved by the part point.
	var bs := super()
	var out := []
	for r in bs:
		var top: float = r.position.y - position.y
		var h: float = r.size.y
		if vflip:
			top = -(top + h)
		out.append(Rect2(r.position.x, position.y + top * scale_y, r.size.x, h * scale_y))
	return out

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
	vert = 1.0
	vflip = false
	scale_x = 1.0
	scale_y = 1.0
	crop_g = 1.0
	part0_clear = false
	part_b = false
	part_b_flag = false
	repeat = 0
	col = 0
	shot_clk_on = false
	shots_on = false
	shot_clk = 0.0
	death_count = 0
	shot_log.clear()
	shots_requested = 0
	spr.speed_scale = 1.0
