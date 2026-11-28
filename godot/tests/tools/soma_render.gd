# Debug render (not headless): godot --path godot --script res://tests/tools/soma_render.gd -- <out.png>
# Soma character checklist step 12 (docs/characters/soma.md "Body ..."): every OPD anim of p_soma (104) at its middle frame, facing right
# (top row of each pair) and left (bottom row), placed through the shared sprite pivot (SpriteFlip.place) and sprite_origin (0, 0) (the OPD frames are origin-relative); green = feet line,
# red = body box (standing -4,-40,4,-1 from the feet; low box -4,-16,4,-1 for the crouch / slide / hard landing / 0x1b hurt / crouch swing anims LOW). Labels = OPD index. Scaled x0.82.
extends SceneTree
const COLS := 13
const CW := 86
const CH := 54
const N := 104
const LOW := [5, 6, 7, 13, 16, 22, 31, 36, 55, 64, 66]
var frames := 0
var cv: Node2D
var ps: Array = []

class Boxes extends Node2D:
	var cells: Array = []   # [feet position, box, label]
	func _draw() -> void:
		for c in cells:
			var f: Vector2 = c[0]
			draw_line(f + Vector2(-24, 0), f + Vector2(24, 0), Color.GREEN, 1.0)
			draw_rect(Rect2(f + c[1].position, c[1].size), Color.RED, false, 1.0)
			draw_string(ThemeDB.fallback_font, f + Vector2(-30, -40), c[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

func _init() -> void:
	cv = Node2D.new()
	cv.scale = Vector2(0.82, 0.82)   # 16 rows of 13 fit the 1280 x 720 window
	root.add_child(cv)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		var def: CharacterDef = load("res://characters/soma/soma.tres")
		var b := Boxes.new()
		var h := StageHit.new()   # empty grid: nothing solid, the players are frozen before they move
		h.w = 70; h.h = 40
		h.data.resize(h.w * h.h * 2)
		for i in N:
			for face in [1, -1]:
				var row := (i / COLS) * 2 + (0 if face == 1 else 1)
				var feet := Vector2(40 + (i % COLS) * CW, 46 + row * CH)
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
			if not p.spr.sprite_frames.has_animation(n) or p.spr.sprite_frames.get_frame_count(n) == 0:   # anims without frames
				continue
			p.spr.frame = 0   # the placement hook reads the frame of the new anim (OPD anims have 1..32 steps)
			p.spr.animation = n
			p.spr.frame = p.spr.sprite_frames.get_frame_count(n) / 2
			p.facing = e[2]
			var o: Vector2 = p.spr.sprite_frames.get_meta("offsets")[n][p.spr.frame]
			SpriteFlip.place(p.spr, o, e[2] < 0)
	if frames == 6:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://soma_anims.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
