# Specter lantern shard (0x824f5300, 0x9c bytes on the effect heap, vtable 0x821ed330: update 0x824f5618, draw 0x824f5758). Sprite
# data/opd/common/p_com00.opd frame rand[5, 11) ("brock05".."brock10"), scale 0.3 (vt+0x50), at the break point + (frand(-3, 3),
# -frand(2, 6)); velocity = (cos a, sin a) x 100 with a = frand(10, 14) x pi/8 (an upward 90 deg fan, 0x821df6e0, 0x821c4464).
# Update: age += dt, gone past 0.3 s (0x821c1240); vy += 588 dt (0x821df910); pos += v dt. Draw colour = white, alpha 255 - 850 x age
# (0xffffff00 - int(850 age - 255), 0x821df7d4 / 0x821df7cc). Frees itself.
class_name SpecterShard extends Sprite2D

const DIR := "res://assets/fx/common/com00"
const LIFE := 0.3
const SPEED := 100.0
const GRAVITY := 588.0114135742188
const SCALE := 0.3
static var _mat: Material = null

var vel := Vector2.ZERO
var age := 0.0

static func make(at: Vector2) -> SpecterShard:
	var s := SpecterShard.new()
	var fr := randi() % 6 + 5
	var p := DIR + "/frames/%03d.png" % fr
	if ResourceLoader.exists(p):
		s.texture = load(p) as Texture2D
		if _mat == null and FileAccess.file_exists(DIR + "/object.json"):
			_mat = OpdLoader.make_material(DIR)
		s.material = _mat
	s.centered = true   # frames 5..10: 16 x 16 at (-8, -8)
	s.scale = Vector2(SCALE, SCALE)
	s.z_index = DrawOrder.FRONT + 1
	s.position = at + Vector2(randf_range(-3.0, 3.0), -randf_range(2.0, 6.0))
	var a := randf_range(10.0, 14.0) * (PI / 8.0)
	s.vel = Vector2(cos(a), sin(a)) * SPEED
	return s

func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	age += dt
	if age > LIFE:
		queue_free()
		return
	vel.y += GRAVITY * dt
	position += vel * dt
	modulate.a = clampf(float(-int(850.0 * age - 255.0)) / 255.0, 0.0, 1.0)   # alpha byte = -int(850 age - 255)
