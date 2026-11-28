# Debug render (not headless): godot --path godot --script res://tests/tools/button_prompts_render.gd -- <out.png>
# One legend (A B X Y LB RB LT RT Start Back) per layout on a parchment strip: Xbox, PlayStation, Nintendo, Keyboard, and a fifth row with the
# FONT-style (white, tinted) variants of the PlayStation layout + a Martial Arts command line. Roadmap M3/15 phase 2.
extends SceneTree
const ACTIONS := [&"menu_ok", &"menu_cancel", &"menu_x", &"menu_y", &"menu_lb", &"menu_rb", &"menu_lt", &"menu_rt"]
const BUTTONS := ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "Start", "Back"]
var frames := 0
var canvas: Control

class Sheet extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.93, 0.87, 0.72))
		var rows := [ButtonPrompts.Layout.XBOX, ButtonPrompts.Layout.PLAYSTATION, ButtonPrompts.Layout.NINTENDO, ButtonPrompts.Layout.KEYBOARD, ButtonPrompts.Layout.PLAYSTATION]
		for r in rows.size():
			ButtonPrompts.layout = rows[r]
			var y := 10.0 + r * 64.0
			var x := 10.0
			for b in ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "Start", "Back"]:
				var style := ButtonPrompts.Style.FONT if r == 4 else ButtonPrompts.Style.CELL
				var g: Dictionary = ButtonPrompts.glyph_for_button(b, style, ButtonPrompts.key_of_button(b) if rows[r] == ButtonPrompts.Layout.KEYBOARD else "")
				if g.texture != null:
					var s: Vector2 = g.region.size
					draw_texture_rect_region(g.texture, Rect2(Vector2(x, y), s), g.region, Color(0.15, 0.1, 0.05) if r == 4 else Color.WHITE)
					x += s.x + 10.0
				elif g.char != "":
					draw_string(g.font, Vector2(x, y + 40), g.char, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.15, 0.1, 0.05))
					x += 44.0
		ButtonPrompts.layout = ButtonPrompts.Layout.PLAYSTATION
		var cmd := "%s%s" % [String.chr(ButtonPrompts.PUA + 2), String.chr(ButtonPrompts.PUA + 0)]
		ButtonPrompts.draw_font_text(self, ButtonPrompts.convsym(), Vector2(10, 340), "7" + cmd + "1" + cmd, 28, Color(0.15, 0.1, 0.05), Vector2(1.8, 1.8), 2.4)
		ButtonPrompts.layout = ButtonPrompts.Layout.XBOX
		ButtonPrompts.draw_font_text(self, ButtonPrompts.convsym(), Vector2(600, 340), "7ABY1", 28, Color(0.15, 0.1, 0.05), Vector2(1.8, 1.8), 2.4)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	root.size = Vector2i(1100, 360)
	canvas = Sheet.new()
	canvas.size = Vector2(1100, 360)
	root.add_child(canvas)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 5:
		var args := OS.get_cmdline_user_args()
		root.get_texture().get_image().save_png(args[0] if args.size() > 0 else "user://button_prompts.png")
		quit()
	return false
