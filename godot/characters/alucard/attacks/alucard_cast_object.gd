## Base of Alucard's weapon cast objects (category-10 shots of docs/attacks/cast-object/): follows the owner (body centre + a fixed anchor offset), has a life
## and a box list that AlucardAttack applies every frame through the shared target walk (`casts`, `done`, the "snap" meta: weapon power / flags / re-hit).
## Subclasses override `_update` and `hit_rects`. Frees itself; `owner_point` is the host cast point (body-rect middle, 0x8246fb18).
class_name AlucardCastObject extends Node2D

var dir := 1
var age := 0.0
var dead := false
var done: Dictionary = {}
var owner_point: Callable = Callable()   # () -> Vector2 body centre of the owner
var anchor := Vector2.ZERO               # position - owner body centre at the spawn
var life := 0.0                          # seconds, 0 = until the subclass ends it
var power := 0.0                         # the weapon power of the snapshot (AttackReplay.record_object: the replay's hit power; the walk itself reads the "snap" meta)
## The weapon art objects of the second pass free themselves when their owner is removed (the Callable of the owner dies with it); the older cast objects live on.
var free_with_owner := false
var _had_owner := false

func setup_cast(facing: int, point: Callable, at: Vector2) -> void:
	dir = -1 if facing < 0 else 1
	owner_point = point
	_had_owner = point.is_valid()
	position = at
	anchor = at - (point.call() as Vector2) if point.is_valid() else Vector2.ZERO
	z_index = DrawOrder.WEAPON

func hit_rects() -> Array:
	return []

func _update(_dt: float) -> void:
	pass

func step(dt: float) -> void:
	if dead:
		return
	if free_with_owner and _had_owner and not owner_point.is_valid():
		finish()
		return
	age += dt
	_update(dt)
	if not dead and life > 0.0 and age >= life:
		finish()

func finish() -> void:
	dead = true
	queue_free()

func _follow() -> void:
	if owner_point.is_valid():
		position = (owner_point.call() as Vector2) + anchor

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))

## A static p_com00 frame sprite (frame offset applied, mirrored for dir < 0), or null without the asset.
## `palette` >= 0: the indexed material's palette row (the exe's part vt+0x6c); `additive`: blend vt+0xb8(1).
static func com00_sprite(frame: int, facing: int, palette := -1, additive := false) -> Sprite2D:
	var o := BelmontShot.opd("com00", "res://assets/fx/common/")
	if o.is_empty() or frame >= o.frames.size() or o.frames[frame].get("png") == null:
		return null
	var f: Dictionary = o.frames[frame]
	var s := Sprite2D.new()
	s.texture = load("res://assets/fx/common/com00/" + f.png)
	s.material = OpdLoader.make_material("res://assets/fx/common/com00", OpdLoader.BLEND_ADD if additive else OpdLoader.BLEND_NORMAL)
	if palette >= 0 and s.material != null:
		(s.material as ShaderMaterial).set_shader_parameter("palette_offset", palette)
	s.centered = false
	s.flip_h = facing < 0
	s.offset = Vector2(f.ox, f.oy) if facing > 0 else Vector2(-(f.ox + f.w), f.oy)
	return s
