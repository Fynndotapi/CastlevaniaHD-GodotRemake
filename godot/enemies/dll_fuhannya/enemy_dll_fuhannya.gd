# DLL_FuHannya (Extra Stage "The Legend of Fuma" flying head), docs/enemies/DLL_FuHannya.md. Class code = the DLC DLL (_scratch/dllpe2, tools/dll_params.mjs): base 0x89000000,
# factory 0x890113f8 (name "DLL_FuHannya", vtable 0x89001d78), Load 0x89011598 (vt+0x8), Init 0x89011640 (vt+0xc), param 0x89011590 (vt+0x10), Think 0x890116e0 (vt+0x1c) with
# the state functions 0x890117d8 (1 patrol) / 0x890119f8 (2 step up / down) / 0x89011b70 (3 dive), death 0x89011df0 (4), damaged-alive 0x89011fa8, death flag 0x89011fb8, column test
# 0x89011f38, room probe at a vertical offset 0x89011fc8. Fields: +0x44c0 state, +0x44c4 sub-state, +0x44c8 clock, +0x44cc dir, +0x44d0 entered, +0x44d1 done, +0x44d2 hit flag,
# +0x44d3 death flag, +0x44d4 toggle (0 = home level y0, 1 = level y1), +0x44d8 y0, +0x44dc y1, +0x44e0 set.dat param (tiles), +0x44e4 trigger mode, +0x44e5 trigger latch, +0x44e6 pause flag.
# The head patrols sideways at 120 px/s (Hard 160) inside its room, turns (param 0) or steps down / up param x 16 px (param != 0) at a room edge, and dives to the player's height when
# the player is in its column (|dx| < 64) and then rushes sideways toward it for 1.5 s. Anims (p_hannya.opd): 0 "head left", 1 "head right" (the only one played); art faces left.
class_name EnemyDllFuHannya extends EnemyDllBase
func _init() -> void:
	part_layer = 5; part_depth = 25000.0   # Init 0x89011640 (listing; not in the decompile): record +0x18 = 5, palette +0x5c = +0x222, depth u16 +0x43fe x 0.001 x k + 25000 (0x8903144c)
const S_NEW := 0
const S_PATROL := 1
const S_STEP := 2
const S_DIVE := 3
const S_DYING := 4
const SPEED := 120.0          # 0x89001cd4; Hard 160 (0x89001cd8)
const SPEED_HARD := 160.0
const AHEAD := 64.0           # 0x89001cec: room probe ahead of the head (patrol, rush) and the column half width
const COLUMN_DY := 512.0      # 0x89001ce8: column test |dy| below this
const PAUSE := 1.5            # 0x89001cdc: rush time and the pause after a dive
const PROBE_Y := 48.0         # 0x89001cf0: vertical room probe distance
const TILE := 16.0            # 0x89001d04: set.dat param x 16 px
const FUMA_FX_DIR := "res://assets/enemies_dlc/03/dll_fumacom/fumacom"
const FUMA_FX_ANIM := "a005"       # fumacom anim 5 "boss bakuhatsu" (death effect record: sprite list 1, anim id 5, life mode 1 = the anim length)
const ANIM := 1               # Load: vt+0x388(1, 1, 0) = anim 1, looped, own OPD

var sub := 0                    # +0x44c4
var toggle := false             # +0x44d4
var y0 := 0.0                   # +0x44d8
var y1 := 0.0                   # +0x44dc
var mode_b := false             # +0x44e4: trigger = the player enters the column and leaves it again
var latch := false              # +0x44e5
var pause := false              # +0x44e6

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

func _init_state() -> void:   # Init 0x89011640: dir from the facing vector, flip, part layer / depth; anim 1 from Load
	_face_dir(1.0 if facing >= 0 else -1.0)
	flags = 0x40000009   # vt+0x220 default (the DLL never sets +0x1dc)
	dying_state = S_DYING
	wake_from = -1   # the damaged-alive flag has no effect in this class
	_anim(ANIM, 1.0)

func _run(dt: float) -> void:   # Think 0x890116e0 (the base handles done / death flag / hit flag)
	match state:
		S_NEW:
			state = S_PATROL
			entered = false
			y0 = position.y
			y1 = float(param) * TILE + position.y
		S_PATROL: _patrol(dt)
		S_STEP: _step(dt)
		S_DIVE: _dive(dt)

func _column() -> bool:   # 0x89011f38: same room as the target, |dx| < 64, |dy| < 512
	var tp := _tp()
	return _room(position) == _room(tp) and absf(tp.x - position.x) < AHEAD and absf(tp.y - position.y) < COLUMN_DY

func _ahead_ok() -> bool:   # room 64 px ahead = the room of the head
	return _room(Vector2(position.x + dir * AHEAD, position.y)) == _room(position)

func _room_dy(sgn: float) -> int:   # 0x89011fc8: room at (x, y + sign x 48)
	return _room(Vector2(position.x, position.y + (-1.0 if sgn < 0.0 else 1.0) * PROBE_Y))

func _patrol(dt: float) -> void:   # 0x890117d8
	var s := _speed()
	if not entered:
		vel = Vector2(dir * s, 0.0)
		clock = 0.0
		mode_b = rng.randi_range(0, 99999) >= 50000   # callback (0, 100000) < 50000 -> mode A
		latch = false
		entered = true
	if _ahead_ok():
		if pause:
			if clock >= PAUSE:
				pause = false
			else:
				clock += dt
				return
		if not mode_b:
			if not _column():
				return
		elif not latch:
			if _column():
				latch = true
			return
		elif _column():
			return
		_enter(S_DIVE)
	else:
		if param == 0:   # turn around
			_face_dir(-1.0 if dir >= 0.0 else 1.0)
			vel.x = s * dir
			return
		_enter(S_STEP)

func _step(dt: float) -> void:   # 0x890119f8
	var s := _speed()
	var up_sign := 1.0   # f1 of the 0x89011fc8 call in the up branch is a register left over from the entry code: dt (> 0) on later frames
	if not entered:
		if dir >= 0.0:
			up_sign = -1.0   # f1 = -1.0 loaded by the left-turn branch (0x89011a60) on the entry frame
			_face_dir(-1.0)
		else:
			_face_dir(1.0)
		vel.x = 0.0
		toggle = not toggle
		vel.y = s if toggle else -s
		clock = 0.0
		entered = true
	if not toggle:   # up toward y0
		var rem := y0 - (vel.y * dt + position.y)
		if rem < 0.0 and _room_dy(up_sign) == _room(position):
			return
		position.y = y0
	else:            # down toward y1
		var rem := y1 - (vel.y * dt + position.y)
		if rem > 0.0 and _room_dy(1.0) == _room(position):
			return
		position.y = y1
	entered = false
	vel.y = 0.0
	state = S_PATROL

func _dive(dt: float) -> void:   # 0x89011b70
	var s := _speed()
	var tp := _tp()
	if not entered:
		vel.x = 0.0
		vel.y = s if tp.y - position.y >= 0.0 else -s
		clock = 0.0
		sub = 0
		entered = true
		return
	match sub:
		0:   # fall / rise to the player's height
			var rem := tp.y - (vel.y * dt + position.y)
			if vel.y * rem > 0.0 and _room_dy(rem) == _room(position):
				return
			_face_dir(1.0 if tp.x - position.x >= 0.0 else -1.0)
			vel = Vector2(dir * s, 0.0)
			clock = 0.0
			sub = 1
		1:   # rush toward the player for 1.5 s
			var before := clock
			clock += dt
			if before + dt < PAUSE and _ahead_ok():
				return
			vel.x = 0.0
			var home := y1 if toggle else y0
			vel.y = s if home - position.y >= 0.0 else -s
			sub = 2
		2:   # back to the home level
			var home := y1 if toggle else y0
			if (home - (vel.y * dt + position.y)) * vel.y > 0.0:
				return
			vel.y = 0.0
			position.y = home
			pause = true
			state = S_PATROL
			entered = false

func _dying() -> void:   # 0x89011df0 (first call; later calls only mark done, as the DLL):
	if entered:
		done = true
		return
	#  stop, hide the head, drop flag 0, spawn the effect record (fumacom anim 5 at the head), done
	vel = Vector2.ZERO
	clock = 0.0
	spr.visible = false
	_spawn_fx()
	entered = true
	done = true
	removed = true   # INFERRED: the DLL never requests removal (vt+0x29c); the dead, hidden object is dropped here

func _spawn_fx() -> void:   # effect record {sprite list 1, anim 5, layer 5, life mode 1}, a stage effect that outlives the enemy
	var host := get_parent()
	if host == null:
		return
	var e := AnimatedSprite2D.new()
	var fsf := OpdLoader.load_object(FUMA_FX_DIR)
	fsf.set_animation_loop(FUMA_FX_ANIM, false)
	e.sprite_frames = fsf
	e.material = OpdLoader.make_material(FUMA_FX_DIR)
	e.centered = false
	e.position = position
	e.z_index = DrawOrder.EFFECT
	host.add_child(e)
	e.frame_changed.connect(func() -> void: e.offset = fsf.get_meta("offsets")[e.animation][e.frame])
	e.animation_finished.connect(e.queue_free)
	e.play(FUMA_FX_ANIM)
	e.offset = fsf.get_meta("offsets")[FUMA_FX_ANIM][0]


func _reset() -> void:
	super._reset()
	toggle = false
	pause = false
	sub = 0
