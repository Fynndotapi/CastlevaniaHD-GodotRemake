# Splash drop of DLL_FCfishman (docs/enemies/DLL_FCfishman.md "Effects"). One 0x58-byte effect record of the DLL vector +0x17c, built by 0x88912b08 (3 per splash)
# and consumed by the host 0x82259bf0 into the effect object 0x821e08c8: sprite = the fishman's own OPD (string 0x88901d5c), anim 4 "shibuki", layer 5,
# position (x, y - 16) of the fish, velocity (24, -250) / (48, -120) / (-48, -120) (table 0x88901dc0), acceleration (0, 500) (static 0x8893147c), life mode 4 with
# a duration of 1.0 s (`Function_822338E0(1.0, obj, 4)`: scale 1 -> 1, no fade), hold flag +0x68 = 1 (the anim end does not end it). Base update 0x822285a8: pos += v dt,
# v += a dt. The drop frees itself after 1.0 s (it is a child of the stage, not of the fish, so it also survives the fish).
class_name FishmanDrop extends Node2D
const DIR := "res://assets/enemies_dlc/02/dll_fcfishman/fcfishman"
const ANIM := "a004"
const LIFE := 1.0              # record +0x44 (mode 4 duration)
const ACCEL := Vector2(0.0, 500.0)
const VELOCITIES := [Vector2(24.0, -250.0), Vector2(48.0, -120.0), Vector2(-48.0, -120.0)]   # 0x88901dc0..0x88901dd4

var vel := Vector2.ZERO
var age := 0.0
var spr := AnimatedSprite2D.new()

static func splash(parent: Node, at: Vector2) -> Array:   # 0x88912b08: three drops at (x, y - 16)
	var out := []
	for v in VELOCITIES:
		var d := FishmanDrop.new()
		d.vel = v
		d.position = at + Vector2(0.0, -16.0)
		parent.add_child(d)
		out.append(d)
	return out

func _ready() -> void:
	z_index = DrawOrder.EFFECT
	var sf := OpdLoader.load_object(DIR)
	sf.set_animation_loop(ANIM, true)
	spr.sprite_frames = sf
	spr.material = OpdLoader.make_material(DIR)
	spr.centered = false
	spr.offset = sf.get_meta("offsets")[ANIM][0]
	add_child(spr)
	spr.play(ANIM)

func _physics_process(dt: float) -> void:
	position += vel * dt
	vel += ACCEL * dt
	age += dt
	if age >= LIFE:
		queue_free()
