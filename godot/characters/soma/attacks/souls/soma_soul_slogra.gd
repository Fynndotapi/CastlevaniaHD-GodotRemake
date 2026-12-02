# Soma's Slogra soul (DLC local 0x38; SO-B2-15, docs/attacks/soul/slogra.md): `dllshotPSberrigansoul`. A spear (p_ub05 ENTRY 0x1d, art faces right, y flip when dir <= 0, depth 5000)
# thrown from the cast point - 8 y at (700 dir, -200), gravity 1280 (state 0), turned along its velocity (rotation atan2(n.y, n.x), the tip test point = position + 30 n). The shell
# tile test at the tip in state 0 sticks it (state 1, v 0, hit STAYS on) for 0.5 s, then it stops (hit off) and fades 0.5 s (alpha 1 - 2 t), removed. 30 s in flight / a guard
# region while not stopped stop it. Pierces enemies. SE 0x1f. Level 9 (rank > 7): afterimage trail in flight. Flags 0x80020082 (row), knock 200, re-hit 20 f.
# Rule 9: BREAKABLE NO (no hurt record).
class_name SomaSoulSlogra extends SomaDllShot
const FLAGS := 0x80020082
const V0 := Vector2(700.0, -200.0)
const GRAVITY := 1280.0
const TIP := 30.0
const LIFE := 30.0
const STUCK := 0.5
const FADE := 0.5
const SE := 0x1f
var tip := Vector2.ZERO
var stopped := false
var timer := 0.0
var _se_done := false

func _init() -> void:
	box_mode = BoxMode.QUAD   # SO-G5: the DLL calls vt+0x17c once
	sheet = "res://assets/fx/skill/ub/ub05"
	frame = 0x1d
	spawn_offset = Vector2(0, -8)

func _init_soul() -> void:
	vel = Vector2(V0.x * dir, V0.y)
	flip_y = dir <= 0
	_orient()
	tag(FLAGS, 200.0)

func _ready() -> void:
	super._ready()
	if rank > 7:
		trail_make(0.3, 1.0, 0.02)   # SO-G6: frame trail of the fixed p_ub05 frame 0x1d
	if not _se_done:
		_se_done = true
		Player.attack_se(self, SE, position)

func _orient() -> void:   # 0x84c11fa8
	var n := vel.normalized() if vel.length_squared() > 0.0 else Vector2(dir, 0)
	tip = n * TIP
	rot = atan2(-n.y, n.x)

func _stop() -> void:
	vel = Vector2.ZERO
	stopped = true
	box_on = false
	trail_release()
	state = 2
	timer = 0.0

func _on_solid() -> void:   # guard region (vt+0x40)
	if not stopped:
		_stop()

func _update(dt: float) -> void:
	if state == 0 and shell_tile(position + tip):
		state = 1
		timer = 0.0
		vel = Vector2.ZERO
		trail_release()
	if t > LIFE and state < 2 and not stopped:
		_stop()
	match state:
		0:
			vel.y += GRAVITY * dt
			_orient()
			trail_move()
		1:
			timer += dt
			if timer >= STUCK:
				_stop()
		2:
			timer += dt
			alpha = 1.0 - clampf(2.0 * timer, 0.0, 1.0)
			if timer >= FADE:
				remove()
