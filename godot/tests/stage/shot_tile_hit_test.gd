# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/stage/shot_tile_hit_test.gd
# SO-P6-3: element tile-hit effect 0x82482d38 (ShotTileHit): groups, once / done, puffs and hit objects free themselves.
extends SceneTree
var th := TestHarness.new(self)
func _init() -> void:
	_run()

func _run() -> void:
	th.check("plan fire wins", ShotTileHit.plan(0x340).se == 0x17b and ShotTileHit.plan(0x340).group == "fire")
	th.check("plan ice / lightning / physical", ShotTileHit.plan(0x200).se == 0x17c and ShotTileHit.plan(0x400).se == 0x17a and ShotTileHit.plan(0x40).se == 0x2a and ShotTileHit.plan(0x40).anim == 0x3f)
	th.check("plan none", ShotTileHit.plan(0x2).is_empty())
	var world := Node2D.new()
	root.add_child(world)
	var st := {}
	var pl := ShotTileHit.spawn(world, Vector2(10, 10), 0x100, st)
	th.check("fire: group fire, SE 0x17b, emitter made 1 puff at once", pl.group == "fire" and pl.se == 0x17b and st.done)
	await process_frame
	th.check("fire: emitter + first puff exist after a frame", world.get_children().size() == 2, str(world.get_children().size()))
	for i in 30:   # 0.5 s
		for c in world.get_children():
			c._physics_process(1.0 / 60.0)
	var puffs := world.get_children().filter(func(c): return c is ShotTileHit.Puff)
	th.check("fire: second puff after 0.3 s", puffs.size() == 2, str(puffs.size()))
	for i in 120:
		for c in world.get_children():
			if is_instance_valid(c) and not c.is_queued_for_deletion():
				c._physics_process(1.0 / 60.0)
	var alive := world.get_children().filter(func(c): return not c.is_queued_for_deletion())
	th.check("fire: puffs free themselves within ~1 s (anim end; without assets they stay: tolerated)", alive.size() == 0 or not ResourceLoader.exists("res://assets/fx/common/com00.opd"), str(alive.size()))
	var w2 := Node2D.new()
	root.add_child(w2)
	var p2 := ShotTileHit.spawn(w2, Vector2.ZERO, 0x40, {})
	var hit: Node = w2.get_children()[0]
	th.check("physical 0x40: SE 0x2a + one hit object at scale 0.5", p2.se == 0x2a and w2.get_children().size() == 1 and hit.scl == 0.5)
	var w3 := Node2D.new()
	root.add_child(w3)
	var s3 := {"once": true}
	ShotTileHit.spawn(w3, Vector2.ZERO, 0x400, s3)
	ShotTileHit.spawn(w3, Vector2.ZERO, 0x400, s3)
	th.check("once: the second contact makes nothing", w3.get_children().size() == 1)
	var w4 := Node2D.new()
	root.add_child(w4)
	var s4 := {}
	ShotTileHit.spawn(w4, Vector2.ZERO, 0x400, s4)
	ShotTileHit.spawn(w4, Vector2.ZERO, 0x400, s4)
	th.check("not once: every contact makes one", w4.get_children().size() == 2)
	th.finish()
