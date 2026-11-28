# Malachi weapon shot ("evil" child, ctor 0x824c85c0, vtable 0x821ebc18; base weapon object 0x82534a18, row 0xf). A flying projectile the Malachi
# launches from its cast (Aux 0x822dd060 at position + (facing x +-24, 0)), speed 80 px/s (+0x178 = 0x821d64d0), SE 0x94 on the wind-up, then it flies
# and decelerates. Rule 9: BREAKABLE -- the base weapon object 0x82534a18 has the hit response (vt+0x5c -> +0x16d), as the Specter's scythe / the Disc.
class_name MalachiShot extends Node2D

const SPEED := 80.0                      # 0x821d64d0 (+0x178)
const LIFE := 20.0
const SE_LAUNCH := 0x94

var atk := 0.0
var vel := Vector2.ZERO
var dead := false
var life := 0.0
var hit_flag := false
var face_left := false
var spr := Sprite2D.new()
var on_se: Callable = Callable()

static func make(at: Vector2, left: bool, p_atk: float) -> MalachiShot:
	var s := MalachiShot.new()
	s.face_left = left
	s.atk = p_atk
	s.position = at
	s.vel = Vector2((1.0 if left else -1.0) * SPEED, 0.0)
	s.spr.texture = null   # the weapon shot has no sprite of its own (the scythe child is the visual)
	s.add_child(s.spr)
	return s

func _exit_tree() -> void:
	free_now()

func free_now() -> void:
	dead = true
	visible = false
	queue_free()

# Rule 9: breakable (the base weapon-object hit response).
func take_player_hit(_power: float, _flags: int, _from: Vector2, _kick := false) -> float:
	if dead:
		return 0.0
	hit_flag = true
	return 0.0

func hit_rects() -> Array:
	return [Rect2(position.x - 12.0, position.y - 12.0, 24.0, 24.0)] if not dead else []

func hurt_rect() -> Rect2:
	return Rect2(position.x - 12.0, position.y - 12.0, 24.0, 24.0) if not dead else Rect2()

func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	if dead:
		return
	life += dt
	if life > LIFE or hit_flag:
		free_now()
		return
	position += vel * dt

## SH-G3 (shield.md "Shot guard reaction", CONFIRMED +0x90 0x824c90d0 (the Godot shot has one end state: its hit flag frees it, as a player strike)): the shot touched Alucard's guard region.
func on_guarded() -> void:
	take_player_hit(0.0, 0, Vector2.ZERO)
