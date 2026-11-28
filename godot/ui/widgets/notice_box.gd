# Notice box ("Loading...", also "Saving..." for the save popups batch): the title scene's box class (docs/menus/title-flow.md "Layout",
# 0x824802f8). Centre (640, 360) on 720p; size = max(text width + 64, 760) x max(text height + 160, 284) at 1080p with the text measured
# at scale 1.5 (x 2/3 here), the height grows from the centre line with p (+0x98) at 12 / s (1/12 s) and shrinks at 12 / s. Panel black
# alpha 192 (the colour index 10 of the exe is not read: INFERRED), corners = p_ui_menu0 anim 0 (top-left) / 2 (bottom-right); the
# four `ui_guid00` corner widgets are not drawn. Text style 3 (mlscv), draw scale 1.25 x 2/3 = 31.67 px, centred, white (INFERRED),
# shown only while fully open (INFERRED). Sounds: open = SE 0xe0 SE_SYS_POPUP, close from fully open = SE 0xd8 SE_SYS_CANSEL.
class_name NoticeBox extends Control
signal closed
enum State { CLOSED, OPENING, OPEN, CLOSING }
const CENTER := Vector2(640.0, 360.0)
const MIN_SIZE := Vector2(506.67, 189.33)      # 760 x 284 at 1080p x 2/3
const RATE := 12.0
const MEASURE_SCALE := 1.5
const DRAW_PX := 38.0 * 1.25 * 2.0 / 3.0       # 31.67
const FONT := "res://assets/ui/fonts/mlscv.fnt"
var text := ""
var state := State.CLOSED
var p := 0.0
var font: Font = null
var corner_ul: AnimatedSprite2D = null
var corner_dr: AnimatedSprite2D = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(FONT):
		font = load(FONT)
	if FileAccess.file_exists(PauseMenu.MENU_DIR + "/object.json"):
		corner_ul = PauseMenu.menu_sprite("a000")
		corner_dr = PauseMenu.menu_sprite("a002")
		add_child(corner_ul)
		add_child(corner_dr)
	_apply()

func box_size() -> Vector2:
	var f: Font = font if font else ThemeDB.fallback_font
	var tw := MenuList.text_width(f, text, 38) * MEASURE_SCALE
	var th := 38.0 * MEASURE_SCALE
	return Vector2(maxf(tw + 64.0, 760.0), maxf(th + 160.0, 284.0)) * (2.0 / 3.0)

func open(msg: String) -> void:
	text = msg
	state = State.OPENING
	SePlayer.play_cue("SE_SYS_POPUP")   # 0xe0
	_apply()

func close() -> void:
	if state == State.CLOSED or state == State.CLOSING:
		return
	if state == State.OPEN:
		SePlayer.play_cue("SE_SYS_CANSEL")   # 0xd8, only when it was fully open
	state = State.CLOSING

func is_open() -> bool:
	return state == State.OPEN

# the owner calls this every frame (the title scene drives it from its own advance)
func advance(dt: float) -> void:
	match state:
		State.OPENING:
			p = minf(p + RATE * dt, 1.0)
			if p >= 1.0 - 1e-6:
				p = 1.0
				state = State.OPEN
		State.CLOSING:
			p = maxf(p - RATE * dt, 0.0)
			if p <= 0.0:
				state = State.CLOSED
				closed.emit()
	_apply()

func rect_now() -> Rect2:
	var s := box_size()
	var h := s.y * p
	return Rect2(CENTER.x - s.x * 0.5, CENTER.y - h * 0.5, s.x, h)

func _apply() -> void:
	var r := rect_now()
	if corner_ul != null:
		corner_ul.position = r.position
		corner_dr.position = r.end
		corner_ul.visible = state != State.CLOSED
		corner_dr.visible = state != State.CLOSED
	queue_redraw()

func _draw() -> void:
	if state == State.CLOSED:
		return
	var r := rect_now()
	draw_rect(r, Color(0, 0, 0, 192.0 / 255.0))
	if state == State.OPEN:
		var f: Font = font if font else ThemeDB.fallback_font
		var sc := DRAW_PX / 38.0
		MenuList.draw_text(self, f, Vector2(CENTER.x, CENTER.y + 0.35 * DRAW_PX), text, 38, Color.WHITE, Vector2(sc, sc), 0.0, true)
