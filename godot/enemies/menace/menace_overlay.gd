# One OPD-anim overlay part of Menace (docs/enemies/last.md "Draw overlays (step 4)"): the weak-point glow parts of list +0x108 (chest anim 1, face anim 0,
# knee anim 0xf). A Sprite2D child of the JntPlayer, placed each frame on its joint (JntPlayer.place_overlay); its own anim ticker (part +0x4c speed, +0x4a
# advance result = false on the update the anim reaches its loop point) and a palette row (renderer +0x54, the shared indexed shader's shift_all).
class_name MenaceOverlay extends Sprite2D

var steps: Array = []          # [{frame, dur}] of the OPD anim
var step := 0
var ticks := 0.0
var speed := 0.0               # part +0x4c: 0 = frozen on its current frame
var adv := true                # part +0x4a
var row := 0
var _mat: ShaderMaterial

func setup_anim(anim_steps: Array, mat: Material) -> void:
	steps = anim_steps
	centered = false
	_mat = (mat as ShaderMaterial).duplicate() as ShaderMaterial
	_mat.set_shader_parameter("shift_all", true)
	material = _mat

func frame() -> int:
	return int(steps[step].frame) if not steps.is_empty() else -1

func tick(dt: float) -> void:   # part update 0x8225c688
	adv = true
	if speed <= 0.0 or steps.is_empty():
		return
	ticks += speed * dt * 60.0
	while ticks >= float(steps[step].dur):
		ticks -= float(steps[step].dur)
		step += 1
		if step >= steps.size():
			step = 0
			adv = false

func set_row(n: int) -> void:   # part vt+0x6c
	if n == row:
		return
	row = n
	_mat.set_shader_parameter("palette_offset", n)
