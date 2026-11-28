# Shared small effects: rubble pieces and afterimages (docs/enemies/minoHD.md "Effects").
# Rubble: the exe spawn class is hidden in VMX code (not traced); stand-in = p_com00.opd "brock00..11" frames
# (frames 0..11, no anim uses them) thrown with gravity, life frand(0.2, 0.8) s (the 0x823397e8 range), fade out. INFERRED look.
# Afterimage: copy of a sprite's current frame that fades out over `life` s. INFERRED reading of 0x82233d28(0.4, 1.0, 0.1).
class_name Debris extends Sprite2D
const DIR := "res://assets/fx/common/com00"
const GRAVITY := 600.0   # INFERRED (enemy base fall rate)
static var _tex: Array = []
static var _offs: Array = []
static var _mat: ShaderMaterial = null

var vel := Vector2.ZERO
var gravity := 0.0
var life := 0.5
var age := 0.0
var alpha0 := 1.0
var spin := 0.0                  # rad/s (a shield falling off)
var floor_solid: Callable = Callable()   # optional (Vector2 -> bool): the piece rests on the first solid point below it

static func _load() -> bool:
	if not _tex.is_empty():
		return true
	if not FileAccess.file_exists(DIR + "/object.json"):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/object.json"))
	for i in 12:
		var f = data.frames[i]
		_tex.append(load(DIR + "/" + f.png))
		_offs.append(Vector2(f.ox, f.oy))
	_mat = OpdLoader.make_material(DIR)
	return true

# n pieces at pos (+ frand(-5,5) x jitter, 0x821d8f54/0x821d8700), thrown up and outward.
static func rubble(parent: Node, pos: Vector2, n: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	if parent == null or not _load():
		return out
	for i in n:
		var d := Debris.new()
		var k := rng.randi_range(0, 11)
		d.texture = _tex[k]
		d.material = _mat
		d.centered = false
		d.offset = _offs[k]
		d.position = pos + Vector2(rng.randf_range(-5.0, 5.0), 0)
		d.vel = Vector2(rng.randf_range(-80.0, 80.0), rng.randf_range(-220.0, -100.0))   # INFERRED
		d.gravity = GRAVITY
		d.life = rng.randf_range(0.2, 0.8)
		d.z_index = DrawOrder.DEBRIS
		parent.add_child(d)
		out.append(d)
	return out

# Fading copy of src's current frame (texture, offset, flip, material, global position).
static func afterimage(parent: Node, src: AnimatedSprite2D, life_s: float, alpha: float) -> Debris:
	if parent == null or src == null or src.sprite_frames == null or src.animation == "":
		return null
	var d := Debris.new()
	d.texture = src.sprite_frames.get_frame_texture(src.animation, src.frame)
	d.material = src.material
	d.centered = false
	d.offset = src.offset
	d.flip_h = src.flip_h
	d.scale = src.scale
	d.life = life_s
	d.alpha0 = alpha
	d.modulate.a = alpha
	d.z_index = src.z_index - 1
	parent.add_child(d)
	d.global_position = src.global_position
	return d

func _physics_process(dt: float) -> void:
	step(dt)

func step(dt: float) -> void:
	age += dt
	vel.y += gravity * dt
	position += vel * dt
	rotation += spin * dt
	if floor_solid.is_valid() and vel.y > 0.0 and floor_solid.call(position + Vector2(0.0, 6.0)):
		vel = Vector2.ZERO
		gravity = 0.0
		spin = 0.0
	modulate.a = alpha0 * clampf(1.0 - age / life, 0.0, 1.0)
	if age >= life:
		queue_free()
