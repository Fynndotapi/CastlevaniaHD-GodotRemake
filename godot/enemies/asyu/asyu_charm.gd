# Astarte's charm effect on a caught player (0x82266a00, vtable 0x821e1d88, update 0x82266b30; docs/enemies/asyu.md Stage C7b, CONFIRMED):
# p_asyu anim 3 (small heart, looping) at the player point + (0, -32), layer 5, depth 25000, following the player; it throws kirakira sparkles
# (anim 4 / 5 at its point + frand(-10, 10) per axis, acceleration (0, -300), life 0.7 s fading, depth 24999) at an interval lerp(0.03, 0.8, age / life);
# life = hold time + 5.96 s; freed when the hold ends (the owner frees it). Visual only (rule 9: no box).
# The catch's other object 0x8225e028 is the charm input controller (walks the held player at another player): solo has no other player, so the
# input stays 0 (EnemyAsyu.catch_player zeroes it); the co-op behaviour is roadmap M5.
class_name AsyuCharm extends Node2D

const OFS := Vector2(0, -32)
const SPARK_ACC := Vector2(0, -300)
const SPARK_LIFE := 0.7
const IV0 := 0.03
const IV1 := 0.8

var player: Node2D = null
var life := 1.0
var age := 0.0
var _acc := 0.0
var heart: FxSprite = null

static func make(p: Node2D, life_s: float) -> AsyuCharm:
	var c := AsyuCharm.new()
	c.player = p
	c.life = life_s
	c.z_as_relative = false
	c.z_index = DrawOrder.layer_depth(5, 25000.0)
	return c

func _ready() -> void:
	_follow()
	heart = FxSprite.spawn_from(self, AsyuFx.frames(), AsyuFx.material(), 3, Vector2.ZERO, true)
	if heart != null:
		heart.z_as_relative = true
		heart.z_index = 0

func _follow() -> void:
	if player != null and is_instance_valid(player):
		global_position = player.to_global(OFS)

func _physics_process(dt: float) -> void:
	_follow()
	age += dt
	var iv := lerpf(IV0, IV1, clampf(age / life, 0.0, 1.0))
	_acc += dt
	while _acc >= iv:
		_acc -= iv
		var at := to_global(Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)))
		var par := get_parent()
		AsyuFx.kira(par, (par as Node2D).to_local(at) if par is Node2D else at, SPARK_ACC, SPARK_LIFE, DrawOrder.layer_depth(5, 24999.0))
	if age >= life:
		queue_free()
