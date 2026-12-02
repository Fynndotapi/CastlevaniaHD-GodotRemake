# Soma's Spittle Bone soul: a skull that circles once at Soma and sprays flames. Class 0x82546448 (pool 0x19c, vtable 0x821f00d8),
# dispatcher 0x82488ae8 case 0xb; docs/SOULS.md. CONFIRMED (code + VMX decode, 2026-10-23), s = facing sign, o = Soma's cast point each frame:
#  skull (harmless, sprite p_es00): angle a += 2*pi*1.7 * dt (0x8292dee8, set by the static init 0x82852c80), removed at a > 2*pi (0.588 s);
#  pos = (o.x + 25 s cos(a/2), o.y - 14) (0x82546768); every 0.02 s a flame; SE 0x6c every 0.12 s (0x82546ad8).
#  flame 0x82546bc8 (pool 0x17c, vtable 0x821f0170, sprite p_com00 anim 5): a' = a + pi facing left, -a facing right;
#  pos = skull + 30 (sin a', cos a'); v = 30 (sin b, cos b), b = a' - pi/8, no gravity; life = frand(1.6, 2.0) + 0.1 * type,
#  alpha 1 - age/life, removed at age > life (cap 10 s); harmful while age < 0.8 life; box 8x8 centred (0x82546ea0, half 4).
#  Damage: base 0x82534a18(cat 0, id 0xb, type) = soul damage. Gaps: skull/flame draw (sprite frames, rotation) INFERRED;
#  the facing-left formula is the code's (a point mirror, not a left-right mirror), V check open.
class_name SomaSoulSpittle extends Node2D
const SPIN := TAU * 1.7
const EMIT := 0.02            # 0x821c2cb4
const SE_EVERY := 0.12        # 0x821c5bf0
const COM_DIR := "res://assets/fx/common/com00"

var s := 1.0
var level := 1
var power := 0.0
var angle := 0.0
var emit_t := 0.0
var se_t := 0.0
var dead := false
var follow: Callable = Callable()   # -> Soma's cast point
var on_shot: Callable = Callable()
var rng := RandomNumberGenerator.new()
var origin := Vector2.ZERO
var flames := 0

func setup_soul(p_level: int, p_facing: int, dmg: float) -> void:
	level = p_level
	s = -1.0 if p_facing < 0 else 1.0
	power = dmg

func place(o: Vector2) -> void:
	origin = o
	_track()

func _track() -> void:
	if follow.is_valid():
		origin = follow.call()
	position = Vector2(origin.x + 25.0 * s * cos(angle * 0.5), origin.y - 14.0)

func _ready() -> void:
	var spr := ShotSprite.make("res://assets/fx/skill/es/es00", 3)
	add_child(spr)
	z_index = 5

func step(dt: float) -> void:
	if dead:
		return
	angle += SPIN * dt   # update 0x82546ad8
	if angle > TAU:
		dead = true
		queue_free()
		return
	se_t += dt
	if se_t >= SE_EVERY:
		se_t = 0.0
		Player.attack_se(self, 0x6c, position)
	_track()             # vt+0x14 0x82546768
	emit_t += dt
	if emit_t >= EMIT:
		emit_t = 0.0
		_emit()

func _emit() -> void:
	var a2 := angle + PI if s < 0 else -angle
	var f := Flame.new()
	f.position = position + 30.0 * Vector2(sin(a2), cos(a2))
	var b := a2 - PI / 8.0
	f.vel = 30.0 * Vector2(sin(b), cos(b))
	f.life = rng.randf_range(1.6, 2.0) + 0.1 * (level - 1)
	f.power = power
	flames += 1
	if on_shot.is_valid():
		on_shot.call(f)

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))

func hit_rects() -> Array:
	return []

func remove() -> void:
	pass

class Flame extends Node2D:
	var vel := Vector2.ZERO
	var life := 1.6
	var age := 0.0
	var power := 0.0
	var dead := false
	var spr: Sprite2D = null
	func _ready() -> void:
		spr = ShotSprite.make(SomaSoulSpittle.COM_DIR, 12)   # ani_fire05 first frame (INFERRED: anim not stepped)
		add_child(spr)
		z_index = 5
	func step(dt: float) -> void:
		if dead:
			return
		age += dt
		position += vel * dt
		if spr:
			spr.modulate.a = clampf(1.0 - age / life, 0.0, 1.0)
		if age > life or age > 10.0:
			dead = true
			queue_free()
	func _physics_process(dt: float) -> void:
		step(minf(dt, Player.DT_MAX))
	func hit_rects() -> Array:
		if dead or age >= life * 0.8:
			return []
		return [Rect2(position - Vector2(4, 4), Vector2(8, 8))]
	func remove() -> void:
		pass
