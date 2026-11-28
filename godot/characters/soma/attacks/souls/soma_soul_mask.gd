# Soma's Pejora's Mask soul (DLC local 0x53; SO-B2-35, docs/attacks/soul/pejoras-mask.md): `dllshotSoulFumaHannya`. Flies from the cast point: p_hannya anim 0 looped, art faces right
# (x mirror when dir < 0), palette row 1, layer 5 depth 25000. v (160 dir, 0). The shell search (player owner -> enemies, range 160 around position + (96 dir, 0)) finds an enemy ->
# lock: state 1 -> vertical (vy = +-160 toward the target's y, vx = 0) until it reaches or passes that height (or 3 s) -> faces the target, v (160 dir, 0), state 3 charge for 3 s,
# then back to the search. A lost target returns to state 0. Life 3 + 0.25 rank s, the shell tile test at the point or a guard region: stop -> vanish (p_fumacom anim 5).
# Flags 0x80000042 (row), knock 100, re-hit 20 f. Pierces enemies. Rule 9: BREAKABLE NO (no hurt record).
# INFERRED: the search ring order (Chebyshev squares of 16 k px around the search point; the nearest body point first).
class_name SomaSoulMask extends SomaDllLife
const FLAGS := 0x80000042
const SPEED := 160.0
var target: Node2D = null
var timer := 0.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/03/dll_hannya/hannya"
	anim = 0
	palette_row = 1

func _init_soul() -> void:
	tile_precheck = true   # SO-P7-4: DLL vt+0x1b8(1) = shell +0x15e; launch_room = the spawn room (first step)
	life = 3.0 + 0.25 * float(rank)
	vel = Vector2(SPEED * dir, 0)
	flip_x = dir < 0
	tag(FLAGS, 100.0)

func _face(d: int) -> void:
	dir = d
	flip_x = dir < 0

func _update(dt: float) -> void:
	if t > life and state < 4 and not stopped:
		_stop()
	if state < 4 and not stopped and shell_tile(position):
		_stop()
	if stopped and state < 4:
		state = 4
		fuma_vanish()
	match state:
		0:
			vel = Vector2(SPEED * dir, 0)
			var f := search_tick(position + Vector2(96.0 * dir, 0), 160.0, position)
			if f != null:
				target = f
				state = 1
		1:
			if target_valid(target):
				vel = Vector2(0, SPEED * signf(enemy_point(target).y - position.y))
				timer = 0.0
				state = 2
			else:
				target = null
				state = 0
		2:
			timer += dt
			if not target_valid(target):
				target = null
				state = 0
			else:
				var ty := enemy_point(target).y
				if (ty - (position.y + vel.y * dt)) * vel.y <= 0.0:
					_face(1 if enemy_point(target).x >= position.x else -1)
					vel = Vector2(SPEED * dir, 0)
					target = null
					timer = 0.0
					state = 3
				elif timer >= 3.0:
					target = null
					state = 0
		3:
			timer += dt
			if timer >= 3.0:
				state = 0
		4:
			state = 5
		5:
			remove()
