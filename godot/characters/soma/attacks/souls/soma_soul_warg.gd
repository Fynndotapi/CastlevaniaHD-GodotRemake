# Soma's Warg soul (DLC local 0x3a; SO-B2-17, docs/attacks/soul/warg.md): `dllshotPSanfsoul` in player mode. The fangs: p_ub07 anim 0 played ONCE at the cast point + (0, 20), art faces
# right (x mirror when dir <= 0), creeping at speed = clamp(17.982 + rank x 17.982 x 0.125, 17.982, 35.964) px/s while braking 17.982 px/s^2 to 0. State 0 until the anim ends (or
# 5 s, or a guard region: hit off), then state 1: 0.3 s fade (alpha 850 (0.3 - t)) with the hit STILL ON, removed. SE 0x215. Ignores tiles, pierces. Flags 0x800200a2 (row), knock 200,
# re-hit 8 f. Rule 9: BREAKABLE NO (no hurt record).
class_name SomaSoulWarg extends SomaDllShot
const FLAGS := 0x800200a2
const V_MIN := 17.982
const V_MAX := 35.964
const BRAKE := 17.982
const LIFE := 5.0
const FADE := 0.3
const SE := 0x215
var fade_t := 0.0
var _se_done := false

func _init() -> void:
	sheet = "res://assets/fx/skill/dlc_ub07"
	anim = 0
	anim_loop = false
	spawn_offset = Vector2(0, 20)

func _init_soul() -> void:
	var sp := clampf(float(rank) * (V_MAX - V_MIN) * 0.125 + V_MIN, V_MIN, V_MAX)
	vel = Vector2(sp * dir, 0.0)
	flip_x = dir <= 0
	tag(FLAGS, 200.0)

func _ready() -> void:
	super._ready()
	if not _se_done:
		_se_done = true
		Player.attack_se(self, SE, position)

func _on_solid() -> void:   # guard region: state 0 -> hit off, state 1
	if state == 0:
		box_on = false
		state = 1

func _update(dt: float) -> void:
	if state == 0 and t > LIFE:
		box_on = false
		state = 1
	vel.x += dir * -BRAKE * dt
	if vel.x * dir < 0.0:
		vel.x = 0.0
	if state == 0 and anim_ended():
		state = 1
	elif state == 1:
		fade_t += dt
		alpha = maxf(0.0, (FADE - fade_t) / FADE)
		if fade_t >= FADE:
			remove()
