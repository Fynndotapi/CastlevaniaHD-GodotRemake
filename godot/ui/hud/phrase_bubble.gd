# The player's speech bubble (player+0xb9c): the game's display window (GameWindow type 0, docs/menus/window-settings.md "The game window",
# MN-window-settings-11), one per player, up to 3 lines each kept 2.2 s (0x821dfc28), mode 4, offset (-20, -48) from GameWindow.head_point.
# Line text is white or black by the BG word (0x8259eeb8, also called by the bubble draw). The window closes (0.2 s into its tail) when the last line expires. Not read (INFERRED, roadmap M3/14): line placement (kept: 3 px side
# margin, stacked, newest at the bottom), the content shown only while fully open, the shape of the 0.1 s resize (linear here).
# Item pick-up lines stay in ItemPopup: which placement wins when both share the window is not traced.
class_name PhraseBubble extends Node2D
const LIFE := 2.2
const MAX_LINES := 3
const ICON := 48                       # item icon cell of a line (0x825a1ac8)
const EASE := 0.1                      # size change (0x825a1e58)
const MODE := 4
const OFFSET := Vector2(-20, -48)
const FONT_PX := 12                    # kept from before (the window font is not read), drawn in the 1080p window at x 3 = 36 px
var target: Node2D
var lines: Array = []                  # {text: String, icon: Texture2D, t: float}
var window := GameWindow.new(GameWindow.TYPE_DISPLAY)
var words := Node2D.new()
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _ease_t := EASE

static func show_for(p: Node2D, text: String) -> PhraseBubble:
	var host: Node = p.get_parent() if p.get_parent() != null else p
	var found := host.get_children().filter(func(o): return o is PhraseBubble and o.target == p and not o.is_queued_for_deletion())
	var b: PhraseBubble = found[0] if not found.is_empty() else _create(p, host)
	b.add_line(text)
	return b

static func _create(p: Node2D, host: Node) -> PhraseBubble:
	var b := PhraseBubble.new()
	b.target = p
	host.add_child(b)
	return b

func _init() -> void:
	var layer := CanvasLayer.new()
	layer.layer = GameWindow.LAYER
	add_child(layer)
	window.mode = MODE
	window.offset = OFFSET
	layer.add_child(window)
	words.draw.connect(_draw_words)
	window.content.add_child(words)

func add_line(text: String, icon: Texture2D = null) -> void:
	lines.append({"text": text, "icon": icon, "t": 0.0})
	if lines.size() > MAX_LINES:
		lines.pop_front()
	_resize()

static func line_font() -> Font:
	return ThemeDB.fallback_font

static func line_height(line: Dictionary) -> int:
	var h := ceili(line_font().get_height(FONT_PX * 3))
	return maxi(h, ICON) if line.icon != null else h

static func line_width(line: Dictionary) -> int:
	var w := ceili(line_font().get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX * 3).x)
	return w + ICON if line.icon != null else w

# width = 6 + widest line, height = sum of the line heights (0x825a1c80)
static func size_of(ls: Array) -> Vector2i:
	var w := 0
	var h := 0
	for l in ls:
		w = maxi(w, line_width(l))
		h += line_height(l)
	return Vector2i(maxi(GameWindow.MIN_SIZE.x, 6 + w), maxi(GameWindow.MIN_SIZE.y, h))

func _resize() -> void:
	_to = Vector2(size_of(lines))
	if window.is_closed():
		_from = _to
		_ease_t = EASE
		window.size = Vector2i(_to)
	else:
		_from = Vector2(window.size)
		_ease_t = 0.0
	words.queue_redraw()

func _physics_process(dt: float) -> void:
	step(dt)

func step(dt: float) -> void:
	if is_instance_valid(target):
		_advance(dt)
	else:
		queue_free()

func _advance(dt: float) -> void:
	_expire(dt)
	if lines.is_empty():
		_wind_down()
	else:
		_keep_open()
	_ease_t = minf(_ease_t + dt, EASE)
	window.size = Vector2i(_from.lerp(_to, _ease_t / EASE).round())
	window.reference = GameWindow.screen_point(self, GameWindow.head_point(target))
	window.step(dt)

func _expire(dt: float) -> void:
	var n := lines.size()
	var kept: Array = lines.map(func(l): return {"text": l.text, "icon": l.icon, "t": l.t + dt})
	lines = kept.filter(func(l): return l.t < LIFE - 1e-6)
	if lines.size() != n and not lines.is_empty():
		_resize()

# the last line is gone: the window keeps its size while it shrinks into the tail, then the node goes
func _wind_down() -> void:
	if window.is_closed():
		queue_free()
	else:
		window.close()

func _keep_open() -> void:
	if window.is_closed() or window.state == GameWindow.State.CLOSING:
		window.open()

func _draw_words() -> void:
	var y := 0
	for l in lines:
		_draw_line(l, y)
		y += line_height(l)

func _draw_line(l: Dictionary, y: int) -> void:
	var f := line_font()
	var px := FONT_PX * 3
	var h := line_height(l)
	var x := 3
	if l.icon != null:
		words.draw_texture_rect(l.icon, Rect2(x, y + (h - ICON) / 2, ICON, ICON), false)
		x += ICON
	var top := y + (h - ceili(f.get_height(px))) / 2
	words.draw_string(f, Vector2(x, top + f.get_ascent(px)), l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ActionPrompt.text_color(window.bg))
