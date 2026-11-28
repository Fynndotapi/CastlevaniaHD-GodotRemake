# Debug render (not headless): godot --path godot --script res://tests/tools/soma_souls_b2c_render.gd -- <out_prefix> [soul_name]
# Soma souls batch 2 Part B second half (SO-B2-26 .. 41) and SO-B1 Disc Armor: every soul on two hosts at once (Soma left at x 150 facing right, level 1; Soma right at x 490 facing left, level 9), hit boxes as
# green outlines (quads too), a flat floor + a wall at x 576 (StageHit), an enemy dummy ahead of each caster, PNGs at fixed ticks per soul (<prefix>_<soul>_<tick>.png), then 5 s of an
# empty world: the leftover node count is printed (must be 0 apart from objects with a long cap). Killer Fish: a pool (water) covers x < 400 below y 250, so the left caster fires in
# water and the right one out of water.
extends SceneTree
var out := "user://b2c"
var only := ""
var slope := false   # third arg "slope": a 45 degree ramp (tiles 12..17, SO-G1 shell mover check)
var world: Node2D
var overlay: Node2D
var hosts: Array = []
var stubs: Array = []
var foes: Array = []
var scene := 0
var ticks := 0
var final_wait := -1
var flat: StageHit
const FLOOR_Y := 304.0
## [name, soul local, RB guardian, ticks to capture, foe distance]
const SCENES := [
	["skele_dragon", 0x48, true, [20, 70, 100, 115, 130, 160, 260], 80],
	["r_zombie", 0x49, false, [10, 40, 90, 150, 200], 110],
	["r_phantom_bat", 0x4a, false, [8, 20, 40, 70, 110, 150], 100],
	["r_queen_medusa", 0x4b, false, [5, 20, 40, 70, 110], 120],
	["r_mummy_man", 0x4c, false, [5, 20, 50, 100, 160], 200],
	["r_grim_reaper", 0x4e, true, [100, 250, 270, 330, 450, 520], 60],
	["r_the_count", 0x4f, false, [10, 30, 60, 90, 130, 160], 200],
	["hellmont", 0x51, false, [10, 40, 80, 130, 180], 60],
	["flying_flower", 0x52, false, [10, 40, 80, 130, 190], 100],
	["pejoras_mask", 0x53, false, [10, 40, 80, 130, 200], 150],
	["peepillary", 0x54, false, [5, 15, 30, 60, 90], 60],
	["gyropyre", 0x55, false, [10, 30, 70, 120, 180], 100],
	["decapiclops", 0x56, false, [5, 20, 50, 90, 140], 140],
	["chimyriad", 0x59, false, [5, 20, 50, 90, 140, 200], 160],
	["oxocutioner", 0x58, false, [5, 25, 50, 100, 150, 190, 230], 80],
	["ryukotsuki", 0x57, false, [5, 15, 30, 45, 60, 90], 40],
	["disc_armor", 0x1d, false, [10, 25, 40, 55, 70, 90], 90],
]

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
	func _draw() -> void:
		draw_rect(Rect2(-8, -40, 16, 40), Color(0.4, 0.5, 1.0, 0.5))

class Foe extends Node2D:
	var hp := 1.0e9
	var removed := false
	var got := 0
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -40), Vector2(16, 40))]
	func receive_hit(power: float, _flags := 0) -> float:
		got += 1
		return power
	func _draw() -> void:
		draw_rect(Rect2(-8, -40, 16, 40), Color(0.9, 0.3, 0.3, 0.6))

class Overlay extends Node2D:
	var hosts: Array = []
	func _process(_d: float) -> void:
		queue_redraw()
	func _box(r) -> void:
		if r is Rect2:
			draw_rect(r, Color(0.2, 1.0, 0.3), false, 1.0)
		elif r is HitQuad:
			var pts: PackedVector2Array = r.pts.duplicate()
			pts.append(pts[0])
			draw_polyline(pts, Color(0.2, 1.0, 0.3), 1.0)
	func _draw() -> void:
		draw_rect(Rect2(0, FLOOR_Y, 640, 30), Color(0.3, 0.3, 0.35))
		if has_meta("slope"):
			var fy := FLOOR_Y
			draw_colored_polygon(PackedVector2Array([Vector2(192, fy), Vector2(288, fy - 96), Vector2(288, fy)]), Color(0.3, 0.3, 0.35))
		draw_rect(Rect2(576, 100, 16, FLOOR_Y - 100), Color(0.3, 0.3, 0.35))
		draw_rect(Rect2(0, 250, 400, FLOOR_Y - 250), Color(0.1, 0.25, 0.5, 0.35))   # the pool of the Killer Fish scene
		for h in hosts:
			if not is_instance_valid(h):
				continue
			var lists: Array = []
			if h is SomaSoulAttack:
				lists.append(h.shots)
			if h is SomaGuardian:
				lists.append(h.bats)
			for l in lists:
				for s in l:
					if is_instance_valid(s) and s.has_method("hit_rects"):
						for r in s.hit_rects():
							_box(r)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		only = args[1]
	slope = args.size() > 2 and args[2] == "slope"
	root.size = Vector2i(640, 360)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.12)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	world = Node2D.new()
	world.z_index = 60
	world.scale = Vector2(2, 2)
	root.add_child(world)
	overlay = Overlay.new()
	world.add_child(overlay)
	flat = StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var fy := int(FLOOR_Y) / 16
	for ty in range(4, fy + 2):
		for tx in range(0, 45):
			flat.set_grid_type(tx, ty, 0)
	for tx in range(0, 45):
		flat.set_grid_type(tx, fy, 1)
	for ty in range(6, fy):
		flat.set_grid_type(36, ty, 3)
	if slope:
		for k in 6:
			flat.set_grid_type(12 + k, fy - 1 - k, 0x45)
			if k > 0:
				flat.set_grid_type(12 + k, fy - k, 3)
		overlay.set_meta("slope", true)
	_start(_first())

func _first() -> int:
	if only == "":
		return 0
	for i in SCENES.size():
		if SCENES[i][0] == only:
			return i
	return 0

func _clear() -> void:
	for c in world.get_children():
		if c != overlay:
			c.queue_free()
	hosts = []
	stubs = []
	foes = []
	overlay.hosts = hosts

func _key(li: int) -> int:
	return int(SomaSouls.table()[li].id) if li < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + li

func _start(i: int) -> void:
	scene = i
	ticks = 0
	_clear()
	var s: Array = SCENES[i]
	var li: int = s[1]
	for k in 2:
		var st := Stub.new()
		st.position = Vector2(150 if k == 0 else 490, FLOOR_Y)
		st.facing = 1 if k == 0 else -1
		world.add_child(st)
		stubs.append(st)
		var foe := Foe.new()
		foe.position = st.position + Vector2(st.facing * float(s[4]), 0)
		world.add_child(foe)
		foes.append(foe)
		var level := 1 if k == 0 else 9
		var id := _key(li)
		if s[2]:
			var so := SomaSouls.new()
			so.absorbed[id] = level
			so.guardian = id
			var g := SomaGuardian.new()
			world.add_child(g)
			g.setup(st, world, so)
			g.set_physics_process(false)
			g.enemies = [foe]
			g.frame(1.0 / 60.0, true)
			hosts.append(g)
		else:
			var atk := SomaSoulAttack.new()
			world.add_child(atk)
			atk.setup(st, world, [], null)
			atk.souls.absorbed[id] = level
			atk.souls.bullet = [id, 0, 0, 0]
			atk.enemies = [foe]
			atk.request(0)
			hosts.append(atk)
	overlay.hosts = hosts
	world.move_child(overlay, world.get_child_count() - 1)

func _prep(sh: Node) -> void:   # the stage hooks a real host fills (SomaSoulAttack has no stage in this render)
	if "stage_hit" in sh and sh.stage_hit == null:
		sh.stage_hit = flat
	if "is_solid" in sh and not sh.is_solid.is_valid():
		sh.is_solid = flat.point
	if sh is SomaSoulKillerFish and not sh.water_at.is_valid():
		sh.water_at = func(p: Vector2) -> bool: return p.x < 400.0 and p.y > 250.0

func _physics_process(_d: float) -> bool:
	var dt := 1.0 / 60.0
	if final_wait >= 0:
		final_wait += 1
		if final_wait == 360:
			root.get_texture().get_image().save_png("%s_after_6s.png" % out)
			var left := world.get_children().filter(func(n): return n != overlay and n is not Stub and n is not Foe and is_instance_valid(n) and not n.is_queued_for_deletion())
			print("render: nodes left after 6 s with nobody casting: ", left.size())
			for n in left:
				print("  leftover ", n)
			return true
		return false
	ticks += 1
	var s: Array = SCENES[scene]
	var name: String = s[0]
	if name == "skele_dragon" and ticks == 100:   # Soma's weapon attack starts: the neck bites
		for st in stubs:
			st.set_meta("weapon_attack_started", true)
	for h in hosts:
		if not is_instance_valid(h):
			continue
		if h is SomaSoulAttack:
			h._physics_process(dt)
			for sh in h.shots:
				if is_instance_valid(sh):
					_prep(sh)
					if sh.has_method("step") and not (sh is SomaDllShot and sh.self_step):
						sh.step(dt)
		if h is SomaGuardian:
			for b in h.bats:
				if is_instance_valid(b):
					_prep(b)
			h.frame(dt, ticks == int(s[3][-1]) - 20 and name != "r_ghost")
	if ticks in s[3]:
		root.get_texture().get_image().save_png("%s_%s_%d.png" % [out, name, ticks])
	if ticks >= s[3][-1] + 2:
		print("scene ", name, ": foe hits ", foes.map(func(f): return f.got))
		if only == "" and scene + 1 < SCENES.size():
			_start(scene + 1)
		else:
			_clear_for_wait()
	return false

func _clear_for_wait() -> void:
	for h in hosts:
		if is_instance_valid(h):
			if h is SomaGuardian:
				h.free()
			else:
				h.queue_free()
	hosts = []
	for st in stubs:
		if is_instance_valid(st):
			st.queue_free()
	final_wait = 0
