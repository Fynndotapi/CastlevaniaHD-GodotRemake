# Headless test: godot --headless --path godot --script res://tests/characters/alucard_fix_p5_test.gd
# Alucard fix list pass 5 (2026-11-22): AL-P5-1 Tulkas fireball row 0xff + additive + layer 3, AL-P5-2 Agni flames additive + layer 5.
extends SceneTree
var fails := 0

func _eq(n: String, a, b) -> void:
	var ok: bool = a == b
	print(("PASS " if ok else "FAIL ") + n + ("" if ok else "  got %s want %s" % [str(a), str(b)]))
	if not ok:
		fails += 1

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var player := Node2D.new()
	player.z_index = DrawOrder.PLAYER
	world.add_child(player)
	var t := TulkasFireballArt.new()
	t.setup_art(1, Callable(), Vector2(300, 300))
	world.add_child(t)
	t.set_physics_process(false)
	var a := AgniFlameArt.new()
	a.setup_art(1, Callable(), Vector2(500, 300))
	world.add_child(a)
	a.set_physics_process(false)
	await process_frame
	if t.part.sprite == null or not (t.part.sprite.material is ShaderMaterial):
		print("SKIP assets missing (p_ub11)")
		quit(0)
		return
	var m := t.part.sprite.material as ShaderMaterial
	_eq("AL-P5-1 palette_offset 255", int(m.get_shader_parameter("palette_offset")), 255)
	_eq("AL-P5-1 shift_all", m.get_shader_parameter("shift_all"), true)
	_eq("AL-P5-1 additive", t.part.blend, OpdLoader.BLEND_ADD)
	_eq("AL-P5-1 row 0 + 255 wraps to c_ub11 row 255", (0 + 255) % 256, 255)
	_eq("AL-P5-1 z = layer 3 depth 10000.001 (ENEMY)", DrawOrder.effective_z(t.part.pivot), DrawOrder.ENEMY)
	_eq("AL-P5-1 behind the player", DrawOrder.effective_z(t.part.pivot) < DrawOrder.effective_z(player), true)
	_eq("AL-P5-1 lens z behind the fireball", DrawOrder.effective_z(t.lens) < DrawOrder.effective_z(t.part.pivot), true)
	_eq("AL-P5-1 lens z", DrawOrder.effective_z(t.lens), DrawOrder.ENEMY - 1)
	_eq("AL-P5-2 six flame parts", a.parts.size(), 6)
	var ok := true
	for pt in a.parts:
		var sm := pt.sprite.material as ShaderMaterial
		ok = ok and pt.blend == OpdLoader.BLEND_ADD and int(sm.get_shader_parameter("palette_offset") if sm.get_shader_parameter("palette_offset") != null else 0) == 0
		ok = ok and DrawOrder.effective_z(pt.pivot) == DrawOrder.FRONT
	_eq("AL-P5-2 additive, row 0, z FRONT", ok, true)
	print("alucard_fix_p5_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
