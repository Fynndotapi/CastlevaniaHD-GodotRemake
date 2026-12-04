# In-game debug mode (docs/DEBUG_MODE.md): collision / box overlay + text panel. F3 toggles; `--debug` starts it on.
# Read-only: it only reads the nodes of the running stage, no gameplay side effects; when off nothing is processed or drawn.
# Box convention: any node under StageObjects / the player may define `debug_boxes() -> [{rect: Rect2, kind: String}]`
# (kinds below); otherwise the existing APIs are used: hurt_boxes/contact_boxes (EnemyBase), hit_rects, hurt_rect, rect, area, use_rect, box(i).
class_name DebugOverlay extends Node2D
const KINDS := {   # kind -> [colour, legend text]
	"solid": [Color(0.9, 0.2, 0.2), "solid tile / solid mover"],
	"oneway": [Color(0.3, 0.6, 1.0), "one-way (jump-through) floor"],
	"hurt": [Color(0.2, 1.0, 0.3), "hurt / body box (takes hits)"],
	"attack": [Color(1.0, 0.1, 0.8), "attack / contact box (deals damage)"],
	"pickup": [Color(1.0, 0.9, 0.1), "pickup"],
	"trigger": [Color(0.2, 0.9, 1.0), "trigger / gimmick / breakable box"],
	"zone": [Color(0.7, 0.5, 1.0), "set.dat spawn zone"],
	"probe": [Color(1.0, 1.0, 1.0), "enemy feet probe (BodyProbe.on_floor): standing"],
	"probe_air": [Color(1.0, 0.5, 0.0), "enemy feet probe: no floor (falling)"],
}
static var enabled_default := "--debug" in OS.get_cmdline_user_args() or "--debug" in OS.get_cmdline_args()
static var _persist := enabled_default   # survives stage reloads
var hit: StageHit
var objs: StageObjects
var player: Node2D
var on := false
var layer: CanvasLayer
var panel: Label
var legend: Label
var _boxes: Array = []   # [{rect, kind}] collected this frame
var _lines: Array = []   # [from, to] enemy -> target
var perf: PerfReadout   # frame-time readout (Shift+F3 alone; its line is shown in this panel too)

static func create(p_hit: StageHit, p_objs: StageObjects, p_player: Node2D) -> DebugOverlay:
	var d := DebugOverlay.new()
	d.hit = p_hit
	d.objs = p_objs
	d.player = p_player
	d.z_index = 100
	d.name = "DebugOverlay"
	d.layer = CanvasLayer.new()
	d.layer.layer = 100
	d.add_child(d.layer)
	d.panel = d._label(Vector2(8, 8))
	d.legend = d._label(Vector2(8, 0))
	d.legend.anchor_top = 1.0
	d.legend.anchor_bottom = 1.0
	d.legend.grow_vertical = Control.GROW_DIRECTION_BEGIN
	d.legend.offset_top = -8.0
	var lt := ""
	for k in KINDS:
		lt += "%s: %s\n" % [k, KINDS[k][1]]
	d.legend.text = lt.strip_edges()
	d.perf = PerfReadout.create()
	d.add_child(d.perf)
	d.set_on(_persist)
	return d

func _label(pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	layer.add_child(l)
	return l

func set_on(v: bool) -> void:
	on = v
	_persist = v
	visible = v
	layer.visible = v
	set_process(v)
	if not v:
		_boxes.clear()
		_lines.clear()

# Godot turns processing on at READY for any script with _process, undoing set_on(false) from create(): the hidden overlay then
# collected every box each frame (~3.3 ms per rendered frame on desktop, M6/01 web rendering). Re-apply the state here.
func _ready() -> void:
	set_process(on)

func toggle() -> void:
	set_on(not on)

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F3 and not e.shift_pressed:   # Shift+F3 = PerfReadout alone
		toggle()

func _process(_dt: float) -> void:
	collect()
	panel.text = status_text()
	queue_redraw()

# ---- box collection (public so the headless test can call it without a viewport) ----
func collect() -> void:
	_boxes.clear()
	_lines.clear()
	if objs == null:
		return
	if hit != null:
		for m in hit.movers:
			if is_instance_valid(m) and m.active():
				_add(m.rect(), "solid" if m.solid_kind() else "oneway")
	for z in objs.zones:
		_add(Rect2(z.z.x0, z.z.y0, maxf(z.z.x1 - z.z.x0, 2.0), maxf(z.z.y1 - z.z.y0, 2.0)), "zone")
	var seen := {}
	_scan(objs, seen)
	if player != null and is_instance_valid(player):
		_scan(player, seen)
	for p in objs.pickups:
		if is_instance_valid(p) and not p.done:
			_add(p.pick_rect(), "pickup")
	for e in objs.all_enemies():
		if is_instance_valid(e) and not e.removed and e.visible and objs.session != null:
			var t = objs.session.nearest_player(e.position)
			if t != null:
				_lines.append([e.position + Vector2(0, -16), t.position + Vector2(0, -20)])

# A box is a Rect2 or a HitQuad (turned frame box: bone pillars, Spittle Bone ...); a quad keeps its corners for drawing, "rect" = its bounds.
func _add(r, kind: String) -> void:
	if r is HitCircle:
		_boxes.append({"rect": r.bounds(), "kind": kind, "center": r.center, "radius": r.radius})
		return
	if r is HitQuad:
		var q: HitQuad = r
		if q.pts.size() >= 3:
			_boxes.append({"rect": q.bounds(), "kind": kind, "pts": q.pts})
		return
	if r is Rect2 and (r.size.x > 0.0 or r.size.y > 0.0):
		_boxes.append({"rect": r, "kind": kind})

func _scan(n: Node, seen: Dictionary) -> void:
	for c in n.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is Node2D and not seen.has(c):
			seen[c] = true
			_node_boxes(c)
		_scan(c, seen)

func _node_boxes(n: Node2D) -> void:
	if n.has_method("debug_boxes"):
		for b in n.debug_boxes():
			_add(b.rect, b.kind)
		return
	if n is Player:
		_add(n.body_rect(), "hurt")
		var ar = n.attack_rect()
		if ar != null:
			_add(ar, "attack")
		return
	if n is CharacterAttack:
		for r in n.boxes():
			_add(r, "attack")
		return
	if n is EnemyBase:
		if n.removed:
			return
		for r in n.hurt_shapes():
			_add(r, "hurt")
		for r in n.contact_shapes():
			_add(r, "attack")
		if n.hit != null:   # the feet point the shared floor probe tests (task 65)
			_add(Rect2(n.position - Vector2(1, 1), Vector2(3, 3)), "probe" if BodyProbe.on_floor(n.hit.point, n.position) else "probe_air")
		_shots(n)
		return
	if n is StageObjects.Candle:
		if not n.broken:
			_add(n.hurt_rect(), "trigger")
		return
	if n is Pickup:
		return   # drawn from objs.pickups
	if n is StageMover:
		return   # drawn as a solid / one-way mover
	_shots(n)
	for m in ["hurt_rect", "area", "use_rect"]:
		if n.has_method(m):
			_add(n.call(m), "trigger")
	if n.has_method("rect") and not (hit != null and n in hit.movers):
		_add(n.rect(), "trigger")
	if n.has_method("box") and "mirrors" in n:
		for i in n.mirrors.size():
			_add(n.box(i), "trigger")

func _shots(n: Node2D) -> void:
	if n.has_method("hit_rects"):
		for r in n.hit_rects():
			_add(r, "attack")

func boxes() -> Array:
	return _boxes

func kinds_present() -> Dictionary:
	var k := {}
	for b in _boxes:
		k[b.kind] = k.get(b.kind, 0) + 1
	return k

func status_text() -> String:
	var s := "DEBUG (F3)  FPS %d\n" % Engine.get_frames_per_second()
	var p = player
	if p != null and is_instance_valid(p):
		var room := hit.room_at(int(p.position.x) >> 4, (int(p.position.y) - 1) >> 4) if hit != null else -1
		var inv: bool = p.damage != null and p.damage.invincible()
		s += "pos %.1f, %.1f  ground %s  anim %s\n" % [p.position.x, p.position.y, p.on_ground, p.cur_anim]
		s += "HP %.0f/%.0f  hurt_t %.2f  invincible %s\n" % [p.hp, p.max_hp if "max_hp" in p else 0.0, p.hurt_t, inv]
		s += "room %d  facing %d\n" % [room, p.facing]
	var alive := 0
	if objs != null:
		for e in objs.all_enemies():
			if is_instance_valid(e) and not e.removed:
				alive += 1
	s += "enemies %d  boxes %d" % [alive, _boxes.size()]
	if perf != null and perf.text != "":
		s += "\n" + perf.text
	return s

# ---- drawing (world space; only tiles in view) ----
func _draw() -> void:
	if not on:
		return
	if hit != null:
		_draw_tiles()
	for b in _boxes:
		var c: Color = KINDS[b.kind][0]
		if b.has("radius"):
			draw_circle(b.center, b.radius, Color(c, 0.18))
			draw_arc(b.center, b.radius, 0.0, TAU, 64, c, 1.0)
			continue
		if b.has("pts"):
			var pts: PackedVector2Array = b.pts
			if Geometry2D.triangulate_polygon(pts).size() > 0:   # skip degenerate (zero-area) quads, draw_colored_polygon errors on them
				draw_colored_polygon(pts, Color(c, 0.18))
			var loop := pts.duplicate()
			loop.append(pts[0])
			draw_polyline(loop, c, 1.0)
			continue
		draw_rect(b.rect, Color(c, 0.18), true)
		draw_rect(b.rect, c, false, 1.0)
	for l in _lines:
		draw_line(l[0], l[1], Color(1, 1, 1, 0.35), 1.0)

func _view_rect() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(0, 0, 1e6, 1e6)
	return (vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect())

func _draw_tiles() -> void:
	var v := _view_rect()
	var x0 := maxi(int(floor(v.position.x / 16.0)), 0)
	var y0 := maxi(int(floor(v.position.y / 16.0)), 0)
	var x1 := mini(int(ceil(v.end.x / 16.0)), hit.w - 1)
	var y1 := mini(int(ceil(v.end.y / 16.0)), hit.h - 1)
	var cs: Color = KINDS["solid"][0]
	var co: Color = KINDS["oneway"][0]
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			var t := hit.type_at(tx, ty)
			if t == 0:
				continue
			var o := Vector2(tx * 16, ty * 16)
			if t == 3:
				draw_rect(Rect2(o, Vector2(16, 16)), Color(cs, 0.28), true)
				draw_rect(Rect2(o, Vector2(16, 16)), Color(cs, 0.6), false, 1.0)
			elif StageHit.is_oneway(t):
				draw_line(o, o + Vector2(16, 0), co, 2.0)
			elif (t & 0x40) != 0:
				var pts: PackedVector2Array
				match t & 0x47:
					0x41: pts = [o, o + Vector2(0, 16), o + Vector2(16, 16)]   # solid ly >= lx
					0x45: pts = [o + Vector2(16, 0), o + Vector2(0, 16), o + Vector2(16, 16)]
					0x43: pts = [o, o + Vector2(16, 0), o + Vector2(16, 16)]
					0x47: pts = [o, o + Vector2(16, 0), o + Vector2(0, 16)]
					_: pts = []
				if pts.size() == 3:
					draw_colored_polygon(pts, Color(cs, 0.35))
			else:
				draw_rect(Rect2(o, Vector2(16, 16)), Color(1, 0.5, 0.1, 0.25), false, 1.0)   # other flags (walls from below etc.)
