# Soma's R. Black Knight soul (DLC local 0x3c; SO-B2-18, docs/attacks/soul/r-black-knight.md): `dllshotSoulFClance`, the Slogra skeleton with a straight lance. p_FCarmor ENTRY 6
# (a 16 x 32 lance pointing up, never mirrored: the rotation atan2(-n.y, n.x) - pi/2 turns it), made at the cast point - 15 y, v (350 dir, 0), no gravity, tile test point = position + 24 n.
# State 0: a tile at the tip sticks it (state 1, v 0, hit STAYS on 0.5 s, then stops, hit off); 2 s in flight or a guard region -> state 2: the part blinks (shown toggles every
# update) for 0.5 s, removed. SE 0x1f. Pierces. Flags 0x80020082 (row), knock 200, re-hit 20 f. Rule 9: BREAKABLE NO.
class_name SomaSoulBlackKnight extends SomaDllShot
const FLAGS := 0x80020082
const SPEED := 350.0
const TIP := 24.0
const LIFE := 2.0
const STUCK := 0.5
const BLINK := 0.5
const SE := 0x1f
var tip := Vector2.ZERO
var timer := 0.0
var _se_done := false

func _init() -> void:
	box_mode = BoxMode.QUAD   # SO-G5: the DLL calls vt+0x17c once
	sheet = "res://assets/enemies_dlc/02/dll_fcarmor/fcarmor"
	frame = 6
	spawn_offset = Vector2(0, -15)

func _init_soul() -> void:
	vel = Vector2(SPEED * dir, 0.0)
	_orient()
	tag(FLAGS, 200.0)

func _ready() -> void:
	super._ready()
	if not _se_done:
		_se_done = true
		Player.attack_se(self, SE, position)

func _orient() -> void:
	var n := vel.normalized() if vel.length_squared() > 0.0 else Vector2(dir, 0)
	tip = n * TIP
	rot = atan2(-n.y, n.x) - PI * 0.5

func _on_solid() -> void:   # guard region: stop once
	if state == 0:
		state = 2
		box_on = false
		timer = 0.0
		vel = Vector2.ZERO

func _update(dt: float) -> void:
	if state == 0 and shell_tile(position + tip):
		state = 1
		timer = 0.0
		vel = Vector2.ZERO
	match state:
		0:
			if t > LIFE:
				box_on = false
				state = 2
				timer = 0.0
			else:
				_orient()
		1:
			timer += dt
			if timer >= STUCK:
				box_on = false
				state = 2
				timer = 0.0
		2:
			timer += dt
			shown = not shown
			if timer >= BLINK:
				shown = false
				remove()
