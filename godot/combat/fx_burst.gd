# Burst emitter 0x82228780 (vtable 0x821e0810; base 0x8222b568, update 0x8222b380, spawn 0x8222b4a8, position 0x8222a730 -> 0x8222b658): spawns `count` objects
# over `duration` s at the centre of a disc of `radius` px. The first at once, then one every duration / (count - 1) (count < 2: only the first). Each object sits at
# a uniform random point of the disc (angle rand(0, 2 pi), radius sqrt(rand(0, r^2)), 0x8222b658). The emitter is removed once its count is spent; the
# spawned objects are children of the same parent and run themselves (an effect updated by its enemy froze on screen once the enemy was removed, V 2026-10-30).
# Rect variant (vtable 0x821e0960, base 0x8222b9b8, position 0x8222ba98): the objects sit at the emitter point + (rand(-hw, hw), rand(-5, 5)) and the emitter point
# itself moves with `drift` px/s (the part effects of the Man-eating Plant sweep the box from its top edge to its bottom edge).
# `make` is a Callable(pos: Vector2) -> void that creates one object (the factory pointer at emitter +0x4c).
class_name FxBurst extends Node2D

var make: Callable = Callable()
var radius := 0.0
var duration := 0.5
var count := 1
var box_half := Vector2.ZERO     # rect variant when x > 0
var drift := Vector2.ZERO
var _spawned := 0
var _acc := 0.0
var _rng := RandomNumberGenerator.new()

static func start(parent: Node, at: Vector2, radius_px: float, dur: float, n: int, factory: Callable, half := Vector2.ZERO, move := Vector2.ZERO) -> FxBurst:
	if parent == null:
		return null
	var b := FxBurst.new()
	b.position = at
	b.radius = radius_px
	b.duration = dur
	b.count = n
	b.make = factory
	b.box_half = half
	b.drift = move
	b._rng.randomize()
	parent.add_child(b)
	b._spawn()   # 0x8222b380: the first object when the accumulator is 0
	return b

# Rect emitter: x spread +-half width, y spread +-5 (0x821d8700), emitter point from the top-centre of the box moving down over the duration.
static func start_rect(parent: Node, top_centre: Vector2, half_width: float, down_speed: float, dur: float, n: int, factory: Callable) -> FxBurst:
	var b := start(parent, top_centre, 0.0, dur, n, factory, Vector2(half_width, 5.0), Vector2(0.0, down_speed))
	return b

func _spawn() -> void:
	if _spawned >= count:
		return
	_spawned += 1
	var at := position
	if box_half.x > 0.0:
		at += Vector2(_rng.randf_range(-box_half.x, box_half.x), _rng.randf_range(-box_half.y, box_half.y))
	else:
		var a := _rng.randf_range(0.0, TAU)
		at += Vector2(cos(a), sin(a)) * sqrt(_rng.randf_range(0.0, radius * radius))
	if make.is_valid():
		make.call(at)

func _physics_process(dt: float) -> void:
	position += drift * dt
	if count >= 2:
		var step := duration / float(count - 1)
		_acc += dt
		while _acc >= step and _spawned < count:
			_acc -= step
			_spawn()
	if _spawned >= count:
		queue_free()
