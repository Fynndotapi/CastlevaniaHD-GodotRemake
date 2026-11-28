# Headless test: godot --headless --path godot --script res://tests/characters/weapon_arts_alucard_free2_test.gd
# Checklist step 12 for the Alucard weapon-art rows 8 / 10 / 11 / 12 / 13 / 15 / 20 / 22 / 23 / 24 every object, with its owner removed after 0.25 s,
# ends and frees itself (by its own life: the fireball 60 s, the Shotel 60 s straight on, the Kaiser / Rapier flurry: removed at once by its host slot, WA-AL11d) and leaves nothing in the world (docs/attacks/art/weapon-art-alucard.md).
# suite-timeout: 400   (about 133 s alone: the fireball / Shotel cases wait for the 60 s shot life)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	create_timer(900.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(2))
	_run.call_deferred()

## Scripted nodes added to the root since `before` (the shared SePlayer / scene helpers are scriptless nodes and stay).
func _left(before: int) -> Array:
	return root.get_children().slice(before).filter(func(c): return c.get_script() != null)

func _run() -> void:
	var spawn := func(n: Node) -> void: root.add_child(n)
	var cases := {
		"row 8 Agni charge": func(pt, cp): var o := ArtCharge.new(); o.setup_art(1, pt, cp, ArtCharge.AGNI, spawn); return o,
		"row 8 Agni flame ring": func(pt, cp): var o := AgniFlameArt.new(); o.setup_art(1, pt, cp); return o,
		"row 10 Indra charge": func(pt, cp): var o := ArtCharge.new(); o.setup_art(1, pt, cp, ArtCharge.INDRA, spawn); return o,
		"row 11 Kaiser flurry": func(pt, cp): var o := FistFlurryArt.new(); o.setup_art(1, pt, cp, false); return o,
		"row 23 Rapier flurry": func(pt, cp): var o := FistFlurryArt.new(); o.setup_art(-1, pt, cp, true); return o,
		"row 12 Tulkas fireball": func(pt, cp): var o := TulkasFireballArt.new(); o.setup_art(1, pt, cp); return o,
		"row 13 Great Sword wave": func(pt, cp): var o := GreatSwordWaveArt.new(); o.setup_art(-1, pt, cp, 84); return o,
		"row 15 Shotel": func(pt, cp): var o := ShotelArt.new(); o.setup_art(1, pt, cp); return o,
		"row 20 Holy Sword": func(pt, cp): var o := HolySwordArt.new(); o.setup_art(1, pt, cp); return o,
		"row 22 Rahab charge": func(pt, cp): var o := ArtCharge.new(); o.setup_art(1, pt, cp, ArtCharge.RAHAB, spawn); return o,
		"row 22 Rahab frost": func(pt, cp): var o := RahabArt.new(); o.setup_art(1, pt, cp, spawn); return o,
		"row 24 Laevatain charge": func(pt, cp): var o := ArtCharge.new(); o.setup_art(1, pt, cp, ArtCharge.LAEVATAIN, spawn); return o,
		"row 24 Laevatain pillars": func(pt, cp): var o := LaevatainArt.new(); o.setup_art(1, pt, cp, spawn); return o,
	}
	for name in cases:
		var before := root.get_child_count()
		var owner_node := Node2D.new()
		owner_node.position = Vector2(300, 480)
		root.add_child(owner_node)
		var o: Node2D = cases[name].call(Callable(owner_node, "get_position"), Vector2(300, 450))
		root.add_child(o)
		for i in 15:
			await physics_frame
		_check(name + ": alive while the owner is there", is_instance_valid(o) and not o.dead)
		owner_node.queue_free()
		var n := 0
		while n < 4500 and not _left(before).is_empty():   # 75 s: the 60 s lives end
			await physics_frame
			n += 1
		_check(name + ": freed itself and its children after the owner left", _left(before).is_empty(), "frames " + str(n) + " left " + str(_left(before).map(func(c): return c.get_script().resource_path)))
		for c in _left(before):
			c.queue_free()
		await physics_frame
	print("weapon_arts_alucard_free2_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
