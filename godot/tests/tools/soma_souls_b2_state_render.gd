# Debug render (not headless): godot --path godot --script res://tests/tools/soma_souls_b2_state_render.gd -- <out_prefix>
# Soma souls batch 2 states that need a real Soma (Player + soma.tres): Medusa Head (0x2f) and R. Medusa (0x43) RB hover (SO-B2-7), both facings, one PNG after
# the hover has run 40 ticks; the Puppet Master swap (SO-B2-9), both directions, PNGs at 3 / 15 / 28 ticks of the 0.5 s swap and one after it (puppet copies tinted, real Soma hidden).
extends SceneTree
var out := "user://b2state"
const DT := 1.0 / 60.0

func _key(li: int) -> int:
	return int(SomaSouls.table()[li].id) if li < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + li

func _flat() -> StageHit:
	var h := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for ty in range(8, 23):
		for tx in range(10, 50):
			h.set_grid_type(tx, ty, 0)
	for tx in range(10, 50):
		h.set_grid_type(tx, 21, 1)
	return h

class Floor extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 336, 640, 24), Color(0.3, 0.3, 0.35))

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	root.size = Vector2i(640, 360)
	_run.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s_%s.png" % [out, name])

var scene_nodes: Array = []

func _cleanup() -> void:
	for n in scene_nodes:
		if is_instance_valid(n):
			n.queue_free()
	scene_nodes = []

func _bg() -> Node2D:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.12)
	bg.size = Vector2(640, 360)
	root.add_child(bg)
	var w := Node2D.new()
	w.z_index = 60
	root.add_child(w)
	scene_nodes.append(bg)
	scene_nodes.append(w)
	w.add_child(Floor.new())
	return w

func _player(h: StageHit, x: float, y: float, facing: int) -> Player:
	var p := Player.new()
	p.def = load("res://characters/soma/soma.tres")
	p.hit = h
	p.use_script = true
	p.facing = facing
	p.fx = x
	p.fy = y
	p.position = Vector2(x, y)
	p.max_hp = 300.0
	p.hp = 300.0
	p.mp = 1000.0
	p.on_ground = y >= 336.0
	root.add_child(p)
	scene_nodes.append(p)
	return p

func _run() -> void:
	GameInput.setup()
	# ---- hover: Medusa Head left/right, R. Medusa left/right ----
	var bgw := _bg()
	var h := _flat()
	var ps: Array = []
	var sks: Array = []
	var cfg := [[0x2f, 80.0, 1], [0x2f, 240.0, -1], [0x43, 400.0, 1], [0x43, 560.0, -1]]
	for c in cfg:
		var p := _player(h, c[1], 200.0, c[2])
		var souls := SomaSouls.new()
		var k := _key(c[0])
		souls.absorbed[k] = 1
		souls.guardian = k
		var g := SomaGuardian.new()
		p.add_child(g)
		g.setup(p, p, souls)
		g.stage = null
		var dmg := PlayerDamage.new()
		dmg.player = p
		p.damage = dmg
		ps.append(p)
		sks.append(g)
	for i in 3:
		await physics_frame
	for g in sks:
		g.state_skill.script_held = true
	for i in 40:
		await physics_frame
	for i in 4:
		print("hover ", i, " mode ", sks[i].state_skill.mode, " pos ", ps[i].position, " anim ", ps[i].spr.animation)
	await _shot("hover")
	for p in ps:
		p.queue_free()
	_cleanup()
	await process_frame
	# ---- puppet swap, both directions ----
	for dirn in [1, -1]:
		var bg2 := _bg()
		var h2 := _flat()
		var ox := 100.0 if dirn > 0 else 540.0
		var p2 := _player(h2, ox, 336.0, dirn)
		var pu := SomaSoulPuppet.new()
		pu.stage_hit = h2
		pu.owner_player = p2
		pu.setup_soul(1, 1, 0.0)
		root.add_child(pu)
		scene_nodes.append(pu)
		pu.place(Vector2(ox + dirn * 220.0, 316.0))
		var n := 0
		while pu.state != 3 and n < 600:
			await physics_frame
			n += 1
		print("puppet dir ", dirn, " swap starts after ", n, " ticks, state ", pu.state)
		var tag := "puppet_%s" % ("right" if dirn > 0 else "left")
		var ticks_to_shot := [3, 15, 28]
		var done := 0
		for t in range(1, 40):
			await physics_frame
			if done < ticks_to_shot.size() and t == ticks_to_shot[done]:
				print("  t ", t, " swap from ", pu._swap_from, " to ", pu._swap_to, " copy_a ", pu._copy_a.global_position if pu._copy_a else null, " copy_b ", pu._copy_b.global_position if pu._copy_b else null, " owner ", p2.position, " sc_a ", pu._copy_a.scale if pu._copy_a else null, " off_a ", pu._copy_a.offset if pu._copy_a else null, " tex ", pu._copy_a.texture.get_size() if pu._copy_a else null, " z ", pu._copy_a.z_index if pu._copy_a else 0)
				await _shot("%s_%d" % [tag, t])
				done += 1
		await _shot("%s_after" % tag)
		print("puppet dir ", dirn, " owner at ", p2.position, " alpha ", p2.spr.modulate.a)
		p2.queue_free()
		if is_instance_valid(pu):
			pu.queue_free()
		_cleanup()
		await process_frame
	quit()
