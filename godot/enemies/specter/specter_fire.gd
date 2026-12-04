# Specter lantern fire (0x824f4fd0, 0x178 bytes, weapon object row 0x1a, vtable 0x821ed298: load 0x824f5190, init 0x824f51d8, pre-update
# 0x824f5258, update 0x824f5290). Init: sprite visible, p_spec00 anim 1 once (frames 13..20), SE 0xab SE_EN_FIRE_OUT at the point.
# Removed when the anim has stopped (sprite +0x49) or after 5 s (0x821d8700). Its boxes (+0xc0) are registered only when the owner is a
# stage object (owner +8 bit 0, the gimmick base 0x823722d8); the Specter is an enemy, so this fire is harmless (no hit box).
class_name SpecterFire extends StepSprite

const LIFE := 5.0
const SE_FIRE := 0xab
var age := 0.0
# Player owner (thrown lantern of Soma's Specter soul): the boxes are on (+0xc0 = 1); the shown frame's OPD boxes hurt, once per re-hit time.
var armed := false
var power := 0.0
var harmful := true
var dead := false

static func make(at: Vector2, frames: SpriteFrames, mat: Material) -> SpecterFire:
	var s := SpecterFire.new()
	s.sprite_frames = frames
	s.material = mat
	s.centered = false
	s.position = at
	s.z_index = DrawOrder.FRONT + 1
	return s

## What a replayed copy of the soul's fire builds (net/replay_shots.gd: the frames and the material do not cross the net).
func build_replay_look() -> void:
	sprite_frames = OpdLoader.load_object(SpecterLantern.SOUL_DIR)
	material = OpdLoader.make_material(SpecterLantern.SOUL_DIR)
	centered = false

func _ready() -> void:
	if sprite_frames == null or not sprite_frames.has_animation("a001"):
		queue_free()
		return
	sprite_frames.set_animation_loop("a001", false)
	frame_changed.connect(_place)
	animation_finished.connect(_end)
	play("a001")
	_place()
	SePlayer.play(SE_FIRE, position)

func _place() -> void:
	var o: Array = sprite_frames.get_meta("offsets")["a001"]
	if frame < o.size():
		offset = o[frame]

func _end() -> void:
	dead = true
	harmful = false
	queue_free()

func hit_rects() -> Array:
	if not armed or dead or sprite_frames == null or not sprite_frames.has_meta("frames"):
		return []
	var fr: Array = sprite_frames.get_meta("frames")
	var idx := 13 + frame   # anim 1 = frames 13..20 (p_spec00)
	if idx >= fr.size():
		return []
	var out: Array = []
	for b in fr[idx].get("boxes", []):
		out.append(Rect2(position + Vector2(float(b.x), float(b.y)), Vector2(float(b.w), float(b.h))))
	return out

func _physics_process(dt: float) -> void:
	super(dt)
	age += minf(dt, Player.DT_MAX)
	if age > LIFE:
		_end()
