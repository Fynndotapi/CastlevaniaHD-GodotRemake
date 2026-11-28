# Debug render (not headless): godot --path godot --script res://tests/tools/alucard_render.gd -- <out.png>
# Soma and Alucard side by side on a floor line (feet at y 208), Alucard mid-swing; red = body box, yellow = weapon boxes. Checks the
# Alucard sprite origin (CharacterDef.sprite_origin, frame pivot) by eye. Scaled x3.
extends SceneTree
var frames := 0
var cv: Node2D
var soma: Player
var alu: Player

class Boxes extends Node2D:
	var ps: Array = []
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(0, 208), Vector2(400, 208), Color.GREEN, 1.0)
		for p in ps:
			draw_rect(p.body_rect(), Color.RED, false, 1.0)
			if p.attack != null:
				for b in p.attack.boxes():
					draw_rect(b, Color.YELLOW, false, 1.0)

func _player(x: float, d: CharacterDef) -> Player:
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
	return p

func _init() -> void:
	cv = Node2D.new()
	cv.scale = Vector2(3, 3)
	root.add_child(cv)
	soma = _player(80, null)
	alu = _player(180, load("res://characters/alucard/alucard.tres"))
	var a := AlucardAttack.new()
	alu.add_child(a)
	a.setup_alucard(alu, null, alu.def)
	alu.attack = a
	var b := Boxes.new()
	b.ps = [soma, alu]
	cv.add_child(b)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 20:
		alu.attack.request(0)
	if frames == 26:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://alucard.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out, " anim=", alu.spr.animation)
		return true
	return false
