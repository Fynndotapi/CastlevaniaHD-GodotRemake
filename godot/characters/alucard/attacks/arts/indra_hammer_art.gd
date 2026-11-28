## Weapon art row 10, Indra's Light hammer (docs/attacks/art/weapon-art-alucard.md row 10, hammer 0x82568508): the Thor's Hammer object of DRA3 (DraculaThorHammer: flash disc r 48, 0.7 s of lightning
## arcs every 0.04 s with three boxes each, SE 0x7f) with the player as owner. This wrapper is the cast object the weapon walk sees: its boxes are the hammer's boxes of the current update.
## The hammer is made at the cast point (the art push position; the DRA3 offset (5 f, 0) belongs to the boss use). The charge visual (Enter push, 0.5 s sparks) is a skeleton in the doc: SKIPPED.
class_name IndraHammerArt extends AlucardCastObject

var hammer: DraculaThorHammer = null
var owner_node: Node = null

func setup_art(facing: int, point: Callable, cast_point: Vector2, p_owner: Node) -> void:
	setup_cast(facing, point, cast_point)
	owner_node = p_owner

func _ready() -> void:
	hammer = DraculaThorHammer.new()
	hammer.boss = owner_node
	hammer.position = position
	if get_parent() != null:
		get_parent().add_child(hammer)

func _update(_dt: float) -> void:
	if hammer == null or not is_instance_valid(hammer) or hammer.dead:
		finish()

func hit_rects() -> Array:
	if dead or hammer == null or not is_instance_valid(hammer):
		return []
	return hammer.hit_rects()

func finish() -> void:
	if hammer != null and is_instance_valid(hammer):
		hammer.queue_free()
	super.finish()
