# A scythe of Soma's R. Grim Reaper soul (SomaSoulReaper, SO-B2-31): the attack role of dllshotSoulFCdeath under the soul rows. p_FCdeath anim 1 ("kama") looped, flip x when dir < 0,
# palette row 1, layer 5, box = the frame box (-4, -5, 8 x 8) turned with the spin. **A player scythe hurts from its first frame** (the warning damage gate is skipped for a
# player owner). Update: life 10 s -> pop; spin every 0.05 s (index + 1 mod 4, part angle -(dir index pi/2)); state 2 = warning 1.0 s with the part flickering (shown toggles every
# update), then shown and the target search armed (enemies, range 160, Chebyshev squares of 16 k px around the point): found -> heading unit(target - point) x 60, state 5; none for 1.0 s
# -> a random heading x 60, state 5. State 5 drifts 1.0 s then sits (state 3) 1.0 s and searches again (state 4). A tile pops it from state 2 on (states 0 / 1 only set a latch);
# the first contact of any kind (enemy, guard region) pops it: hide, FCcommon anim 2, removed. Flags 0x80000022 (row), knock 100, re-hit 1 f. Rule 9: BREAKABLE NO.
class_name SomaSoulReaperScythe extends SomaDllLife
const FLAGS := 0x80000022
const SPIN_STEP := 0.05
const WARN := 1.0
const SIT := 1.0
const DRIFT := 1.0
const SPEED := 60.0
const RANGE := 160.0
var spin_t := 0.0
var spin_idx := 0
var timer := 0.0
var busy := false
var tile_latch := false
var spawn_pt := Vector2.ZERO   # fallback owner point (the emitter's position at the throw)
var rng := RandomNumberGenerator.new()

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcdeath/fcdeath"
	anim = 1
	palette_row = 1
	shown = false

func _init_soul() -> void:
	life = 10.0
	flip_x = dir < 0
	tag(FLAGS, 100.0)

func on_hit(_e) -> void:
	_stop()

func _update(dt: float) -> void:
	if t > life and state < 6 and not stopped:
		_stop()
	if stopped and state < 6:
		state = 6
		vel = Vector2.ZERO
		shown = false
		start_pop(Vector2.ZERO)
	spin_t += dt
	if spin_t >= SPIN_STEP:
		spin_t -= SPIN_STEP
		spin_idx = (spin_idx + 1) % 4
		rot = -(float(dir) * float(spin_idx) * PI / 2.0)
	if state >= 2 and state < 6 and shell_tile(position):
		_stop()
	elif state < 2 and shell_tile(position):
		tile_latch = true
	match state:
		0:
			if spawn_pt == Vector2.ZERO:
				spawn_pt = position
			state = 1
		1:
			# SO-P5-2 (r-grim-reaper.md "Contacts"): a wall latch from states 0 / 1 re-rolls the spot around the owner's body point and stays in state 1
			if tile_latch:
				var c: Vector2 = owner_point.call() if owner_point.is_valid() else spawn_pt
				position = c + Vector2(rng.randf_range(-48.0, 48.0), rng.randf_range(-48.0, 48.0))
				tile_latch = false
			else:
				state = 2
				timer = 0.0
		2:
			timer += dt
			if timer < WARN:
				shown = not shown
			else:
				shown = true
				timer = 0.0
				busy = true
				state = 4
		3:
			timer += dt
			if timer >= SIT:
				timer = 0.0
				busy = true
				state = 4
		4:
			if busy:
				timer += dt
				var f := search_tick(position, RANGE)
				if f != null:
					busy = false
					var d := enemy_point(f) - position
					vel = (d.normalized() if d.length() > 0.0001 else Vector2.ZERO) * SPEED
					timer = 0.0
					state = 5
				elif timer >= SIT:
					busy = false
					var a := rng.randf_range(0.0, TAU)
					vel = Vector2(cos(a), sin(a)) * SPEED
					timer = 0.0
					state = 5
		5:
			timer += dt
			if timer >= DRIFT:
				vel = Vector2.ZERO
				timer = 0.0
				state = 3
		6:
			vel = Vector2.ZERO
			if pop_done:
				state = 8
		8:
			remove()
