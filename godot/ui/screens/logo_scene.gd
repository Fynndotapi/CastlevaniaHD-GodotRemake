# Boot logo scene (exe ctor 0x8247db40, update 0x8247ddb8; docs/menus/title-flow.md): `logo1080_dxt1` is always drawn, `ESRB` on top of it
# only in North America (game region 1) until its second fade-in. Timeline (fade = scene fader, black <-> picture, 0.5 s):
# North America: fade in 0.5, ESRB hold 4.0, fade out 0.5, fade in 0.5, logo1080 hold 3.0, fade out 0.5, done at 9.0 s;
# every other region: fade in 0.5, logo1080 hold 3.0, fade out 0.5, done at 4.0 s. No button is read, so it cannot be skipped.
# REGION: the game region the console would report (1 = North America, -1 = Europe / other). V chooses it later; it only flips this const.
# Timeline is a pure function (`phase`) so the test can check the exact times.
class_name LogoScene extends CanvasLayer
signal finished
const REGION := -1
const FADE := 0.5
const HOLD_ESRB := 4.0
const HOLD_LOGO := 3.0
const LOGOS := ["res://assets/ui/arc/seq_logo/logo1080_dxt1.png", "res://assets/ui/arc/seq_logo/ESRB.png"]
var t := 0.0
var done := false
var _bg := ColorRect.new()
var _pic := TextureRect.new()
var _esrb := TextureRect.new()
var _fade := ColorRect.new()

static func total(region := REGION) -> float:
	return (FADE + HOLD_ESRB + FADE + FADE + HOLD_LOGO + FADE) if region == 1 else (FADE + HOLD_LOGO + FADE)

# {esrb: ESRB drawn on top, black: fade overlay alpha 0..1 (1 = black), done: bool} at time t; logo1080 is always drawn
static func phase(time: float, region := REGION) -> Dictionary:
	var done_t := total(region)
	var black := 0.0
	var esrb := false
	if region == 1:
		esrb = time < FADE + HOLD_ESRB + FADE
		if time < FADE:
			black = 1.0 - time / FADE
		elif time < FADE + HOLD_ESRB:
			black = 0.0
		elif time < FADE + HOLD_ESRB + FADE:
			black = (time - FADE - HOLD_ESRB) / FADE
		elif time < FADE + HOLD_ESRB + FADE + FADE:
			black = 1.0 - (time - FADE - HOLD_ESRB - FADE) / FADE
		elif time < done_t - FADE:
			black = 0.0
		else:
			black = minf((time - (done_t - FADE)) / FADE, 1.0)
	else:
		if time < FADE:
			black = 1.0 - time / FADE
		elif time < FADE + HOLD_LOGO:
			black = 0.0
		else:
			black = minf((time - FADE - HOLD_LOGO) / FADE, 1.0)
	return {"logo": 0, "esrb": esrb, "black": black, "done": time >= done_t}

func _ready() -> void:
	layer = 40
	var r := Control.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	_bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.add_child(_bg)
	for p in [_pic, _esrb]:
		p.set_anchors_preset(Control.PRESET_FULL_RECT)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.add_child(p)
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.add_child(_fade)
	_apply()

func _process(dt: float) -> void:
	advance(dt)

func advance(dt: float) -> void:
	if done:
		return
	t += dt
	_apply()
	if phase(t).done:
		done = true
		finished.emit()

func _apply() -> void:
	var p := phase(t)
	if ResourceLoader.exists(LOGOS[0]):
		_pic.texture = load(LOGOS[0])
	if ResourceLoader.exists(LOGOS[1]):
		_esrb.texture = load(LOGOS[1])
	_esrb.visible = p.esrb
	_fade.color.a = p.black
