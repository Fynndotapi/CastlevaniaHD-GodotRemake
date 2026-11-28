# Debug render (not headless): godot --path godot --script res://tests/tools/held_render.gd -- <out prefix>
# Held player state 0x20 (Succubus kiss, docs/enemies/sakyu.md): Soma, Charlotte, Shanoa, Jonathan, Alucard side by side on a floor line
# (feet at y 208, green), each held; saves <prefix>_hold.png (anim 0xfc) and <prefix>_hit.png (0.1 s after a hit: anim 0x32). Scaled x2,
# gray background, the left half of each pair faces right, the right half left.
extends SceneTree
var frames := 0
var cv: Node2D
var ps: Array = []
var holder := Node2D.new()

class Floor extends Node2D:
	func _draw() -> void:
		draw_line(Vector2(0, 208), Vector2(640, 208), Color.GREEN, 1.0)

func _player(x: float, d: CharacterDef, face: int) -> Player:
	var h := StageHit.new()
	h.w = 40; h.h = 20
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((208 >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = d
	p.hit = h
	p.use_script = true
	p.fx = x; p.fy = 208; p.position = Vector2(x, 208); p.on_ground = true
	cv.add_child(p)
	p.facing = face
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, StageObjects.new())
	p.damage = pd
	return p

func _init() -> void:
	SePlayer.enabled = false
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.z_index = -4000
	root.add_child(bg)
	cv = Node2D.new()
	cv.scale = Vector2(2, 2)
	root.add_child(cv)
	root.add_child(holder)
	var x := 40.0
	for d in [null, load("res://characters/charlotte/charlotte.tres"), load("res://characters/shanoa/shanoa.tres"), load("res://characters/jonathan/jonathan.tres"), load("res://characters/alucard/alucard.tres")]:
		for face in [1, -1]:
			ps.append(_player(x, d, face))
			x += 60.0
	cv.add_child(Floor.new())

func _process(_d: float) -> bool:
	frames += 1
	if frames == 5:
		for p in ps: p.held_by = holder
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://held"
	if frames == 40:
		root.get_texture().get_image().save_png(pre + "_hold.png")
		for p in ps: p.damage.take_hit(5.0, p.position.x + 30.0)
	if frames == 46:
		root.get_texture().get_image().save_png(pre + "_hit.png")
		print([ps.map(func(p): return p.cur_anim)], [ps.map(func(p): return [p.facing, p.spr.flip_h])])
		return true
	return false
