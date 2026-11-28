# Gergoth's organ-lash projectile (state 16, class 0x824ac220, 0x330 bytes): one per update while the lash flag +0xf434 is set
# (first 1.5 s of the lash). Power ATK x 0.5 and attack flags 0x40000001 are from the exe (vt+0x6c of the boss); the speed
# base 192 x frand(0.5, 1) is the ctor argument. Speed unit, life, box size and the sweep direction are INFERRED (the
# projectile's own update is not decoded). Same interface as the other enemy shots (harmful, dead, atk, flags, hit_rects()).
class_name EnemyGergothSpit extends Node2D
const LIFE := 1.0
const BOX := 14.0

var vel := Vector2.ZERO
var atk := 0.0
var flags := 0x40000001
var harmful := true
var dead := false
var age := 0.0

func _ready() -> void:
	z_index = 5

func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	if dead:
		return
	age += dt
	position += vel * dt
	queue_redraw()
	if age >= LIFE:
		harmful = false
		dead = true
		visible = false
		queue_free()

func cancel() -> void:   # owner died
	harmful = false
	dead = true
	visible = false
	queue_free()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(0.7, 0.15, 0.25, 0.8))   # stand-in look (art not built)

func hit_rects() -> Array:
	if not harmful or dead:
		return []
	return [Rect2(position - Vector2(BOX, BOX) * 0.5, Vector2(BOX, BOX))]
