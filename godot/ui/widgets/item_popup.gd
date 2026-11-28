# Pick-up notice above the collector's head (item message 0x104, handler 0x82460f40): item name for named items, "%dG" (0x821e9374) for money;
# hearts and other unnamed ids show nothing. The original queues up to 3 lines in a UI speech-bubble element above the player
# (offsets from the player object); bubble look, timing and placement are GAP (INFERRED here: bubble with icon + name, 2 s, rising lines).
class_name ItemPopup extends Node2D

const LIFE := 2.0
const HEAD := -64.0
const LINE := 18.0
static var _active := {}   # player instance id -> [ItemPopup]

var target: Node2D
var _t := 0.0

static func text_for(id: int) -> String:
	if Pickup.GOLD.has(id):
		return "%dG" % Pickup.GOLD[id]
	if Pickup.HEART_MP.has(id):
		return ""
	var d := ItemDef.of(id)
	return d.item_name if d != null else ""

# Shows the notice for `id` collected by `p` (a Node2D in the tree); returns the popup or null.
static func show_for(p: Node, id: int) -> ItemPopup:
	var txt := text_for(id)
	if txt == "" or not (p is Node2D) or not p.is_inside_tree():
		return null
	var pop := ItemPopup.new()
	pop.target = p
	pop.z_index = DrawOrder.EFFECT
	var list: Array = _active.get(p.get_instance_id(), []).filter(func(x): return is_instance_valid(x))
	if list.size() >= 3:   # ring of 3 lines (0x82460f40: index % 3)
		list[0].queue_free()
		list.remove_at(0)
	list.append(pop)
	_active[p.get_instance_id()] = list
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.12, 0.85)
	sb.border_color = Color(0.9, 0.9, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(3)
	box.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	box.add_child(row)
	var ic := Pickup.icon_texture(id)
	if ic != null:
		var tr := TextureRect.new()
		tr.texture = ic
		tr.custom_minimum_size = Vector2(16, 16)
		row.add_child(tr)
	var lb := Label.new()
	lb.text = txt
	lb.add_theme_font_size_override("font_size", 12)
	row.add_child(lb)
	pop.add_child(box)
	box.position = Vector2(-box.get_combined_minimum_size().x * 0.5, 0)
	(p.get_parent() if p.get_parent() != null else p).add_child(pop)
	return pop

func _process(dt: float) -> void:
	_t += dt
	if not is_instance_valid(target) or _t >= LIFE:
		queue_free()
		return
	var list: Array = _active.get(target.get_instance_id(), [])
	var slot := list.find(self)
	position = target.position + Vector2(0, HEAD - LINE * maxi(list.size() - 1 - slot, 0))
	modulate.a = clampf((LIFE - _t) * 2.0, 0.0, 1.0)
