# The fireball of Soma's R. Fish Man soul (SomaSoulFishMan, SO-B2-20): see that file. p_FCfishman anim 3 (one frame), x mirror when dir > 0, no palette row.
# Pops on a tile (shell tile test at its point), a guard region or its first body contact (`on_hit`), and after 3 s; flags 0x80000102, knock 100.
class_name SomaSoulFishManBall extends SomaDllShot
const SPEED := 150.0
const LIFE := 3.0
var v_dir := Vector2(1, 0)
var stopped := false

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcfishman/fcfishman"
	anim = 3

func _init_soul() -> void:
	tile_hit_fx = true   # the fireball has its hit on: vt+0x1b0(1) (SO-P6-3, flags 0x100 = fire puffs + SE 0x17b)
	flip_x = dir > 0
	tag(0x80000102, 100.0)
	set_dir(Vector2(1, 0))

func set_dir(d: Vector2) -> void:   # spec direction: x times dir, normalised
	v_dir = Vector2(d.x * dir, d.y).normalized()
	vel = v_dir * SPEED

func _stop() -> void:
	if not stopped:
		stopped = true
		vel = Vector2.ZERO
		box_on = false

func on_hit(_e) -> void:    # the contact slot (vt+0x44) = the same pop
	_stop()

func _on_solid() -> void:   # guard region
	_stop()

func _update(dt: float) -> void:
	if state == 0:
		if t > LIFE or shell_tile(position):
			_stop()
	if stopped and state == 0:
		state = 3
		shown = false
		start_pop()
	match state:
		0:
			pass   # SO-P7-3: moved by the base tick (base tick)
		3:
			if pop_done:
				state = 5
		5:
			remove()
