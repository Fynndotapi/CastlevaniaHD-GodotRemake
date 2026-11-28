# Headless test: godot --headless --path godot --script res://tests/characters/soma_souls_b2b_free_test.gd
# M2/22 step 12 (Soma souls, 2026-11-21): every object the new soul casts make (SO-S1..S14 shared Charlotte / Alucard objects, SO-E1..E6, SO-D1 / D2) frees itself once the caster
# (player + soul host) is removed mid-flight: cast at level 1 facing right and level 9 facing left, the caster leaves after 0.5 s, and nothing may be left in the world after 310 s (the R. Skeleton bone has a 300 s cap).
# suite-timeout: 600
extends SceneTree
var fails := 0

class Stub extends Node2D:
	var mp := 1.0e9
	var facing := 1
	var dead := false
	var slide_t := -1.0
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

func _key(li: int) -> int:
	return int(SomaSouls.table()[li].id) if li < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + li

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SePlayer.enabled = false
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = 16.0
	var world := Node2D.new()
	root.add_child(world)
	var locals: Array = [0x35, 0x36, 0x37, 0x38, 0x3a, 0x3b, 0x3c, 0x3d, 0x41, 0x44, 0x45, 0x46, 0x47, 0x50]
	var casters: Array = []
	var x := 100.0
	for li in locals:
		for k in 2:
			var st := Stub.new()
			st.position = Vector2(x, 400)
			x += 40.0
			st.facing = 1 if k == 0 else -1
			world.add_child(st)
			var atk := SomaSoulAttack.new()
			world.add_child(atk)
			atk.setup(st, world, [], null)
			var id := _key(li)
			atk.souls.absorbed[id] = 1 if k == 0 else 9
			atk.souls.bullet = [id, 0, 0, 0]
			if not atk.request(0):
				print("FAIL local ", li, " not accepted")
				fails += 1
			casters.append([st, atk])
	# RB familiars: Gaibon, R. Vampire Bat, R. Raven, R. Ghost (the guardian lives under the player, as in the game)
	for li in [0x39, 0x3e, 0x40, 0x42]:
		for k in 2:
			var st2 := Stub.new()
			st2.position = Vector2(x, 400)
			x += 40.0
			st2.facing = 1 if k == 0 else -1
			world.add_child(st2)
			var so := SomaSouls.new()
			so.absorbed[_key(li)] = 1 if k == 0 else 9
			so.equip_guardian(_key(li))
			var g := SomaGuardian.new()
			st2.add_child(g)
			g.setup(st2, world, so)
			g.frame(1.0 / 60.0, true)
			casters.append([st2, g])
	var t := 0.0
	while t < 0.5:
		await physics_frame
		t += 1.0 / 60.0
	var made := world.get_child_count()
	for c in casters:
		if c[1] is SomaSoulAttack:
			c[1].queue_free()
		c[0].queue_free()   # a guardian goes with its player
	await physics_frame
	print("objects alive when the casters leave: ", world.get_child_count(), " (nodes made ", made, ")")
	t = 0.0
	while t < 310.0:   # the R. Skeleton bone stops by its own 300 s cap when nothing catches it
		await physics_frame
		t += 1.0 / 60.0
		if world.get_child_count() == 0:
			break
	# IN-T2: Ice Needle frost crystals have no life in the exe (they stay until the stage is freed), so they are not leftovers
	var left := world.get_children().filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion() and not (n is CharlotteIceNeedle.FrostCrystal))
	for n in left:
		fails += 1
		print("FAIL left in the world after ", snappedf(t, 0.1), " s: ", n, " ", n.get_script().resource_path if n.get_script() != null else "")
	print("soma_souls_b2b_free_test: ", "OK" if fails == 0 else "%d FAILED" % fails, " (ended after ", snappedf(t, 0.1), " s game time)")
	quit(fails)
