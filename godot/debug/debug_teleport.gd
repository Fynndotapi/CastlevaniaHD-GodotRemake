# Debug teleport (docs/DEBUG_MODE.md). Debug tool, not part of the original game; available in every run, no flag.
# F5 = next point of interest, Shift+F5 = previous (points are collected from the stage: start, bosses and boss doors, chests, fountains),
# Left click = teleport to the mouse cursor (V 2026-10-26: plain click, no modifier) (the player then falls from there). F6 = print the player position in a toast.
class_name DebugTeleport extends CanvasLayer

var player: Player
var hit: StageHit
var objs: StageObjects
var points: Array = []   # {name, pos}
var index := -1
var toast: Label
var _toast_t := 0.0

static func create(p_hit: StageHit, p_objs: StageObjects, p_player: Player) -> DebugTeleport:
	var d := DebugTeleport.new()
	d.hit = p_hit
	d.objs = p_objs
	d.player = p_player
	d.name = "DebugTeleport"
	d.layer = 101
	d.toast = Label.new()
	d.toast.position = Vector2(8, 120)
	d.toast.add_theme_font_size_override("font_size", 20)
	d.toast.add_theme_color_override("font_outline_color", Color.BLACK)
	d.toast.add_theme_constant_override("outline_size", 6)
	d.toast.visible = false
	d.add_child(d.toast)
	return d

func _ready() -> void:
	collect()

# Points of interest of the loaded stage, each snapped to the floor under it.
func collect() -> void:
	points.clear()
	points.append({"name": "Stage start", "pos": objs.start_point(0)})
	for e in objs.all_enemies():
		if is_instance_valid(e) and bool(e.get("boss")):
			points.append({"name": "Boss: %s (stands here)" % e.name, "pos": e.position + Vector2(-150, 0)})
	var n := 0
	for d in objs.boss_doors:
		n += 1
		points.append({"name": "Boss door %d" % n, "pos": d.position + Vector2(-64, 0)})
	n = 0
	for c in get_tree().get_nodes_in_group("chests"):
		if is_instance_valid(c) and c is Node2D and not bool(c.get("opened")):
			n += 1
			points.append({"name": "Chest %d" % n, "pos": c.position + Vector2(-40, 0)})
	n = 0
	for f in objs.get_children():
		if f is GimmickFountain:
			n += 1
			points.append({"name": "Book fountain %d" % n, "pos": f.position + Vector2(30, 0)})

func teleport(pos: Vector2, snap := true) -> void:
	if player == null:
		return
	var p := pos
	if snap and hit != null:
		p.y = BodyProbe.drop_to_floor(hit.point, p, 600, 64)
	player.position = p
	player.fx = p.x
	player.fy = p.y
	player.vel = Vector2.ZERO
	_show("Teleport: (%d, %d)" % [int(p.x), int(p.y)])

func goto_point(i: int) -> void:
	if points.is_empty():
		return
	index = posmod(i, points.size())
	var pt: Dictionary = points[index]
	teleport(pt.pos)
	_show("Teleport %d/%d: %s (%d, %d)" % [index + 1, points.size(), pt.name, int(player.position.x), int(player.position.y)])

func _show(t: String) -> void:
	toast.text = t
	toast.visible = true
	_toast_t = 3.0

func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0:
			toast.visible = false

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F5:
			if points.size() <= 1 or index < 0:
				collect()   # objects may have appeared since (chests)
			goto_point(index + (-1 if e.shift_pressed else 1))
		elif e.keycode == KEY_F6 and player != null:
			_show("Player at (%d, %d)" % [int(player.position.x), int(player.position.y)])
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and player != null and GameInput.menu_mode == 0 and not get_tree().paused:
		var cam := get_viewport().get_canvas_transform().affine_inverse()
		teleport(cam * e.position, false)
