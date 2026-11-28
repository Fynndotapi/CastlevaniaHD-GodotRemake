# Test helper for brau_stone_test.gd: a minimal player shot (power, a 16 x 16 box, re-hit time) for CharacterSpells.hit_bones.
extends Node2D

var power := 8.0
var vel := Vector2(100, 0)
var dead := false

func _ready() -> void:
	set_meta("rehit_time", 0.5)
	set_meta("knock_speed", 0.0)
	set_meta("hit_flags", 1)

func hit_rects() -> Array:
	return [Rect2(position - Vector2(8, 8), Vector2(16, 16))]
