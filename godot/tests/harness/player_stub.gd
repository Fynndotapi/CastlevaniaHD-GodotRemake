class_name TestPlayerStub
extends Node2D
# Shared stand-in for Player in the attack / soul / enemy tests: the union of what game code reads from the player. A test extends it for its own extras
# (or sets fields after new()). Add a field here when game code starts using it, so every test keeps working.

var mp := 100.0
var facing := 1
var on_ground := true
var crouching := false
var soul = null
var dead := false
var slide_t := -1.0
var dash_t := -1.0
var hurt_t := 0.0
var damage = null
var room := true
var in_water_at := Callable()
var healed := 0
var hp := 100.0
var max_hp := 300.0
var equip_stat := {}
var succubus_heal := 0.0

func mp_available() -> float:
	return mp

func spend_mp(c: float) -> void:
	mp -= c

func target_point() -> Vector2:
	return position + Vector2(0, -20)

func beam_feet_point() -> Vector2:
	return position

func can_stand() -> bool:
	return room

func heal_int(n: int) -> void:
	healed += n

func on_dealt_damage() -> void:
	if succubus_heal >= 1.0:
		hp += float(int(succubus_heal))

func se(_id: int, _pos: Variant = null) -> void:
	pass

func se_cue(_cue_name: String, _pos: Variant = null) -> void:
	pass
