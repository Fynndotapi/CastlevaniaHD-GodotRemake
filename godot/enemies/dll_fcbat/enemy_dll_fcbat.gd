# DLL_FCbat (Extra Stage "Origins" bat), docs/enemies/DLL_FCbat.md. Class code = the DLC DLL (_scratch/dllpe, tools/dll_params.mjs): factory 0x883113f0, ctor
# 0x883123f8, Load 0x883115a0 (vt+0x8), Init 0x883116a0 (vt+0xc), Think 0x883117e8 (vt+0x1c) + state functions 0x883118e8 / 0x883119c8 / 0x88311dd8 / 0x88311fa0 /
# 0x883121c0. States (+0x44c0): 0 wait (hanging), 1 swoop, 2 fly, 3 fade (blink), 4 death. set.dat param bit 0 = variant (+0x44e8; vt+0x10 0x88311588):
# 0 = sine-wave flier, 1 = straight flier. Hard (+0x230) = faster and a shorter wave. No sounds in the DLL (docs/DLC_ENEMIES.md).
# Anims (p_FCbat.opd): 0 wait (frame 0), 1 fly (frames 1..3, 6 ticks each). The exe position = the frame pivot (0, 0); the part record offset (rec+0x40/0x44) lowers the sprite.
# Part 1 (Load: vt+0x388(3, 0, 1)) = anim 3 "fire small 2" of the shared FCcommon OPD, hidden until the death state, played once (death flame, 16 ticks).
class_name EnemyDllFcBat extends EnemyDllBase
func _init() -> void:
	part_layer = 5; part_depth = 25000.0   # Init: record +0x18 = 5, depth u16 +0x43fe x 0.002 + 25000 (0x883314ec)
const S_WAIT := 0
const S_SWOOP := 1
const S_FLY := 2
const S_FADE := 3
const S_DYING := 4
const WAKE_DY_MIN := -27.0   # 0x88301d28: target y - bat y must be above this ...
const WAKE_DY_MAX := 96.0    # 0x88301d18: ... and below this
const WAKE_DX := 160.0       # 0x88301d14: |target x - bat x| below this
const SPEED := 90.0          # 0x88301ce8; Hard 120 (0x88301cec)
const SPEED_HARD := 120.0
const K_SWOOP := 0.7         # 0x88301cf8: swoop time = n x K + 0.3 (0x88301d04); Hard K 0.4 (0x88301cfc)
const K_SWOOP_HARD := 0.4
const SWOOP_BASE := 0.3
const D_MIN := 8.0           # 0x88301cf0: clamp of the vertical distance
const D_MAX := 96.0          # 0x88301d18
const D_SPAN := 88.0         # 1 / 0x88301d30 (0.01136364)
const OFFSET := 16.0         # 0x88301d08: sprite offset amplitude (px)
const WAVE_PERIOD := 1.0     # 0x88301d0c; Hard 0.5 (0x88301d10)
const WAVE_PERIOD_HARD := 0.5
const FADE_TIME := 0.3       # 0x88301d04
const FLAGS_BODY := 0x40000029   # Init: vt+0x220 called with 0x40000009 then 0x40000029 (plain store: the last wins)
const FLAGS_FADE := 0x40000008   # state 3 enter: contact only, no hurt box

var phase := 0.0                # +0x44d4
var swoop_t := 0.0              # +0x44d8
var acc := Vector2.ZERO         # +0x44dc / +0x44e0
var home_room := -1             # +0x21f
var blink := false              # +0x44e4
var variant := 0

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	variant = param & 1
	set_palette_row(variant)   # Init 0x88310xxx: part record +0x5c = +0x222 (the variant) -> part vt+0x6c = sprite +0x54 palette shift (2026-11-08)

func _speed() -> float:
	return SPEED_HARD if hard else SPEED

func _init_state() -> void:   # Init 0x883116a0: record flip from the facing, flags
	_init_common()
	flags = FLAGS_BODY

func _run(dt: float) -> void:   # Think 0x883117e8 -> the state function
	match state:
		S_WAIT: _wait()
		S_SWOOP: _swoop(dt)
		S_FLY: _fly(dt)
		S_FADE: _fade(dt)

func _wait() -> void:   # 0x883118e8
	if not entered:
		vel = Vector2.ZERO
		home_room = _room(position)   # vt+0xa4(+0x221): the room the bat hangs in
		entered = true
	var tp := _tp()
	var dy := tp.y - position.y
	if _room(position) == _room(tp) and dy > WAKE_DY_MIN and dy < WAKE_DY_MAX and absf(tp.x - position.x) < WAKE_DX:
		_enter(S_SWOOP)

func _swoop(dt: float) -> void:   # 0x883119c8
	var k := K_SWOOP_HARD if hard else K_SWOOP
	var sp := _speed()
	if not entered:
		clock = 0.0
		var tp := _tp()
		dir = 1.0 if tp.x - position.x >= 0.0 else -1.0
		facing = int(dir)
		var d := clampf(tp.y - position.y, D_MIN, D_MAX)
		var n := clampf((d - D_MIN) * (1.0 / D_SPAN), 0.0, 1.0)
		swoop_t = n * k + SWOOP_BASE
		var inv := 1.0 / swoop_t
		vel = Vector2(0.0, inv * d * 2.0)
		acc = Vector2(inv * sp * dir, -(vel.y * inv))
		_anim(1, 0.0)
		entered = true
	clock += dt
	if clock < swoop_t:
		vel += acc * dt
		if variant == 0:
			_set_off(sin(PI * 0.5 * clampf(clock / swoop_t, 0.0, 1.0)) * OFFSET)
		return
	vel = Vector2(dir * sp, 0.0)
	if variant == 0:
		_set_off(OFFSET)
	_enter(S_FLY)

func _wave(dt: float) -> void:   # states 2 / 3, variant 0: a cosine bob of the sprite offset
	var period := WAVE_PERIOD_HARD if hard else WAVE_PERIOD
	phase += dt
	if phase > period:
		phase -= period
	_set_off(sin(TAU * clampf(phase / period, 0.0, 1.0) + PI * 0.5) * OFFSET)

func _fly(dt: float) -> void:   # 0x88311dd8
	if not entered:
		clock = 0.0
		phase = 0.0
		vel = Vector2(dir * _speed(), 0.0)
		spr.speed_scale = 1.0
		entered = true
	if variant == 0:
		_wave(dt)
	if _room(position) != home_room:   # +0x21f != +0x221: out of its room
		_enter(S_FADE)

func _fade(dt: float) -> void:   # 0x88311fa0
	if not entered:
		clock = 0.0
		vel = Vector2(dir * _speed(), 0.0)
		flags = FLAGS_FADE
		entered = true
	if variant == 0:
		_wave(dt)
	var before := clock
	clock += dt
	if before + dt < FADE_TIME:   # blink: the visible byte (+0x44e4) flips every update, starting with 1
		blink = not blink
		spr.visible = blink
	else:
		done = true
		spr.visible = false
		removed = true   # vt+0x29c(1) -> DLL +0x231 -> the wrapper respawn reset 0x82257160 (parts re-shown, child handle released); the zone respawns it later
		vel = Vector2.ZERO

func _reset() -> void:
	super._reset()
	flags = FLAGS_BODY
	blink = false
