# Malachi scythe ("evil" child object, ctor 0x822decc0, vtable 0x821e34b8; docs/enemies/evil.md "Shots"). A spinning scythe the Malachi
# throws: it appears (anim 7), moves to anim 8, then when released (+0xac) falls under gravity with a spin and fades. The damage is carried by
# the Malachi's weapon shot 0x824c85c0 (base 0x82534a18 row 0xf), a separate object; this is the visible scythe.
# Rule 9: NOT breakable -- the child update 0x822dee60 has no hit response (no +0x16d read); it only falls and fades. The weapon shot's
# breakability is open (not traced).
class_name EvilScythe extends Node2D

const GRAVITY := 300.0                   # INFERRED (the fall field +0x50 -= +0x8 per frame; +0x8 read as a rate)
const SPIN := 6.2831854820251465         # 2 pi (INFERRED from +0x4c += +0x8 x 0.5)
const FADE := 255.0

var vel := Vector2.ZERO
var spin := 0.0
var alpha := 1.0
var dead := false
var face_left := false
var sf: SpriteFrames
var mat: Material
var spr := AnimatedSprite2D.new()

static func make(at: Vector2, left: bool, frames: SpriteFrames, material: Material) -> EvilScythe:
	var s := EvilScythe.new()
	s.face_left = left
	s.position = at
	s.sf = frames
	s.mat = material
	s.spr.sprite_frames = frames
	s.spr.material = material
	s.spr.centered = false
	s.spr.scale.x = -1.0 if left else 1.0
	s.add_child(s.spr)
	s.play(7)   # A_EVIL7, the scythe
	return s

func play(anim: int) -> void:
	var n := "a%03d" % anim
	if sf == null or not sf.has_animation(n):
		return
	sf.set_animation_loop(n, true)
	spr.play(n)
	_snap()

func _snap() -> void:
	if sf == null or not sf.get_meta("offsets").has(spr.animation):
		return
	spr.position = sf.get_meta("offsets")[spr.animation][spr.frame]

# Released by the cast state: the scythe falls, spins, and fades.
func release(dir_x: float) -> void:
	vel = Vector2(dir_x * 90.0, 0.0)   # 0x821dab1c = 90
	play(8)   # A_EVIL8

func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	if dead:
		return
	vel.y += GRAVITY * dt
	position += vel * dt
	spin += SPIN * dt
	alpha = maxf(alpha - 2.0 * dt, 0.0)
	spr.rotation = spin * (-1.0 if face_left else 1.0)
	modulate.a = alpha
	_snap()

func free_now() -> void:
	dead = true
	visible = false
	queue_free()
