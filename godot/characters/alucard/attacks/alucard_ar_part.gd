## A weapon OPD anim (assets/fx/weapon/ar/<part>) for the sword-shaped Alucard cast objects (Vorpal Blade, Heaven's Sword): anim steps, the frame sprite (offset by the facing /
## vertical flip) and the frame's first box. Shared by the two objects as a composition helper.
class_name AlucardArPart extends RefCounted

const AR := "res://assets/fx/weapon/ar/"

var part := ""
var steps: Array = []
var step := 0
var tick := 0.0
var box := Rect2()
var sprite: Sprite2D = null
var dir := 1
var flip_v := false

## Starts anim `n` of `p_part` as a child sprite of `host`.
func play(host: Node2D, p_part: String, n: int, facing: int, vflip := false) -> void:
	part = p_part
	dir = facing
	flip_v = vflip
	var o := BelmontShot.opd(part, AR)
	# CONFIRMED 2026-11-19 (AR-F1): the exe loader 0x82483918 (sprite wrapper vtable 0x821e1330, draw 0x8225ba80 -> 0x823d2648(inst, frame)) takes a FRAME index, never an anim: one frame held for the object's life
	steps = [{"frame": n, "dur": 1000000}] if not o.is_empty() and n < o.frames.size() else []
	step = 0
	tick = 0.0
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.material = OpdLoader.make_material(AR + part)
		host.add_child(sprite)
	if not steps.is_empty():
		_show(int(steps[0].frame))

func _show(n: int) -> void:
	var o := BelmontShot.opd(part, AR)
	if o.is_empty() or n >= o.frames.size():
		return
	var f: Dictionary = o.frames[n]
	var bs: Array = f.get("boxes", [])
	box = Rect2(bs[0].x, bs[0].y, bs[0].w, bs[0].h) if bs.size() > 0 else Rect2()
	if f.get("png") == null:
		sprite.texture = null
		return
	sprite.texture = load(AR + part + "/" + f.png)
	sprite.flip_h = dir < 0
	sprite.flip_v = flip_v
	sprite.position = Vector2(f.ox if dir > 0 else -(f.ox + f.w), (-(f.oy + f.h)) if flip_v else f.oy)

## Advances the anim; true at the end of a non-looping anim.
func advance(dt: float, loop := false) -> bool:
	if steps.is_empty():
		return true
	tick += dt * 60.0
	while tick >= float(steps[step].dur):
		tick -= float(steps[step].dur)
		step += 1
		if step >= steps.size():
			if not loop:
				step = steps.size() - 1
				return true
			step = 0
		_show(int(steps[step].frame))
	return false

## The frame box in world space around `at` (mirrored with the facing).
func world_box(at: Vector2) -> Rect2:
	var r := box
	if dir < 0:
		r = Rect2(-(r.position.x + r.size.x), r.position.y, r.size.x, r.size.y)
	return Rect2(at + r.position, r.size)
