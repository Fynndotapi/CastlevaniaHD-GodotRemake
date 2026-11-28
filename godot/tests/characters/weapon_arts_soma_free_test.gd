# Headless test: godot --headless --path godot --script res://tests/characters/weapon_arts_soma_free_test.gd
# Checklist step 12 for Soma's weapon-art rows 0 / 1 / 2 / 3 / 4 / 5 / 0x12 (docs/attacks/art/weapon-art-00..05, 18):
# (a) every art object, with its owner removed after 0.25 s, ends and frees itself and leaves nothing scripted in the world;
# (b) the whole art through a real Soma (command + hand weapon): the player removed 0.25 s in, nothing of the art is left 5 s later.
extends SceneTree
const FLOOR := 480
const D := BelmontCommands.DOWN
const R := BelmontCommands.RIGHT
const X := BelmontCommands.X
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	create_timer(600.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(2))
	_run.call_deferred()

## Scripted nodes added to the root since `before` (shared SePlayer / scene helpers are scriptless nodes and stay).
func _left(before: int) -> Array:
	return root.get_children().slice(before).filter(func(c): return c.get_script() != null)

func _run() -> void:
	SePlayer.enabled = false
	var cases := {
		"row 0 Claimh Solais": func(pt, cp): var o := ClaimhSolaisArt.new(); o.setup_art(1, pt, cp); return o,
		"row 0 Claimh Solais (facing left)": func(pt, cp): var o := ClaimhSolaisArt.new(); o.setup_art(-1, pt, cp); return o,
		"row 1 Gungner": func(pt, cp): var o := GungnerArt.new(); o.setup_art(1, pt, cp); return o,
		"row 2 Death Scythe": func(pt, cp): var o := DeathScytheArt.new(); o.setup_art(-1, pt, cp); return o,
		"row 5 Iai flash": func(pt, cp): var o := IaiFlashArt.new(); o.setup_art(1, pt, cp); return o,
		"row 0x12 Masamune": func(pt, cp): var o := MasamuneArt.new(); o.setup_art(-1, pt, cp); return o,
	}
	for name in cases:
		var before := root.get_child_count()
		var owner_node := Node2D.new()
		owner_node.position = Vector2(300, 480)
		root.add_child(owner_node)
		var o: Node2D = cases[name].call(Callable(owner_node, "get_position"), Vector2(300, 450))
		root.add_child(o)
		for i in 5:   # the Iai flash lives 0.15 s
			await physics_frame
		_check(name + ": alive while the owner is there", is_instance_valid(o) and not o.dead)
		owner_node.queue_free()
		var n := 0
		while n < 600 and not _left(before).is_empty():   # 10 s
			await physics_frame
			n += 1
		_check(name + ": freed itself and its children after the owner left", _left(before).is_empty(), "frames " + str(n) + " left " + str(_left(before).map(func(c): return c.get_script().resource_path)))
		for c in _left(before):
			c.queue_free()
		await physics_frame
	# (b) through a real Soma: item rows of weaponset (id 51 + row): 78 Claimh Solais, 124 Gungner, 0 Death Scythe, 79 greatsword (lunge), 5 axe (spin), 12 katana (Iai), 10 Masamune
	var items := {78: "row 0", 124: "row 1", 0: "row 2", 79: "row 3", 5: "row 4", 12: "row 5", 10: "row 0x12"}
	for item in items:
		for facing in [1, -1]:
			await _player_case(item, items[item] + " f" + str(facing), facing)
	print("weapon_arts_soma_free_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)

func _player_case(item: int, label: String, facing: int) -> void:
	var before := root.get_child_count()
	var world := Node2D.new()
	root.add_child(world)
	var hit := StageHit.new()
	hit.w = 60; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/soma/soma.tres")
	p.hit = hit
	p.use_script = true
	p.fx = 400.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(400, FLOOR)
	p.facing = facing
	world.add_child(p)
	var atk := SomaAttack.new()
	p.add_child(atk)
	atk.setup_default(p, null)
	p.attack = atk
	var arts := WeaponArts.new()
	p.add_child(arts)
	arts.setup_weapon_arts(p, SaveData.new(), null)
	await physics_frame
	var d := ItemDef.of(51 + item)
	atk.set_hands(d, d)
	p.mp = 100.0
	var fwd := R if facing > 0 else BelmontCommands.LEFT
	for w in [D, D | fwd, fwd, fwd | X]:
		arts.script_keys = w
		await physics_frame
	arts.script_keys = 0
	for i in 15:   # 0.25 s into the art
		await physics_frame
	_check(label + ": the art is running", arts.running >= 0, "running " + str(arts.running))
	var live: Array = WeaponCasts.live(atk)
	for o in live:
		if is_instance_valid(o) and "terrain" in o:
			o.terrain = hit
	world.queue_free()   # owner (and the objects parented to the stage / world) removed
	for i in 360:   # 6 s
		await physics_frame
	_check(label + ": nothing scripted left 6 s after the owner was removed", _left(before).is_empty(), str(_left(before).map(func(c): return c.get_script().resource_path)))
	for c in _left(before):
		c.queue_free()
	await physics_frame
