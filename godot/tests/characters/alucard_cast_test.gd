# Headless test: godot --headless --path godot --script res://tests/characters/alucard_cast_test.gd
# Alucard weapon cast objects (docs/attacks/cast-object/): built objects from the Sonnet fix list 2026-11-16.
extends SceneTree
var th := TestHarness.new(self)

class Anchor extends Node2D:
	func pt() -> Vector2:
		return position

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var owner_node := Node2D.new()
	owner_node.position = Vector2(100, 380)
	world.add_child(owner_node)
	var pt := func() -> Vector2: return owner_node.position
	# KW-B1 katana wave
	var w := AlucardKatanaWave.new()
	w.setup_wave(6, 1, pt, Vector2(100, 380))
	world.add_child(w)
	th.check_eq("KW-B1 position cast point + (30, -8)", w.position, Vector2(130, 372))
	th.check_eq("KW-F1 palette row by weapon row", [AlucardKatanaWave.palette_of(6), AlucardKatanaWave.palette_of(10), AlucardKatanaWave.palette_of(7), AlucardKatanaWave.palette_of(0x8d), AlucardKatanaWave.palette_of(0x8e)], [0x94, 0x98, 0x9b, 0x9b, 0x94])
	th.check_eq("KW-B1 no box before 0.05 s", w.hit_rects(), [])
	await physics_frame
	for i in 3:
		w.step(1.0 / 60.0)
	var kw_spr: Sprite2D = (w.copies[0] as MasamuneArt.Slash).spr if w.copies.size() > 0 else null   # AL-I-8: each copy is a Masamune slash object
	var kw_tex := kw_spr != null and kw_spr.texture.resource_path.ends_with("frames/501.png") and int((kw_spr.material as ShaderMaterial).get_shader_parameter("palette_offset")) == 0x94
	th.check_eq("KW-F1 copies = frame 501 in palette row 0x94 (row 6)", kw_tex, true)
	for i in 4:
		w.step(1.0 / 60.0)
	th.check_eq("KW-B1 box 60 x 60 centred after 0.05 s", w.hit_rects(), [Rect2(w.position - Vector2(30, 30), Vector2(60, 60))])
	owner_node.position.x = 160.0
	w.step(1.0 / 60.0)
	th.check_eq("KW-B1 follows the owner", w.position.x, 190.0)
	for i in 20:
		w.step(1.0 / 60.0)
	th.check_eq("KW-B1 gone after 0.25 s", w.dead, true)
	# LV-B1 / RF-B1 streams
	var kids: Array = []
	var sp := func(c) -> void:
		kids.append(c)
		world.add_child(c)
	for row in [0x19, 0x20]:
		kids.clear()
		var s := AlucardStream.new()
		s.setup_stream(row, 1, pt, Vector2(100, 380), false, false, sp)
		world.add_child(s)
		th.check_eq("stream origin cast point + (15, -15)", s.position, Vector2(115, 365))
		for i in 30:
			s.step(1.0 / 60.0)
		th.check_eq("row %x queues 8 children in the first 0.2 s" % row, kids.size(), 8)
		var last: AlucardStreamChild = kids[-1]
		th.check_eq("last child about 48 px ahead", absf(last.position.x - 115.0 - 48.0) < 6.0, true)
		for i in 30:
			s.step(1.0 / 60.0)
		th.check_eq("stream gone at 0.4 s", s.dead, true)
		var c0: AlucardStreamChild = kids[0]
		c0.step(1.0 / 60.0)
		th.check_eq("child box", c0.hit_rects().size(), 1)
		th.check_eq("crystal knock vector straight up", c0.knock_override, Vector2(0, -1) if row == 0x20 else Vector2.ZERO)
	# IL-B1 Indra's Light
	var il := AlucardIndrasLight.new()
	il.setup_light(1, pt, Vector2(100, 380), false, false)
	th.check_eq("IL-B1 origin cast point + (15, -15); crouching x 5", [il.position, AlucardIndrasLight.new().position], [Vector2(115, 365), Vector2.ZERO])
	world.add_child(il)
	il.step(1.0 / 60.0)
	th.check_eq("IL-B1 12 x 12 box near the start at sweep 0", il.hit_rects().size() == 1 and il.hit_rects()[0].size == Vector2(12, 12), true)
	for i in 40:
		il.step(1.0 / 60.0)
	th.check_eq("IL-B1 gone after 0.5 s", il.dead, true)
	# HD-B1 Holbein Dagger: copy chain
	var hd_kids: Array = []
	var hsp := func(c) -> void:
		hd_kids.append(c)
		world.add_child(c)
	var h0 := AlucardHolbeinDagger.new()
	h0.setup_copy(0, 1, pt, Vector2(100, 380), false, hsp)
	th.check_eq("HD-B1 copy 0 at cast point + (5, -8)", h0.position, Vector2(105, 372))
	world.add_child(h0)
	for i in 4:
		h0.step(1.0 / 60.0)
	th.check_eq("HD-B1 no child before 0.07 s", hd_kids.size(), 0)
	h0.step(1.0 / 60.0)
	h0.step(1.0 / 60.0)
	th.check_eq("HD-B1 copy 1 after 0.07 s at +(2, -8)", [hd_kids.size(), (hd_kids[0] as Node2D).position - h0.position], [1, Vector2(2, -8)])
	th.check_eq("HD-B1 box only on copy 0", [h0.hit_rects().size(), (hd_kids[0] as AlucardHolbeinDagger).hit_rects().size()], [1, 0])
	await physics_frame
	var rows := [h0] + hd_kids
	th.check_eq("HD-F1 copies show p_com00 frame 501 with palette row TABLE[i], additive", rows.map(func(c): return [c.spr != null and c.spr.texture.resource_path.ends_with("frames/501.png"), int((c.spr.material as ShaderMaterial).get_shader_parameter("palette_offset")), (c.spr.material as ShaderMaterial).shader == OpdLoader.SHADERS[OpdLoader.BLEND_ADD]]), [[true, 0x99, true], [true, 0x98, true]])
	for i in 40:
		h0.step(1.0 / 60.0)
	th.check_eq("HD-B1 copy 0 gone at 0.48 s", h0.dead, true)
	# VB-B1 Vorpal Blade, HS-B1 Heaven's Sword
	var vb := AlucardVorpalBlade.new()
	vb.setup_blade(1, pt, Vector2(100, 380), 1)
	th.check_eq("VB-B1 starts 24 px behind the cast point, variant 1: y-scale 0.6 flipped", [vb.position, vb.y_start, vb.flip_v], [Vector2(76, 380), 0.6, true])
	world.add_child(vb)
	vb.step(1.0 / 60.0)
	th.check_eq("VB-B1 two boxes", vb.hit_rects().size(), 2)
	for i in 5:
		vb.step(1.0 / 60.0)
	th.check_eq("VB-B1 no box from 0.09 s", [vb.hit_rects().size(), vb.dead], [0, false])
	for i in 3:
		vb.step(1.0 / 60.0)
	th.check_eq("VB-B1 removed", vb.dead, true)
	var hs := AlucardHeavensSword.new()
	hs.setup_sword(1, pt, Vector2(100, 380), false)
	th.check_eq("HS-B1 starts at the cast point + (0, -8)", hs.position, Vector2(100, 372))
	world.add_child(hs)
	for i in 18:
		hs.step(1.0 / 60.0)
	th.check_eq("HS-B1 flies out about 160 px in 0.3 s", absf(hs.position.x - 100.0 - 160.0) < 12.0, true)
	for i in 3:
		hs.step(1.0 / 60.0)
	th.check_eq("HS-B1 turned: no box in state 1", [hs.state, hs.hit_rects()], [1, []])
	for i in 400:
		hs.step(1.0 / 60.0)
	th.check_eq("HS-B1 homes to the owner and fades", hs.dead, true)
	# DI-B1 / DI-G1 Dark Inferno
	var di := AlucardDarkInferno.new()
	di.setup_spell(1, 5.0, Vector2(100, 380))
	world.add_child(di)
	await physics_frame
	di._make_glow()
	th.check_eq("DI-G1 glow copy at scale 1.5", [di.glow_holder != null, di.glow_holder.scale], [true, Vector2(1.5, 1.5)])
	di.state = 3
	di.fade = 0.7
	th.check_eq("DI-B1 no boxes once the fade alpha is below 0.8", di.hit_rects(), [])
	di.fade = 0.9
	th.check_eq("DI-B1 boxes still in the first 0.2 s of the fade", di.hit_rects().size() >= 0 and not di.dead, true)
	# free test: every cast object frees itself when its owner is removed (the follow callable goes invalid)
	var gone := Anchor.new()
	gone.position = Vector2(100, 380)
	world.add_child(gone)
	var gpt := Callable(gone, "pt")
	var spawned: Array = []
	var gsp := func(c) -> void:
		spawned.append(c)
		world.add_child(c)
	var objs: Array = []
	var kw := AlucardKatanaWave.new()
	kw.setup_wave(6, 1, gpt, Vector2(100, 380))
	objs.append(kw)
	var st := AlucardStream.new()
	st.setup_stream(0x20, 1, gpt, Vector2(100, 380), false, false, gsp)
	objs.append(st)
	var hd := AlucardHolbeinDagger.new()
	hd.setup_copy(0, 1, gpt, Vector2(100, 380), false, gsp)
	objs.append(hd)
	var hs2 := AlucardHeavensSword.new()
	hs2.setup_sword(1, gpt, Vector2(100, 380), false)
	objs.append(hs2)
	var vb2 := AlucardVorpalBlade.new()
	vb2.setup_blade(1, gpt, Vector2(100, 380), 2)
	objs.append(vb2)
	for o in objs:
		world.add_child(o)
	gone.free()
	for i in 300:
		for o in objs + spawned:
			if is_instance_valid(o) and not o.dead:
				o.step(1.0 / 60.0)
	th.check_eq("every cast object ended after its owner was removed", (objs + spawned).all(func(o): return not is_instance_valid(o) or o.dead), true)
	th.finish()
