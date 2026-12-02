# Headless test: godot --headless --path godot --script res://tests/characters/alucard_fix_p4_test.gd
# Alucard fix list pass 4 (2026-11-22): AL-P4-1 Tulkas tile end + end flame, AL-P4-2 Tulkas heat lens, AL-P4-3 Shotel contact slots, AL-P4-4 cast voices, AL-P4-5 Dark Metamorphosis host slot 2.
extends SceneTree
var th := TestHarness.new(self)

func _near(n: String, a: float, b: float, eps := 0.01) -> void:
	th.check_near(n, a, b, eps)

const DT := 1.0 / 60.0

func _grid() -> StageHit:
	var h := StageHit.new()
	h.w = 60
	h.h = 40
	h.data.resize(h.w * h.h * 2)
	return h

func _column(h: StageHit, tx: int, t: int) -> void:
	for ty in h.h:
		h.data[(ty * h.w + tx) * 2 + 1] = t

func _count(cue: String) -> int:
	var n := 0
	for c in SePlayer.played:
		if c == cue:
			n += 1
	return n

func _flames(world: Node) -> Array:
	var out := []
	for c in world.get_children():
		if c is FxSprite:
			out.append(c)
	return out

func _tulkas(world: Node2D, h: StageHit, facing: int, cast: Vector2) -> TulkasFireballArt:
	var o := TulkasFireballArt.new()
	o.setup_art(facing, Callable(), cast)
	o.terrain = h
	world.add_child(o)
	o.set_physics_process(false)
	await process_frame
	return o

func _tulkas_tests() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var h := _grid()
	_column(h, 25, 3)   # wall x 400..415
	var o := await _tulkas(world, h, 1, Vector2(300, 300))
	th.check_eq("AL-P4-2 lens exists while flying", o.lens != null, true)
	if o.lens != null:
		_near("AL-P4-2 lens scale 1.7", o.lens.scale.x, 1.7)
		_near("AL-P4-2 lens power 0.2", float(o.lens_mat.get_shader_parameter("power")), 0.2)
		th.check_eq("AL-P4-2 lens in layer 3", o.lens.z_index, TulkasFireballArt.LENS_Z)
	th.check_eq("AL-P4-2 no trail", o.part.trail == null, true)
	var se0 := _count(SePlayer.cue(0x37))
	var guard := 0
	var prev_x := o.position.x
	while not o.ending and guard < 600:
		prev_x = o.position.x
		o.step(DT)
		guard += 1
	th.check_eq("AL-P4-1 ended on the tile", o.ending, true)
	th.check_eq("AL-P4-1 end at x + 7 >= wall, not before", o.position.x + 7.0 >= 400.0 and prev_x + 7.0 < 400.0, true)
	th.check_eq("AL-P4-1 SE 0x37 once", _count(SePlayer.cue(0x37)) - se0, 1)
	th.check_eq("AL-P4-1 box off at once", o.hit_rects().is_empty(), true)
	th.check_eq("AL-P4-1 no flame yet", _flames(world).size(), 0)
	th.check_eq("AL-P4-2 lens gone after the end", o.lens == null, true)
	var x_end := o.position.x
	o.step(DT)
	_near("AL-P4-1 velocity 0", o.position.x, x_end)
	th.check_eq("AL-P4-1 the fireball is freed one frame later", o.dead, true)
	var fl := _flames(world)
	th.check_eq("AL-P4-1 one end flame", fl.size(), 1)
	if fl.size() == 1:
		var f: FxSprite = fl[0]
		th.check_eq("AL-P4-1 flame anim 0", String(f.animation), "a000")
		th.check_eq("AL-P4-1 flame palette row 0xc", int((f.material as ShaderMaterial).get_shader_parameter("palette_offset")), 0xc)
		_near("AL-P4-1 flame rotation facing right (angle +pi/2 = Godot -pi/2)", f.rotation, -PI / 2.0)
	# facing left
	var hl := _grid()
	_column(hl, 10, 3)   # x 160..175
	var l := await _tulkas(world, hl, -1, Vector2(300, 300))
	th.check_eq("AL-P4-2 lens when facing left (flip kept)", l.lens != null and l.lens.flip_h == l.part.sprite.flip_h, true)
	guard = 0
	while not l.ending and guard < 800:
		l.step(DT)
		guard += 1
	th.check_eq("AL-P4-1 left: ended at the wall", l.ending and l.position.x - 7.0 < 176.0, true)
	l.step(DT)
	var fl2 := _flames(world).filter(func(n): return n.rotation > 0.0)
	th.check_eq("AL-P4-1 left flame rotation +pi/2", fl2.size() == 1 and absf(fl2[0].rotation - PI / 2.0) < 0.001, true)
	# a one-way / half cell does not end it
	var hw := _grid()
	_column(hw, 25, 0x21)
	var w := await _tulkas(world, hw, 1, Vector2(300, 300))
	for i in 120:
		w.step(DT)
	th.check_eq("AL-P4-1 a half-cell ledge does not end it", w.ending, false)
	w.finish()
	# enemy / guard contact: same end + flame
	var hc := _grid()
	var c := await _tulkas(world, hc, 1, Vector2(300, 300))
	c.step(DT)
	var n0 := _flames(world).size()
	c.struck()
	th.check_eq("AL-P4-1 struck: ending, lens off", c.ending and c.lens == null, true)
	c.step(DT)
	th.check_eq("AL-P4-1 struck: flame + freed", c.dead and _flames(world).size() == n0 + 1, true)
	# 60 s life: flame, no SE
	var s := await _tulkas(world, null, 1, Vector2(300, 300))
	s.age = 59.99
	var se1 := _count(SePlayer.cue(0x37))
	var n1 := _flames(world).size()
	s.step(0.02)
	th.check_eq("AL-P4-1 60 s life: flame on that frame", s.dead and _flames(world).size() == n1 + 1, true)
	th.check_eq("AL-P4-1 60 s life: no SE 0x37", _count(SePlayer.cue(0x37)), se1)
	# no lens when cast inside a solid cell
	var hs := _grid()
	_column(hs, 18, 3)   # x 288..303: the cast point 305 - 16... spawn x = 305
	_column(hs, 19, 3)
	var inside := await _tulkas(world, hs, 1, Vector2(300, 300))
	th.check_eq("AL-P4-2 no lens when the spawn tile has t & 3 != 0", inside.lens == null, true)
	world.queue_free()


class FakeGuardEnemy extends Node2D:
	var removed := false
	var hp := 10.0
	var rect := Rect2()
	func hurt_boxes() -> Array:
		return [rect]
	func guard_boxes() -> Array:
		return [rect]

class FakeAtk extends RefCounted:
	var stage = null
	var list: Array = []
	func _targets() -> Array:
		return list
	func in_room_scope(_a: Vector2, _b: Vector2) -> bool:
		return true

func _shotel(world: Node2D, h: StageHit, facing: int, cast: Vector2) -> ShotelArt:
	var s := ShotelArt.new()
	s.setup_art(facing, Callable(), cast)
	s.terrain = h
	world.add_child(s)
	s.set_physics_process(false)
	await process_frame
	return s

func _shotel_tests() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var h := _grid()
	_column(h, 25, 3)   # tall wall x 400..415
	var s := await _shotel(world, h, 1, Vector2(300, 300))
	_near("AL-P4-3 stored spin = dir x SPIN", s.spin, ShotelArt.SPIN)
	var se0 := _count(SePlayer.cue(0x30))
	var vb := s.vel
	var guard := 0
	while s.phase < 3 and guard < 120:
		vb = s.vel
		s.step(DT)
		guard += 1
	th.check_eq("AL-P4-3 the wall starts phase 3", s.phase, 3)
	_near("AL-P4-3 wall bounce: vx = -0.5 vx (mirrored on the wall normal)", s.vel.x, -0.5 * vb.x, 0.5)
	_near("AL-P4-3 wall bounce: vy = +100 (+ one frame of fall)", s.vel.y, 100.0 + 1000.0 * DT, 0.5)
	_near("AL-P4-3 spin x -0.5", s.spin, -0.5 * ShotelArt.SPIN)
	th.check_eq("AL-P4-3 box off after the bounce", s.hit_rects().is_empty(), true)
	th.check_eq("AL-P4-3 SE 0x30 once", _count(SePlayer.cue(0x30)) - se0, 1)
	th.check_eq("AL-P4-3 trail off", s.part.trail == null or not s.part.trail.shown, true)
	var t := 0.0
	while not s.dead and t < 1.0:
		s.step(DT)
		t += DT
	th.check_eq("AL-P4-3 gone 0.3 s after the contact (falling)", s.dead and absf(t - 0.3) < 0.04, true)
	# floor slope normal
	var hs := _grid()
	hs.data[(20 * hs.w + 5) * 2 + 1] = 0x41
	var n := hs.tile_normal(5 * 16 + 4, 20 * 16 + 8)
	_near("AL-P4-3 1:1 slope normal |nx|", absf(n.x), 1.0 / sqrt(2.0), 0.001)
	_near("AL-P4-3 1:1 slope normal ny = -1 / sqrt 2 (floor, y down)", n.y, -1.0 / sqrt(2.0), 0.001)
	th.check_eq("AL-P4-3 water / empty tile gives no normal", hs.tile_normal(100, 100), Vector2.ZERO)
	# no normal -> -unit(v)
	var s0 := await _shotel(world, _grid(), 1, Vector2(300, 300))
	s0.vel = Vector2(200, 0)
	s0._bounce(Vector2.ZERO)
	_near("AL-P4-3 n = 0: bounce back along -unit(v) at half speed", s0.vel.x, -100.0)
	_near("AL-P4-3 n = 0: + 100 down", s0.vel.y, 100.0)
	s0.finish()
	# a half-cell ledge passes
	var hw := _grid()
	_column(hw, 25, 0x21)
	var w := await _shotel(world, hw, 1, Vector2(300, 300))
	for i in 20:
		w.step(DT)
	th.check_eq("AL-P4-3 a one-way / half cell is passed", w.phase < 3, true)
	w.finish()
	# guard contact: v x -0.5, spin x 0.5, SE 0x30, box off
	var g := await _shotel(world, null, 1, Vector2(300, 300))
	g.step(DT)
	var e := FakeGuardEnemy.new()
	e.rect = Rect2(g.position - Vector2(20, 20), Vector2(40, 40))
	world.add_child(e)
	var atk := FakeAtk.new()
	atk.list = [e]
	var gv := g.vel
	var gse := _count(SePlayer.cue(0x30))
	g.contacts(atk)
	th.check_eq("AL-P4-3 guard contact: phase 3, box off", g.phase == 3 and g.hit_rects().is_empty(), true)
	_near("AL-P4-3 guard: v x -0.5", g.vel.x, -0.5 * gv.x)
	_near("AL-P4-3 guard: spin x 0.5, direction kept", g.spin, 0.5 * ShotelArt.SPIN)
	th.check_eq("AL-P4-3 guard: SE 0x30", _count(SePlayer.cue(0x30)) - gse, 1)
	g.finish()
	# 60 s life: only the phase changes (box, spin, trail, clock stay)
	var l := await _shotel(world, null, 1, Vector2(300, 300))
	l.step(DT)
	l.step(DT)
	var pt := l.phase_t
	var spin0 := l.spin
	l.age = 59.99
	l.step(0.02)
	th.check_eq("AL-P4-3 60 s entry: phase 3, box and spin and clock kept", l.phase == 3 and l.box_on and is_equal_approx(l.spin, spin0) and l.hit_rects().size() > 0 and l.phase_t >= pt, true)
	world.queue_free()


func _alu_rig(world: Node2D) -> Array:
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	var h := _grid()
	_floor(h, 30)
	p.hit = h
	p.use_script = true
	p.fx = 320.0
	p.fy = 480.0
	p.on_ground = true
	p.position = Vector2(320, 480)
	world.add_child(p)
	var atk := AlucardAttack.new()
	p.add_child(atk)
	atk.setup_alucard(p, null, p.def)
	p.attack = atk
	var sp := AlucardSpells.new()
	p.add_child(sp)
	sp.setup_alucard(p, world, p.def, atk, null)
	sp.enemies = []
	p.soul = sp
	await physics_frame
	p.mp = 100.0
	p.facing = 1
	return [p, sp]

func _floor(h: StageHit, ty: int) -> void:
	for tx in h.w:
		h.data[(ty * h.w + tx) * 2 + 1] = 3

func _voice_tests() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var want := {AlucardSpells.DARK_METAMORPHOSIS: "VX_ALC_WAZA11", AlucardSpells.SUMMON_SPIRIT: "VX_ALC_WAZA12", AlucardSpells.TETRA_SPIRIT: "VX_ALC_WAZA12", AlucardSpells.SOUL_STEAL: "VX_ALC_WAZA13"}
	for id in want:
		var r: Array = await _alu_rig(world)
		var sp: AlucardSpells = r[1]
		sp.spells[0] = id
		SePlayer.played.clear()
		th.check_eq("AL-P4-4 cast accepted %d" % id, sp.request(SomaSouls.SLOT_B), true)
		th.check_eq("AL-P4-4 spell %d plays %s" % [id, want[id]], SePlayer.played.has(want[id]), true)
		r[0].queue_free()
	# Hellfire: nothing at the Enter, WAZA14 at the push on a tap, WAZA15 on a hold
	for tap in [true, false]:
		var r2: Array = await _alu_rig(world)
		var sp2: AlucardSpells = r2[1]
		sp2.spells[0] = AlucardSpells.HELLFIRE
		sp2.script_b = 0 if tap else 1
		SePlayer.played.clear()
		sp2.request(SomaSouls.SLOT_B)
		th.check_eq("AL-P4-4 Hellfire: no voice at the Enter", SePlayer.played.any(func(c): return String(c).begins_with("VX_ALC_")), false)
		var n := 0
		while sp2.shots.is_empty() and n < 60:
			await physics_frame
			n += 1
		th.check_eq("AL-P4-4 Hellfire %s plays %s at the push" % ["tap" if tap else "hold", "WAZA14" if tap else "WAZA15"], SePlayer.played.has("VX_ALC_WAZA14" if tap else "VX_ALC_WAZA15"), true)
		th.check_eq("AL-P4-4 Hellfire plays only one voice", SePlayer.played.filter(func(c): return String(c).begins_with("VX_ALC_")).size(), 1)
		r2[0].queue_free()
	world.queue_free()


class SlotDummy extends Node2D:
	var removed_calls := 0
	func host_remove() -> void:
		removed_calls += 1

func _kit_rig(world: Node2D) -> Array:
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	var h := _grid()
	_floor(h, 30)
	p.hit = h
	p.use_script = true
	p.fx = 480.0
	p.fy = 480.0
	p.on_ground = true
	p.position = Vector2(480, 480)
	world.add_child(p)
	var save := SaveData.new()
	CharacterRegistry.kit(2).build(p, null, save)
	await physics_frame
	await physics_frame
	await physics_frame
	var sp := p.soul as AlucardSpells
	sp.world = world
	p.mp = 200.0
	p.max_mp = 200.0
	return [p, sp, p.skill as WeaponArts]

func _dm_cast(sp: AlucardSpells) -> AlucardDarkMeta:
	sp.cast_pending = {"id": AlucardSpells.DARK_METAMORPHOSIS, "slot": 0}
	sp._push()
	return sp.dark_meta

func _dm_tests() -> void:
	SePlayer.enabled = false
	var world := Node2D.new()
	root.add_child(world)
	# (a) the aura sits in host slot 2 with time 30; (e) 30 s later it ends in one step and the node is freed within intensity / 0.5 s, drawing nothing in between
	var r: Array = await _kit_rig(world)
	var p: Player = r[0]
	var sp: AlucardSpells = r[1]
	var arts: WeaponArts = r[2]
	th.check_eq("AL-P4-5 the kit's skill is the WeaponArts host", arts != null, true)
	var a := _dm_cast(sp)
	th.check_eq("AL-P4-5 aura in slot 2", arts.slots.has(2) and arts.slots[2].obj == a, true)
	_near("AL-P4-5 slot 2 time 30", float(arts.slots[2].time), 30.0)
	for i in 12:
		await physics_frame
	a.state = 2
	a.phase = PI / 2.0
	for rg in a.rings:
		rg.done = true
	arts.slots[2].t = 29.99
	await physics_frame
	await physics_frame
	th.check_eq("AL-P4-5 30 s: state 3 at once", a.state, 3)
	th.check_eq("AL-P4-5 state 3 draws no ring", a.rings.all(func(g): return g.done), true)
	th.check_eq("AL-P4-5 slot 2 emptied", arts.slots.has(2), false)
	var n := 0
	while is_instance_valid(a) and not a.dead and n < 400:
		await physics_frame
		n += 1
	_near("AL-P4-5 freed after intensity / 0.5 s (1 / 0.5 = 2 s)", float(n) / 60.0, 2.0, 0.25)
	# (c) recast during state 2: the old silhouette ends the same call the new one starts
	var b := _dm_cast(sp)
	b.state = 2
	b.phase = 0.5
	var c := _dm_cast(sp)
	th.check_eq("AL-P4-5 recast: old aura state 3 the same call", b.state, 3)
	th.check_eq("AL-P4-5 recast: slot 2 holds the new aura", arts.slots[2].obj == c, true)
	# recast from state 1: state 3 at once too (intensity 0 -> gone on the next frames)
	var d := _dm_cast(sp)
	th.check_eq("AL-P4-5 recast during state 1 -> state 3 at once", c.state, 3)
	for i in 4:
		await physics_frame
	th.check_eq("AL-P4-5 a state 3 aura from state 1 is removed within frames", not is_instance_valid(c) or c.dead, true)
	# (c) shared slot 2 / 3 timer: a Rapier art (slot 3, 1.0 s) at t = 5 s ends the aura at t = 6 s
	d.state = 2
	arts.slots[2].t = 5.0
	var rap := SlotDummy.new()
	world.add_child(rap)
	arts.attach_slot(3, rap, 1.0)
	_near("AL-P4-5 slot 2 timer restarts with the Rapier push", float(arts.slots[2].t), 0.0)
	_near("AL-P4-5 slot 2 takes the Rapier's time", float(arts.slots[2].time), 1.0)
	arts.tick_aura_slot(0.9)
	th.check_eq("AL-P4-5 aura alive 0.9 s after the Rapier push", d.state, 2)
	arts.tick_aura_slot(0.2)
	th.check_eq("AL-P4-5 aura ended 1.0 s after the Rapier push", d.state, 3)
	# (b) body hidden (Alucard Sword art) ends it
	var e := _dm_cast(sp)
	e.state = 2
	p.body_hidden = true
	arts.tick_aura_slot(DT)
	p.body_hidden = false
	th.check_eq("AL-P4-5 body hidden ends the aura", e.state, 3)
	# (b) dead / down / skeleton -> host_blocked (gone, no fade)
	var f := _dm_cast(sp)
	f.state = 2
	p.down = true
	arts.tick_aura_slot(DT)
	p.down = false
	th.check_eq("AL-P4-5 down -> gone at once", f.dead, true)
	# slot 2 survives the end of an art (state end removes slots 1 / 3 only)
	var g := _dm_cast(sp)
	g.state = 2
	arts._stop_objects()
	th.check_eq("AL-P4-5 an art's state end leaves slot 2", arts.slots.has(2) and g.state == 2, true)
	world.queue_free()

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	create_timer(120.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(2))
	await _tulkas_tests()
	await _shotel_tests()
	await _voice_tests()
	await _dm_tests()
	th.finish()
