# Debug render (not headless): godot --path godot --script res://tests/tools/subweapon_render.gd -- <out prefix> [levels e.g. 1,5,9] [ids e.g. 1551,1553] [jonathan|simon]
# C6 (M2/22): every Jonathan subweapon (1551..1567), both facings, levels 1 / 5 / 9, on a floor with a wall at the right: snapshots at 0.2 / 0.8 / 1.6 s
# after the throw, then the thrower is released / removed and the leftover node count 5 s after the end is printed (must be 0). Images: <prefix>_<id>_L<lvl>_f<facing>_<n>.png
extends SceneTree
const FLOOR := 480
var CHAR := "jonathan"   # optional last user arg "simon": the same objects through Simon's kit
var pre := "user://sw"
var levels: Array = [1, 5, 9]
var ids: Array = range(1551, 1568)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	if a.size() > 1: levels = Array(a[1].split(",")).map(func(x): return int(x))
	if a.size() > 2: ids = Array(a[2].split(",")).map(func(x): return int(x))
	if a.size() > 3: CHAR = a[3]
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	_run.call_deferred()

func _run() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.45, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-1000, -1000)
	bg.z_index = -4000
	root.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(400, FLOOR - 60)
	cam.zoom = Vector2(2, 2)
	root.add_child(cam)
	for id in ids:
		for lvl in levels:
			for facing in [1, -1]:
				await _one(id, lvl, facing)
	quit(0)

func _one(id: int, lvl: int, facing: int) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.25, 0.25)
	floor_r.size = Vector2(960, 40)
	floor_r.position = Vector2(0, FLOOR)
	floor_r.z_index = -3999
	world.add_child(floor_r)
	var wall := ColorRect.new()
	wall.color = Color(0.25, 0.25, 0.25)
	wall.size = Vector2(16, 200)
	wall.position = Vector2(640, FLOOR - 160)
	wall.z_index = -3999
	world.add_child(wall)
	var hit := StageHit.new()
	hit.w = 60; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 3
	for ty in range(FLOOR / 16 - 10, FLOOR / 16):
		hit.data[(ty * hit.w + 40) * 2 + 1] = 3
	var p := Player.new()
	var simon := CHAR == "simon"
	p.def = load("res://characters/simon/simon.tres" if simon else "res://characters/jonathan/jonathan.tres")
	var cid := 10 if simon else 3
	p.hit = hit
	p.use_script = true
	p.fx = 320.0 if facing > 0 else 560.0
	p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(p.fx, FLOOR)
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
	var holding := [true]
	sw.b_held = func() -> bool: return holding[0]
	p.mp = 200.0; p.max_mp = 200.0
	await physics_frame
	sw.request(CharacterSpells.SLOT_B)
	var n := 0
	var snaps := {12: 0, 48: 1, 60: 3, 72: 4, 96: 2}
	for f in 100:
		await physics_frame
		if snaps.has(f):
			await process_frame
			root.get_texture().get_image().save_png("%s_%d_L%d_f%d_%d.png" % [pre, id, lvl, facing, snaps[f]])
	holding[0] = false
	# the throw is over: wait until every object ended on its own (cap 70 s sim time), then 5 s more
	var waited := 0
	while world.get_child_count() > 3 and waited < 4200:   # floor, wall, player
		await physics_frame
		waited += 1
	for i in 300:
		await physics_frame
	var left := world.get_children().filter(func(c): return c != floor_r and c != wall and c != p)
	print("%d L%d f%d: ended after %.1f s, %d leftover(s) 5 s later %s" % [id, lvl, facing, waited / 60.0, left.size(), left.map(func(c): return c.get_class())])
	world.queue_free()
	await process_frame
