# The menu scroll bar of the exe (0x823dfc60 -> ctor 0x823df978, draw 0x823dfa40; docs/menus/shared-widgets.md section 4, CONFIRMED). Art = ui_guid00 frames:
# 8 `gage` (16 x 672, the track), 9 / 10 / 11 `gage0..2` (24 x 32: thumb top cap, body, bottom cap), 12 `head` (40 x 40, origin (-20, -20): the skull).
# Drawn only when count > V. hidden = count - V; thumb T = max(32, V x L / count); offset o = (L - T) x top / hidden (1080p units; Godot x 2/3).
#   track frame 8 at (x, y) stretched to L; frame 9 at (x - 3, y + o - 16); frame 10 at (x - 3, y + o) stretched to T; frame 11 at (x - 3, y + o + T - 16);
#   skull frame 12 centred at (x + 8, y + o + T / 2). Sizes otherwise own size x 2/3 (the node's position is the track's (x, y)).
class_name BoneScroll extends Control

const DIR := "res://assets/ui/opd_menu/ui_guid00"
const FRAME_TRACK := 8
const FRAME_TOP := 9
const FRAME_BODY := 10
const FRAME_BOTTOM := 11
const FRAME_SKULL := 12
const S := 2.0 / 3.0
static var _mat: ShaderMaterial = null
static var _tex := {}

var track := TextureRect.new()
var top_cap := TextureRect.new()
var body := TextureRect.new()
var bottom_cap := TextureRect.new()
var skull := TextureRect.new()
var ready_art := false
var thumb := 0.0     # last laid out thumb length / offset (node units)
var offset := 0.0

static func available() -> bool:
	return FileAccess.file_exists(DIR + "/object.json")

# thumb length and offset for track length `length`, `count` rows, `visible_rows` shown, `top` first row; `min_thumb` = 32 in the exe's 1080p units
static func metrics(length: float, count: int, visible_rows: int, top: int, min_thumb := 32.0) -> Dictionary:
	if count <= visible_rows:
		return {"shown": false, "thumb": 0.0, "offset": 0.0}
	var hidden := count - visible_rows
	var t := maxf(min_thumb, float(visible_rows) * length / float(count))
	return {"shown": true, "thumb": t, "offset": (length - t) * float(top) / float(hidden)}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [track, top_cap, body, bottom_cap, skull]:   # children even without the art, so the five rects are freed with the bar
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
	if not available():
		return
	if _mat == null:
		_mat = OpdLoader.make_material(DIR)
	for pair in [[track, FRAME_TRACK], [top_cap, FRAME_TOP], [body, FRAME_BODY], [bottom_cap, FRAME_BOTTOM], [skull, FRAME_SKULL]]:
		var r: TextureRect = pair[0]
		var n: int = pair[1]
		if not _tex.has(n):
			_tex[n] = load("%s/frames/%03d.png" % [DIR, n])
		r.texture = _tex[n]
		r.material = _mat
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
	ready_art = true

# Lay the bar out for a track of `track_h` px (720p) at the node's origin.
func layout(track_h: float, count: int, visible_rows: int, top: int) -> void:
	var m := metrics(track_h, count, visible_rows, top, 32.0 * S)
	visible = ready_art and bool(m.shown)
	if not visible:
		return
	thumb = m.thumb
	offset = m.offset
	var cap := Vector2(24.0 * S, 32.0 * S)
	track.position = Vector2.ZERO
	track.size = Vector2(16.0 * S, track_h)
	top_cap.position = Vector2(-3.0 * S, offset - 16.0 * S)
	top_cap.size = cap
	body.position = Vector2(-3.0 * S, offset)
	body.size = Vector2(cap.x, thumb)
	bottom_cap.position = Vector2(-3.0 * S, offset + thumb - 16.0 * S)
	bottom_cap.size = cap
	var sk := Vector2(40.0, 40.0) * S
	skull.size = sk
	skull.position = Vector2(8.0 * S, offset + thumb * 0.5) - sk * 0.5
