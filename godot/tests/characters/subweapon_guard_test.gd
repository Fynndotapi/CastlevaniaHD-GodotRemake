# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_guard_test.gd
# Shared fix 2: a subweapon box touching an enemy guard region (flag 0x10) calls the shot's +0x90 (Knife bounces back), an ordinary body ends it (+0x94).
extends SceneTree
var fails := 0

class Foe extends Node2D:
	var hp := 1000.0
	var removed := false
	var guard := true
	func shield_up() -> bool:
		return guard
	func hurt_shapes() -> Array:
		return ([Rect2(position + Vector2(-8, -48), Vector2(8, 48))] if guard else []) + [Rect2(position + Vector2(0, -48), Vector2(8, 48))]
	func receive_hit(power: float, _f := 0) -> float:
		return power

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var host := CharacterSpells.new()
	host.world = world
	world.add_child(host)
	var foe := Foe.new()
	foe.position = Vector2(200, 100)
	world.add_child(foe)
	host.enemies = [foe]
	await physics_frame
	var k := BelmontKnife.new()
	k.setup_knife(1, 4.0, Vector2(195, 80), 1)
	host._add_shot(k)
	await physics_frame
	await physics_frame
	_eq("knife bounced off the shield", k.bouncing, true)
	_eq("knife not removed by the shield", k.dead, false)
	foe.guard = false
	var k2 := BelmontKnife.new()
	k2.setup_knife(1, 4.0, Vector2(205, 80), 1)
	host._add_shot(k2)
	await physics_frame
	await physics_frame
	_eq("knife ends on the body", not is_instance_valid(k2) or k2.dead, true)
	print("subweapon_guard_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
