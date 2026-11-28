# Soma's R. Phantom Bat soul (DLC local 0x4a; SO-B2-28, docs/attacks/soul/r-phantom-bat.md): `dllshotSoulFCbigbat`. Made at the cast point: p_FCbigbat anim 1 (fly) looped at anim
# speed 1.5, art faces left (x mirror when dir > 0), palette row 1, layer 5 depth 25000. v (160 dir, -160) for the 0.25 s rise, 0.1 s hang (v = 0), then v (200 dir, 190) with
# vy -= 360 dt for 2 s (a dive that curves back up), then stop. Life 3 s, the shell tile test 14 px ahead (14 x normalize(v)) or a guard region stops it: v = 0, hit off, body
# hidden, pop = p_FCcommon anim 4 (not 2), removed. Pierces enemies. Flags 0x80000022 (row), knock 150, re-hit 20 f. Rule 9: BREAKABLE NO (no hurt record). No rank use.
class_name SomaSoulPhantomBat extends SomaDllLife
const FLAGS := 0x80000022
const RISE := Vector2(160.0, -160.0)
const DIVE := Vector2(200.0, 190.0)
const DECEL := 360.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcbigbat/fcbigbat"
	anim = 1
	anim_speed = 1.5
	palette_row = 1
	pop_anim = 4

func _init_soul() -> void:
	life = 3.0
	vel = Vector2(RISE.x * dir, RISE.y)
	flip_x = dir > 0
	tag(FLAGS, 150.0)

func _update(dt: float) -> void:
	if t >= life and state < 3 and not stopped:
		_stop()
	if state < 3 and not stopped and shell_tile(position + 14.0 * vel.normalized()):
		_stop()
	if stopped and state < 3:
		state = 3
		vel = Vector2.ZERO
		shown = false
		start_pop(Vector2.ZERO)
	match state:
		0:
			if t >= 0.25 - 1e-4:
				vel = Vector2.ZERO
				state = 1
				set_meta("clock", 0.0)
		1:
			var c: float = get_meta("clock", 0.0) + dt
			set_meta("clock", c)
			if c >= 0.1 - 1e-4:
				vel = Vector2(DIVE.x * dir, DIVE.y)
				state = 2
				set_meta("clock", 0.0)
		2:
			var c2: float = get_meta("clock", 0.0) + dt
			set_meta("clock", c2)
			vel.y -= DECEL * dt
			if c2 >= 2.0 - 1e-4:
				_stop()
		3:
			vel = Vector2.ZERO
			if pop_done:
				state = 4
		4:
			remove()
