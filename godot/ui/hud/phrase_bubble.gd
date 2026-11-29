# Speech bubble above a player showing phrase text: the original writes the phrase into the player's bubble object (`player+0xb9c`,
# the one that shows pick-up names), 3 lines, each kept 2.2 s (0x821dfc28). Look and placement INFERRED (same style as ItemPopup).
class_name PhraseBubble extends Node2D
const LIFE := 2.2
const HEAD := -64.0
var target: Node2D
var _t := 0.0
var label := Label.new()

static func show_for(p: Node2D, text: String) -> PhraseBubble:
	var b := PhraseBubble.new()
	b.target = p
	b.z_index = DrawOrder.EFFECT
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = SaveData.current().window_color(3)       # display window (type != 1): BG parts B+0x18, frame parts B+0x14 (0x8259ef68)
	sb.border_color = SaveData.current().window_color(2)   # read when the bubble is made (exe: on each open); shape still by eye
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(3)
	box.add_theme_stylebox_override("panel", sb)
	b.label.text = text
	b.label.add_theme_font_size_override("font_size", 12)
	box.add_child(b.label)
	b.add_child(box)
	box.position = Vector2(-box.get_combined_minimum_size().x * 0.5, 0)
	(p.get_parent() if p.get_parent() != null else p).add_child(b)
	b.position = p.position + Vector2(0, HEAD)
	return b

func _process(dt: float) -> void:
	_t += dt
	if not is_instance_valid(target) or _t >= LIFE:
		queue_free()
		return
	position = target.position + Vector2(0, HEAD)
	modulate.a = clampf((LIFE - _t) * 2.0, 0.0, 1.0)
