# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_free_test.gd
# C6 (M2/22): every Jonathan subweapon object (shots, flames, splash, trails, ghosts, pages, ribbons, blasts) frees itself when the thrower
# (player + host) is removed mid-flight, at levels 1 and 9; and EnemyAxe A-K1 (knock x unit(region vector)).
# suite-timeout: 300   (68 real-time cases, about 170 s alone; more under --jobs 3)
extends SceneTree
const FLOOR := 480
var CHAR := "jonathan"   # optional last user arg "simon": the same objects through Simon's kit
const DT := 1.0 / 60.0
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	SePlayer.enabled = false
	_axe_knock()
	var a := OS.get_cmdline_user_args()   # optional: -- simon [first id [last id]] (Simon's kit; the retro ids 1563..1567 are the ones Simon throws)
	var first := 1551
	var last := 1567
	if a.size() > 0: CHAR = a[0]
	if a.size() > 1: first = int(a[1])
	if a.size() > 2: last = int(a[2])
	for id in range(first, last + 1):
		for lvl in [1, 9]:
			for facing in [1, -1]:
				await _one(id, lvl, facing)
	print("subweapon_free_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _axe_knock() -> void:
	var a := EnemyAxe.new()
	root.add_child(a)
	a.set_physics_process(false)
	a.launch(1, 1)
	a.position = Vector2(100, 100)
	HitCheck.mark_attack(a, Vector2(50, 100), 300.0, Vector2(600, 0))   # BS-I-2: the region vector decides the direction, not the contact point
	a.take_player_hit(10.0, 0, Vector2.ZERO)
	_eq("A-K1: velocity = knock x unit(region vector)", a.vel.is_equal_approx(Vector2(300, 0)), true)
	var b := EnemyAxe.new()
	root.add_child(b)
	b.set_physics_process(false)
	b.launch(1, 1)
	var v0 := b.vel
	b.take_player_hit(10.0, 0, Vector2.ZERO)
	_eq("A-K1: no knock value -> reversed", b.vel, -v0)
	a.queue_free()
	b.queue_free()

func _one(id: int, lvl: int, facing: int) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var hit := StageHit.new()
	hit.w = 60; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for c in hit.w * hit.h:
		hit.data[c * 2] = 0 if c / hit.w >= (FLOOR >> 4) else 1   # room 1 above the floor, room-0 "outside" below it: the +0x15e pre-check (SO-P6-2) lets a floor contact count
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 3
	var p := Player.new()
	var simon := CHAR == "simon"
	p.def = load("res://characters/simon/simon.tres" if simon else "res://characters/jonathan/jonathan.tres")
	var cid := 10 if simon else 3
	p.hit = hit
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	p.facing = facing
	world.add_child(p)
	var save := SaveData.new()
	save.init_character(cid, ItemCatalog.START_EQUIPMENT["Simon" if simon else "Jonathan"])
	var sw: BelmontSubweapons
	var so := StageObjects.new()
	so.hit = hit
	if simon:
		CharacterRegistry.kit(10).build(p, so, save)
		sw = p.soul as BelmontSubweapons
		sw.world = world
	else:
		var atk := JonathanAttack.new()
		p.add_child(atk)
		atk.setup_jonathan(p, null, p.def, save)
		p.attack = atk
		sw = BelmontSubweapons.new()
		p.add_child(sw)
		sw.setup_belmont(p, world, p.def, atk, save)
		sw.stage = so
		p.soul = sw
	save.set_equip(cid, 8, id)
	save.set_subweapon_counter(cid, id, 0 if lvl == 1 else int(SaveData.LEVEL_THRESHOLDS[lvl - 2]))
	if save.subweapon_level(cid, id) == 0:
		save.set_count(id, 1)
	sw.reload_slots()
	sw.b_held = func() -> bool: return true
	p.mp = 200.0; p.max_mp = 200.0
	await physics_frame
	sw.request(CharacterSpells.SLOT_B)
	var made := sw.shots.size()
	for i in 20:
		await physics_frame
	# the thrower goes away mid-flight
	p.queue_free()
	var left := -1
	for i in 900:   # 15 s: longer than every life cap but the 60 s knife (which ends on the room / floor long before)
		await physics_frame
		if world.get_child_count() == 0:
			left = i
			break
	var tag := "%d L%d f%d" % [id, lvl, facing]
	if left < 0:
		fails += 1
		print("FAIL ", tag, ": leftovers after 15 s: ", world.get_children().map(func(c): return c.get_class() + ":" + str(c.get_script().resource_path.get_file() if c.get_script() else "")))
	_eq(tag + " made shots", made > 0 or id == BelmontSubweapons.WRECKING_BALL, true)
	world.queue_free()
	await process_frame
