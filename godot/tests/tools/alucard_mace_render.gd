# Debug render (not headless): godot --path godot --script res://tests/tools/alucard_mace_render.gd -- <out.png> [stand|crouch|air] [row ...]
# Alucard mid-swing at six sample ticks (columns) for each weapon row (rows of the sheet; default Alucart Sword 47 and Mace 65; ticks = SAMPLES), one stance per run.
# Checks the weapon OPD placement against the hand (V play-test 2026-11-08: the mace swing detached from the hand). Green = feet line, red = body
# box, yellow = weapon boxes. Scaled x1.25.
extends SceneTree
const SAMPLES := [3, 5, 7, 9, 11, 13, 16, 20, 26, 32]
const CW := 100
const CH := 100
var frames := 0
var cv: Node2D
var cells: Array = []   # [player, sample tick]
var stance := "stand"
var rows: Array = [47, 65]

class Boxes extends Node2D:
	var ps: Array = []
	func _draw() -> void:
		for c in ps:
			var p: Player = c[0]
			draw_line(p.position + Vector2(-30, 0), p.position + Vector2(30, 0), Color.GREEN, 1.0)
			draw_rect(p.body_rect(), Color.RED, false, 1.0)
	func _process(_d: float) -> void:
		queue_redraw()

class WBoxes extends Node2D:
	var ps: Array = []
	func _draw() -> void:
		for c in ps:
			var p: Player = c[0]
			if p.attack != null and p.attack.attacking:
				for b in p.attack.boxes():
					draw_rect(b, Color.YELLOW, false, 1.0)
	func _process(_d: float) -> void:
		queue_redraw()

func _init() -> void:
	ItemCatalog.json_dir = ItemCatalog.json_dir
	cv = Node2D.new()
	cv.scale = Vector2(1.25, 1.25)
	root.add_child(cv)
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		stance = args[1]
	if args.size() > 2:
		rows = []
		for i in range(2, args.size()):
			rows.append(int(args[i]))

func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		GameInput.setup()
		var def: CharacterDef = load("res://characters/alucard/alucard.tres")
		var h := StageHit.new()
		h.w = 60; h.h = 40
		h.data.resize(h.w * h.h * 2)
		for r in rows.size():
			for k in SAMPLES.size():
				var feet := Vector2(55 + k * CW, 80 + r * CH)
				for tx in range(int(feet.x) >> 4, (int(feet.x) >> 4) + 1):
					h.data[((int(feet.y) >> 4) * h.w + tx) * 2 + 1] = 3
				var p := Player.new()
				p.def = def
				p.use_script = true
				p.hit = h
				p.fx = feet.x; p.fy = feet.y - (40.0 if stance == "air" else 0.0)
				p.on_ground = stance != "air"
				p.position = Vector2(p.fx, p.fy)
				cv.add_child(p)
				var a := AlucardAttack.new()
				p.add_child(a)
				a.setup_alucard(p, null, def)
				p.attack = a
				a.set_hands(ItemDef.of(51 + int(rows[r])), null)
				cells.append([p, SAMPLES[k]])
		var b := Boxes.new(); b.ps = cells; cv.add_child(b)
		var w := WBoxes.new(); w.ps = cells; cv.add_child(w)
	if frames == 4:
		for c in cells:
			var p: Player = c[0]
			if stance == "crouch":
				p.script_in = Vector3(0, 1, 0)
	if frames == 12:
		for c in cells:
			var p: Player = c[0]
			p.attack.script_aim = Vector2(0, 1.0 if stance == "crouch" else 0.0)
			p.attack.request(0)
	if frames > 12:
		for c in cells:
			var p: Player = c[0]
			if frames - 12 == int(c[1]):
				p.process_mode = Node.PROCESS_MODE_DISABLED
	if frames == 12 + SAMPLES[-1] + 3:
		var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://alucard_mace.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
