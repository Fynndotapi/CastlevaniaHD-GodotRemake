# Minotaur death flame (class vtable 0x821e48b8, 200 B, a p_com00 effect object on base 0x82233840; docs/enemies/minoHD.md "Death flames").
# One per frame of death sub 1 (0x8233b450) at part 0 + (0, 30); ctor 0x8233b5b0: anim +0x66 = rand(0, 3) (ani_fire00..02), depth term
# +0xbc = n x 0.1 (n = flames made so far); start 0x8233b6c8: scale 1.5, rise speed +0xb8 = 70, +0xbc += 0.1; update 0x8233b870 (CONFIRMED):
# t += dt; x = start x + 30 sin(16 t); y += -1 x 70 x dt; alpha 0 -> 255 at 400 / s, then once t > 0.6 s 255 -> 0 at 400 / s, removed at 0.
# Not read: the sprite's three angles (+0x30 = 0, +0x34 = spin += t x dt x 70 x 0.25, +0x38 = atan2(-1, 30 sin 16 t)) and blend +0x58 = 6 in
# the frame draw 0x823d2648, the depth swing (+0xbc x cos(spin) x 0.5): drawn unrotated, above the body (roadmap ENEMY_ROUTINES).
class_name MinoFlame extends StepSprite

const SWAY := 30.0          # 0x821bfa84
const SWAY_W := 16.0        # 0x821bdd38
const RISE := 70.0          # +0xb8 = 0x821c4510
const ALPHA_RATE := 400.0   # 0x821eb7e0
const HOLD := 0.6           # 0x821c5144
const SCALE := 1.5          # 0x821c67c8

static var _sf: SpriteFrames = null
static var _mat: ShaderMaterial = null
var t := 0.0                # +0xa4
var x0 := 0.0               # +0x94
var a := 0.0                # +0xa8
var full := false           # +0xc4

static func spawn(parent: Node, at: Vector2, anim: int) -> MinoFlame:
	if parent == null or not FileAccess.file_exists(FxSprite.DIR + "/object.json"):
		return null
	if _sf == null:
		_sf = OpdLoader.load_object(FxSprite.DIR)
		_mat = OpdLoader.make_material(FxSprite.DIR)
	var s := MinoFlame.new()
	s.sprite_frames = _sf
	s.material = _mat
	s.centered = false
	s.position = at
	s.x0 = at.x
	s.scale = Vector2.ONE * SCALE
	s.z_index = DrawOrder.EFFECT
	s.modulate.a = 0.0
	var n := "a%03d" % anim
	_sf.set_animation_loop(n, true)
	parent.add_child(s)
	s.frame_changed.connect(s._place)
	s.play(n)
	s._place()
	return s

func _place() -> void:
	offset = sprite_frames.get_meta("offsets")[animation][frame]

func _physics_process(dt: float) -> void:
	super(dt)
	if dt == 0.0:
		return
	t += dt
	position = Vector2(x0 + sin(t * SWAY_W) * SWAY, position.y - RISE * dt)
	if not full:
		a += dt * ALPHA_RATE
		if a > 255.0:
			a = 255.0
			full = true
	elif t > HOLD:
		a -= dt * ALPHA_RATE
		if a < 0.0:
			queue_free()
			return
	modulate.a = a / 255.0
