# Contextual action prompt ("Open book", ...): dark framed bubble with a gold border, the RT button icon on the left, the label text, and a tail
# pointing down-left at the object (V's Xenia crop docs/ref/v_2026-10-25/fountain_xenia.png). Icon = ui_btn0 frame RT (CONFIRMED asset); the bubble
# art (fx/surface/ui_win0 9-slice parts) is not assembled, so frame, colours, font and size are INFERRED from the crop (roadmap M8).
class_name ActionPrompt extends Node2D
const BTN_DIR := "res://assets/fx/surface/ui_btn0"
const FONT := "res://assets/ui/fonts/mlscv.fnt"
const FILL := Color(0.05, 0.05, 0.11, 0.94)
const GOLD := Color(0.86, 0.68, 0.24)
const SCALE := 0.5
const TAIL := Vector2(8, 5)            # tail size (width, height) below the bubble's left edge
var text := "":
	set(v):
		text = v
		if _label != null:
			_label.text = v
			_layout()
var _label: Label
var _box: PanelContainer

func _init(t := "", button := 6) -> void:
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = FILL
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_box.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_box.add_child(row)
	var icon := _button_icon(button)
	if icon != null:
		row.add_child(icon)
	_label = Label.new()
	if ResourceLoader.exists(FONT):
		_label.add_theme_font_override("font", load(FONT))
	_label.add_theme_font_size_override("font_size", 18)
	row.add_child(_label)
	_box.scale = Vector2(SCALE, SCALE)      # art drawn at 2x (bitmap font + 24 px icon stay sharp), halved to world size
	add_child(_box)
	text = t

# Bottom-left corner of the bubble body at the node origin; the tail hangs below it.
func _layout() -> void:
	_box.reset_size()
	_box.position = Vector2(0, -_box.get_combined_minimum_size().y * SCALE)
	queue_redraw()

func _button_icon(button: int) -> TextureRect:
	var p := "%s/frames/%03d.png" % [BTN_DIR, button]
	if not ResourceLoader.exists(p):
		return null
	var tr := TextureRect.new()
	tr.texture = load(p)
	tr.material = OpdLoader.make_material(BTN_DIR)
	tr.custom_minimum_size = Vector2(20, 20)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr

func _draw() -> void:
	var a := Vector2(3, 0)
	var pts := PackedVector2Array([a, a + Vector2(TAIL.x, 0), a + Vector2(0, TAIL.y)])
	draw_colored_polygon(pts, FILL)
	draw_line(a + Vector2(0, TAIL.y), a + Vector2(TAIL.x, 0), GOLD, 1.0)
	draw_line(a, a + Vector2(0, TAIL.y), GOLD, 1.0)
