# A bandage orb of Soma's R. Mummy Man soul (SomaSoulMummyMan, SO-B2-30): the boss orb of DLL_FCmummy under the soul rows. p_FCmummy anim 3 ("hotai") looped, art faces right
# (x mirror when dir <= 0), palette row 2, layer 5. v = normalize(direction with x times dir) x 90 kept as the DLL's own motion: origin += v dt, position = (origin.x, origin.y +
# 20 sin(2 pi phase x 0.6667)) with phase += dt wrapping at 1.5 s. After 3 s, a tile at the point, a guard region or the first enemy body the orb stops: box off, pop (FCcommon anim 2
# at the point), removed. Flags 0x80002082 (row), knock 100, re-hit 1 f. Rule 9: BREAKABLE NO (flags have no hurt bit 8).
class_name SomaSoulMummyOrb extends SomaDllLife
const FLAGS := 0x80002082
const SPEED := 90.0
const AMP := 20.0
const PERIOD := 1.5
var v_dir := Vector2(1, 0)
var origin := Vector2.ZERO
var move := Vector2.ZERO
var phase := 0.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcmummy/fcmummy"
	anim = 3
	palette_row = 2

func _init_soul() -> void:
	life = 3.0
	flip_x = dir <= 0
	tag(FLAGS, 100.0)
	set_dir(Vector2(1, 0))

func set_dir(d: Vector2) -> void:   # spec direction: x times dir, normalised
	v_dir = Vector2(d.x * dir, d.y).normalized()
	move = v_dir * SPEED

func begin() -> void:   # the start point is kept (+0x330 / +0x334); the host velocity stays 0
	origin = position

func on_hit(_e) -> void:
	_stop()

func _update(dt: float) -> void:
	if t > life and state < 3 and not stopped:
		_stop()
	if stopped and state < 3:
		state = 3
		shown = false
		start_pop(Vector2.ZERO)
	match state:
		0:
			phase += dt
			if phase > PERIOD:
				phase -= PERIOD
			origin += move * dt
			position = Vector2(origin.x, origin.y + AMP * sin(TAU * phase * 0.6666667))
			if shell_tile(position):
				_stop()
		3:
			if pop_done:
				state = 5
		5:
			remove()
