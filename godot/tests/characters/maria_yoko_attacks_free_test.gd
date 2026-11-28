# Headless test: godot --headless --path godot --script res://tests/characters/maria_yoko_attacks_free_test.gd [-- maria|yoko|charlotte|shanoa]
# M2/22 step 12 for Charlotte's book swing and Shanoa's X hand (stand / crouch / air swings: accepted, nothing left after the caster is removed), Maria (Doves, Qing Long, Zhu Que, Bai Hu, Hymn, Xuan Wu) and Yoko (staff, Holy Flames, Blue Splash, Holy Lightning): every attack at level 1 facing right and
# level 9 facing left, in the air too for the spells that may be cast there: the cast is accepted, spell casts make nodes, and when the caster (player + spell host) is removed
# mid-flight nothing is left in the world (shots, birds, afterimage trails, notes, flames, chain segments, sparks free themselves).
# suite-timeout: 600
extends SceneTree
const Rig := preload("res://tests/tools/char_attack_rig.gd")
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	SePlayer.enabled = false
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = 16.0
	var chars: Array = [9, 8, 7, 6]
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		chars = [{"yoko": 8, "charlotte": 7, "shanoa": 6}.get(a[0], 9)]
	for cid in chars:
		for e in Rig.attacks(cid):
			await _one(cid, e, 1, 1, false)
			await _one(cid, e, 9, -1, false)
			if e[1] == "b" and e[0] != "hymn":   # the Hymn cannot be cast in the air (maria_test)
				await _one(cid, e, 5, 1, true)
	print("maria_yoko_attacks_free_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _one(cid: int, e: Array, lvl: int, facing: int, air: bool) -> void:
	var rig: Dictionary = Rig.make(root, cid, facing, false)
	var world: Node2D = rig.world
	var p: Player = rig.p
	var st: int = e[2] if e[1] == "x" else 0
	Rig.stance(rig, st, false)
	for i in 6:
		await physics_frame
	Rig.stance(rig, st, true)
	if air:
		p.on_ground = false
		p.fy = Rig.FLOOR - 60.0
		p.position.y = p.fy
	var n0 := world.get_child_count()
	var tag := "%s L%d f%d%s" % [e[0], lvl, facing, " air" if air else ""]
	_eq(tag + " cast accepted", Rig.cast(rig, e[1], e[2], lvl), true)
	var made := 0
	for i in 40:
		await physics_frame
		made = maxi(made, world.get_child_count() - n0)
		if i == 4 and e[1] == "rb":
			_eq(tag + " Xuan Wu active (no object, a state)", p.skill.active, true)
	if e[1] == "b":
		_eq(tag + " made nodes", made > 0, true)
	p.queue_free()   # the caster goes away mid-flight
	var left := -1
	for i in 4200:
		await physics_frame
		if world.get_child_count() == 0:
			left = i
			break
	if left < 0:
		fails += 1
		print("FAIL ", tag, ": leftovers after 70 s: ", world.get_children().map(func(c): return c.get_class() + ":" + str(c.get_script().resource_path.get_file() if c.get_script() else "")))
	world.queue_free()
	await process_frame
