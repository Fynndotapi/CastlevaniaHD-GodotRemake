# A snake of Soma's R. Queen Medusa soul (SomaSoulQueenMedusa, SO-B2-29): the boss snake of DLL_FCmedusa under the soul rows. p_FCmedusa anim 2 looped, art faces right (x mirror
# when dir <= 0, dir = -1 for the first snake of a pair), palette row 1, layer 5. Probes: floor (0, 0) falling / (0, 8) crawling, left (-4, -8), right (4, -8). State 1 (fall):
# vy += 640 dt, vx kept from the spec, lands on the floor probe (y += probe y + floor distance) -> state 0 (crawl: vx = 90 dir, a wall on the move side pops it, no floor -> falls again,
# floor found -> y follows it). A wall on the move side pops it also while falling. Life 3.0 s. Pop: v = 0, box off at once, FCcommon anim 2 at the point, removed. The first
# contact of any kind (enemy body, guard region) pops it. Flags 0x80008042 (row), knock 100, re-hit 1 f. Rule 9: BREAKABLE NO.
# INFERRED: landing needs a falling snake (vy >= 0) so a snake thrown upward does not snap onto the floor it starts above.
class_name SomaSoulMedusaSnake extends SomaDllLife
const FLAGS := 0x80008042
const GRAVITY := 640.0
const CRAWL := 90.0
var foot := 0.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcmedusa/fcmedusa"
	anim = 2
	palette_row = 1

func _init_soul() -> void:
	life = 3.0
	flip_x = dir <= 0
	state = 1
	tag(FLAGS, 100.0)

func on_hit(_e) -> void:   # the contact slots: the first contact pops it
	_stop()

func _update(dt: float) -> void:
	if t > life and state < 4 and not stopped:
		_stop()
	if stopped and state < 4:
		state = 4
		vel = Vector2.ZERO
		shown = false
		start_pop(Vector2.ZERO)
	match state:
		1:
			vel.y += GRAVITY * dt
			if wall_ahead(4, -8):
				_stop()
			elif vel.y >= 0.0 and probe_floor(Vector2(0, foot)):
				floor_snap(foot)
				vel.y = 0.0
				foot = 8.0
				state = 0
		0:
			vel.x = CRAWL * dir
			if wall_ahead(4, -8):
				_stop()
			elif probe_floor(Vector2(0, foot)):
				floor_snap(foot)
			else:
				vel.x = 0.0
				foot = 0.0
				state = 1
		4:
			vel = Vector2.ZERO
			if pop_done:
				state = 6
		6:
			remove()
