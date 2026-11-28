# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_bones_test.gd
# Shared fix 2 remainder (rule 9): a subweapon touching a breakable enemy shot (stage.bones, flag 8) breaks it and gets the +0x94 reaction of an enemy hit:
# the Knife ends, the Boomerang (empty +0x94) flies on.
extends SceneTree
var fails := 0

class Brk extends Node2D:
	var dead := false
	var got := 0
	func hurt_rect() -> Rect2:
		return Rect2(position - Vector2(10, 10), Vector2(20, 20))
	func take_player_hit(_p: float, _f: int, _from: Vector2, _k := false) -> float:
		got += 1
		return 0.0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var st := StageObjects.new()
	var host := CharacterSpells.new()
	host.world = world
	host.stage = st
	world.add_child(host)
	var b1 := Brk.new()
	b1.position = Vector2(300, 100)
	world.add_child(b1)
	var b2 := Brk.new()
	b2.position = Vector2(300, 200)
	world.add_child(b2)
	st.bones = [b1, b2]
	await physics_frame
	var k := BelmontKnife.new()
	k.setup_knife(1, 4.0, Vector2(295, 100), 1)
	host._add_shot(k)
	var bo := BelmontBoomerang.new()
	bo.setup(6, 1, 1, 4.0, Vector2(295, 200))
	host._add_shot(bo)
	await physics_frame
	await physics_frame
	_eq("breakable shots took the hits", [b1.got > 0, b2.got > 0], [true, true])
	_eq("Knife ends on the breakable shot", not is_instance_valid(k) or k.dead or not k.harmful, true)
	_eq("Boomerang pierces it", is_instance_valid(bo) and not bo.dead and bo.harmful, true)
	print("subweapon_bones_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
