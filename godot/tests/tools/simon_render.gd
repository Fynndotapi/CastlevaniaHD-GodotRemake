# Debug render (not headless): godot --path godot --script res://tests/tools/simon_render.gd -- <out.png>
# Simon character checklist step 12 (docs/characters/simon.md "Body ..."): every OPD anim of p_simon (28) at its middle frame, facing right
# (top row of each pair) and left (bottom row), placed through the shared sprite pivot (SpriteFlip.place) with sprite_origin 0 (feet); green = feet line,
# red = body box (standing -4,-30,4,-1; low box -4,-16,4,-1 for the crouch / slide anims LOW: syagami, sly, attack down, subweapon down). Labels = OPD index.
# Scaled x2 (32 px frames).
extends SceneTree
const COLS := 14
const CW := 34
const CH := 44
const N := 28
const LOW := [2, 7, 17, 19]
var frames := 0
var cv: Node2D
var ps: Array = []

class Boxes extends Node2D:
	var cells: Array = []   # [feet position, box, label]
	func _draw() -> void:
		for c in cells:
			var f: Vector2 = c[0]
			draw_line(f + Vector2(-14, 0), f + Vector2(14, 0), Color.GREEN, 1.0)
			draw_rect(Rect2(f + c[1].position, c[1].size), Color.RED, false, 1.0)
			draw_string(ThemeDB.fallback_font, f + Vector2(-16, -33), c[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color.WHITE)

func _init() -> void:
	cv = Node2D.new()
	cv.scale = Vector2(2, 2)   # 4 rows of 14 fit the 960 x 540 window
	root.add_child(cv)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		var def: CharacterDef = load("res://characters/simon/simon.tres")
		var b := Boxes.new()
		var h := StageHit.new()   # empty grid: nothing solid, the players are frozen before they move
		h.w = 40; h.h = 20
		h.data.resize(h.w * h.h * 2)
		for i in N:
			for face in [1, -1]:
				var row := (i / COLS) * 2 + (0 if face == 1 else 1)
				var feet := Vector2(18 + (i % COLS) * CW, 38 + row * CH)
				var p := Player.new()
				p.def = def
				p.use_script = true
				p.hit = h
				p.fx = feet.x; p.fy = feet.y; p.on_ground = true
				p.position = feet
				cv.add_child(p)
				ps.append([p, i, face, feet])
				b.cells.append([feet, def.low_box if i in LOW else def.body_box, str(i)])
		cv.add_child(b)
	if frames == 3:
		for e in ps:
			var p: Player = e[0]
			p.process_mode = Node.PROCESS_MODE_DISABLED
			p.position = e[3]   # the empty grid lets him fall a few px in the frames before the freeze
			var n := "a%03d" % e[1]
			if not p.spr.sprite_frames.has_animation(n):
				continue
			p.spr.frame = 0   # the placement hook reads the frame of the new anim (OPD anims have 1..32 steps)
			p.spr.animation = n
			p.spr.frame = p.spr.sprite_frames.get_frame_count(n) / 2
			p.facing = e[2]
			var o: Vector2 = p.spr.sprite_frames.get_meta("offsets")[n][p.spr.frame]
			SpriteFlip.place(p.spr, o, e[2] < 0)
	if frames == 6:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://simon_anims.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
