# Soma's Fish Head soul (DLC local 0x35; SO-B2-12, docs/attacks/soul/fish-head.md): `dllshotPSfishhsoul` in player mode. A spinning head (p_ub0f ENTRY 3, the art faces left:
# x mirror when dir >= 0) thrown at (149.85 dir, -269.73), gravity 719.28 capped at 599.4 in every state; four terrain probes at 12 px (24 px and scale 2.0 from level 9):
# a ceiling / left / right hit ends it (SE 0x72); the first floor hit while falling bounces (119.88 dir, -209.79), the second ends it. End = hit off, hop (89.91 dir, -59.94),
# 1 s fade (alpha 1 - t), removed. 5 s in flight also ends it. Flags 0x80000242 (row), knock 0, re-hit 16 f. A guard region ends it (host _on_solid()); it pierces enemies and breakable shots.
# Rule 9: BREAKABLE NO (the DLL adds no hurt record, the soul shell has no HP; flags bit 3 clear).
class_name SomaSoulFishHead extends SomaDllShot
const FLAGS := 0x80000242
const V0 := Vector2(149.85, -269.73)
const V_BOUNCE := Vector2(119.88, -209.79)
const V_HOP := Vector2(89.91, -59.94)
const GRAVITY := 719.28
const VY_CAP := 599.4
const SPIN := 6.276902
const LIFE := 5.0
const FADE := 1.0
const SE_SPAWN := 0x1f
const SE_BOUNCE := 0x72
var probe_r := 12.0
var bounced := false
var fade_t := 0.0
var _se_done := false

func _init() -> void:
	box_mode = BoxMode.SCALED   # SO-G5: the DLL calls vt+0x178 once
	sheet = "res://assets/fx/skill/dlc_ub0f"
	frame = 3

func _init_soul() -> void:
	vel = Vector2(V0.x * dir, V0.y)
	flip_x = dir >= 0
	if rank > 7:
		scl = 2.0
		probe_r = 24.0
	tag(FLAGS, 0.0)

func _ready() -> void:
	super._ready()
	if not _se_done:
		_se_done = true
		Player.attack_se(self, SE_SPAWN, position)

func _end() -> void:   # 0x83b91f58
	if state != 0:
		return
	box_on = false
	state = 1

func _on_solid() -> void:   # guard region (vt+0x40)
	_end()

func _update(dt: float) -> void:
	var fl := probe_floor(Vector2(0, probe_r))
	var ce := probe_ceil(Vector2(0, -probe_r))
	var le := probe_left(Vector2(-probe_r, 0))
	var ri := probe_right(Vector2(probe_r, 0))
	vel.y = minf(vel.y + GRAVITY * dt, VY_CAP)
	rot += dir * -SPIN * dt   # the exe adds dir x -6.2769 x dt to the part rotation (exe angle, clockwise facing right)
	match state:
		0:
			if t > LIFE:
				box_on = false
				state = 2
			elif ce or le or ri:
				_end()
				Player.attack_se(self, SE_BOUNCE, position)
			elif fl and vel.y > 0.0:
				Player.attack_se(self, SE_BOUNCE, position)
				if not bounced:
					bounced = true
					vel = Vector2(V_BOUNCE.x * dir, V_BOUNCE.y)
				else:
					_end()
		1:
			vel = Vector2(V_HOP.x * dir, V_HOP.y)
			state = 2
		2:
			fade_t += dt
			alpha = 1.0 - fade_t / FADE
			if fade_t >= FADE:
				remove()
				return
