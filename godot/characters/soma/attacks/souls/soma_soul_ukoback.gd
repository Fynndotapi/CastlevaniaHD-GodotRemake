# Soma's Ukoback soul (DLC local 0x37; SO-B2-14, docs/attacks/soul/ukoback.md): the player branch of `dllshotPSukobachfire`. One stationary flame at the cast point + (21 dir, -15):
# p_ub08 anim 2 looped, never mirrored, fades in over 0.2 s (alpha 1275 t), SE 0x107, 5 s life then shrinks (scale -0.1 per update, hit off) and is removed. The shell tile test at
# its point or a guard region ends it early (the same shrink). It does NOT go out when it touches an enemy: it stays and burns every enemy it overlaps (re-hit 30 f).
# Flags 0x80000102 (row, element bit 3), knock 0. The frame box scales with the part.
# Rule 9: BREAKABLE NO (the player flame has no hurt bit 8 and the DLL adds no hurt record; the enemy flame's attack slot is the enemy's only).
class_name SomaSoulUkoback extends SomaDllShot
const FLAGS := 0x80000102
const LIFE := 5.0
const FADE_IN := 0.2
const SHRINK := 0.1
const SE_FIRE := 0x107
var _se_done := false

func _init() -> void:
	sheet = "res://assets/fx/skill/dlc_ub08"
	anim = 2
	spawn_offset = Vector2(21, -15)
	alpha = 0.0

func _init_soul() -> void:
	tag(FLAGS, 0.0)

func _ready() -> void:
	super._ready()
	if not _se_done:
		_se_done = true
		Player.attack_se(self, SE_FIRE, position)

func _end() -> void:
	if state == 0:
		box_on = false
		state = 1

func _on_solid() -> void:   # guard region (vt+0x40)
	_end()

func _update(dt: float) -> void:
	if state == 0:
		if t > LIFE:
			_end()
		elif shell_tile(position):
			_end()
		alpha = minf(t / FADE_IN, 1.0)
	if state == 1:
		scl -= SHRINK * dt * 60.0
		if scl <= 0.0:
			scl = 0.0
			state = 2
	elif state == 2:
		remove()
