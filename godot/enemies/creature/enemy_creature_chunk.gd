# The Creature's chunk piece (0x8224f498 -> 0x8231b9c8): a P_FRANK anim 0xb (FRANK0B, frames 38..45) sprite spawned by the rect burst
# emitter at the death "chunk" entry, layer 5, fading over 0.05 s; it runs itself and frees itself (outlives the owner).
class_name CreatureChunk extends Node2D

const SPR := "res://assets/enemies/frank"
static var _sf: SpriteFrames = null
static var _mat: ShaderMaterial = null

var vel := Vector2.ZERO
var life := 0.05            # 0x821bfa40 (0x8231b9c8 fade)
var _age := 0.0

static func spawn(parent: Node, at: Vector2) -> CreatureChunk:
	if parent == null or not FileAccess.file_exists(SPR + "/object.json"):
		return null
	if _sf == null:
		_sf = OpdLoader.load_object(SPR)
		_mat = OpdLoader.make_material(SPR)
	var c := CreatureChunk.new()
	c.position = at
	c.z_index = DrawOrder.EFFECT
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _sf
	s.material = _mat
	s.centered = false
	c.add_child(s)
	s.play("a011")            # FRANK0B (anim 11, frames 38..45)
	s.frame = randi() % 8
	s.offset = _sf.get_meta("offsets")["a011"][s.frame]
	parent.add_child(c)
	return c

func _physics_process(dt: float) -> void:
	position += vel * dt
	_age += dt
	var a := clampf(1.0 - _age / life, 0.0, 1.0)
	for ch in get_children():
		if ch is CanvasItem:
			ch.modulate.a = a
	if _age >= life:
		queue_free()
