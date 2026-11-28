# Soma's R. Eagle soul (DLC local 0x45; SO-B2-23, docs/attacks/soul/r-eagle.md): `dllshotSoulFCaltair`. A straight flyer made at the cast point - 12 y: p_FCnomi anim 3 looped at
# anim speed 1.5, art faces left (x mirror when dir > 0), palette row 1, v (200 dir, 0), tile test point = position + (16 dir, 0). Life = 0.6 + 0.3 rank s (0.6 .. 3.0), then it
# stops (hit off) and pops (p_FCcommon anim 2), removed. A tile at the test point pops it at levels 1..4; from level 5 (rank >= 4) it turns back instead (dir flips, v (200 dir, 0), test
# point (16 dir, 0), a latch) and pops only when the latch is set on two consecutive updates (stuck in a wall). A guard region pops it. Pierces enemies.
# Flags 0x80000082 (row), knock 150, re-hit 20 f. Rule 9: BREAKABLE NO (no hurt record).
class_name SomaSoulEagle extends SomaDllShot
const FLAGS := 0x80000082
const SPEED := 200.0
const REACH := 16.0
var life := 0.6
var stopped := false
var latch := false
var latch_prev := false
var turns := 0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcnomi/fcnomi"
	anim = 3
	anim_speed = 1.5
	palette_row = 1
	spawn_offset = Vector2(0, -12)

func _init_soul() -> void:
	life = 0.6 + 0.3 * float(rank)
	vel = Vector2(SPEED * dir, 0.0)
	flip_x = dir > 0
	tag(FLAGS, 150.0)

func _stop() -> void:
	if not stopped:
		stopped = true
		vel = Vector2.ZERO
		box_on = false

func _on_solid() -> void:   # guard region (vt+0x40)
	_stop()

func _tile_hit() -> void:   # vt+0x38 0x84011f70 (rank < 4) / 0x84011fb8
	if rank < 4:
		_stop()
	else:
		dir = -dir
		flip_x = dir > 0
		vel = Vector2(SPEED * dir, 0.0)
		latch = true
		turns += 1

func _update(dt: float) -> void:
	if state == 0 and not stopped:
		if shell_tile(position + Vector2(REACH * dir, 0)):
			_tile_hit()
		if latch and latch_prev:
			_stop()
		latch_prev = latch
		latch = false
		if t >= life:
			_stop()
	if stopped and state == 0:
		state = 1
		shown = false
		start_pop()
	match state:
		0:
			pass   # SO-P7-3: moved by the base tick (base tick)
		1:
			if pop_done:
				state = 2
		2:
			remove()
