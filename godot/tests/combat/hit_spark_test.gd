# Headless: godot --headless --path godot -s res://tests/combat/hit_spark_test.gd
# Hit spark (COMBAT.md "Hit spark"): effect type -> p_com00 anim (ctor table 0x8222d758), spawned on a damaging enemy hit, freed when done.
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1

func _init() -> void:
	check(HitSpark.anim_for(0) == 0x3f, "no element -> anim 0x3f hit")
	check(HitSpark.anim_for(0x200) == 0x0e, "ice -> hit_ice")
	check(HitSpark.anim_for(0x400) == 0x0f, "elect -> hit_inazuma")
	check(HitSpark.anim_for(0x1000) == 0x10, "dark -> hit_noroi")
	check(HitSpark.anim_for(0x800) == 0x11, "light -> hit_hikari")
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	if not FileAccess.file_exists(HitSpark.DIR + "/object.json"):
		print("skip spawn checks (fx not built)")
	else:
		var z = load("res://enemies/zombie/enemy_zombie.gd").new()
		var w := Node2D.new()
		root.add_child(w)
		z.set_physics_process(false)   # not set up (no sprite frames)
		w.add_child(z)
		z.max_hp = 100.0; z.hp = 100.0
		z.receive_hit(50.0)
		var sp: Array = w.get_children().filter(func(c): return c is HitSpark)
		check(sp.size() == 1, "enemy hit spawns one spark")
		if sp.size() == 1:
			check(sp[0].animation == "a063", "generic spark anim a063")
			var t := 0
			while is_instance_valid(sp[0]) and t < 300:
				await process_frame
				t += 1
			check(not is_instance_valid(sp[0]), "spark freed after its anim (%d frames)" % t)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
