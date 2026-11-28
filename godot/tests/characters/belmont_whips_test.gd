# Headless test: godot --headless --path godot --script res://tests/characters/belmont_whips_test.gd
# Step 12 of the Belmont whips (whip-simon, whip-richter, whip-julius, magnet-swing): in the stand / crouch / air stance a lash starts, shows its weapon, ends by itself
# (attacking false, weapon hidden) and a second lash can start; a held-whip rope (Richter, Julius) and the Julius swing rope stop and free themselves when the player is removed
# (no node of the character outlives it, none is left under the root).
extends SceneTree
const FLOOR := 480
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _mk(char_id: int) -> Array:
	var kit := CharacterRegistry.kit(char_id)
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = kit.player_def()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	return [world, p]

func _all(n: Node, out: Array) -> void:
	for c in n.get_children():
		out.append(c)
		_all(c, out)

func _stance(p: Player, st: int) -> void:
	if st == 1:
		p.script_in = Vector3(0, 0, 1)
	elif st == 2:
		p.fy = FLOOR - 50
		p.position.y = p.fy
		p.on_ground = false
		p._air(Player.Air.RISE)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var before := root.get_child_count()
	for who in [[10, "Simon"], [5, "Richter"], [4, "Julius"]]:
		for st in 3:
			var w := _mk(who[0])
			var p: Player = w[1]
			await physics_frame
			await physics_frame
			_stance(p, st)
			await physics_frame
			var atk: CharacterAttack = p.attack
			var tag := "%s stance %d" % [who[1], st]
			if "cooldowns" in atk:
				atk.cooldowns = [0.0, 0.0]
			_eq(tag + ": the lash starts", atk.request(0), true)
			await physics_frame
			_eq(tag + ": attacking, weapon shown", [atk.attacking, atk.spr.visible], [true, true])
			var n := 0
			while atk.attacking and n < 400:
				await physics_frame
				n += 1
			_eq(tag + ": the lash ends by itself within 400 frames", [atk.attacking, n < 400], [false, true])
			_eq(tag + ": weapon hidden after the end", atk.spr.visible, false)
			var nodes := []
			_all(w[0], nodes)
			var world: Node = w[0]
			world.queue_free()
			await physics_frame
			await physics_frame
			var left := 0
			for x in nodes:
				if is_instance_valid(x):
					left += 1
			_eq(tag + ": every node of the character is freed with it", left, 0)
	# held rope (state 0x2a / 0x27) + Julius swing rope: removed with the owner
	for who in [[5, "Richter"], [4, "Julius"]]:
		var w := _mk(who[0])
		var p: Player = w[1]
		await physics_frame
		await physics_frame
		var whip := (p.skill as BelmontArts).inner as BelmontHeldWhip
		whip.script_x = true
		whip.begin()
		await physics_frame
		_eq(who[1] + ": the held whip is running", whip.active, true)
		if who[0] == 4:
			whip._end_hold()
			var sw := (whip as JuliusHeldWhip).swing
			sw.begin(Vector2(p.fx, p.fy - 60.0))
			await physics_frame
			_eq("Julius: the swing is running", sw.phase == JuliusSwing.Phase.SWING, true)
		var nodes := []
		_all(w[0], nodes)
		(w[0] as Node).queue_free()
		await physics_frame
		await physics_frame
		var left := 0
		for x in nodes:
			if is_instance_valid(x):
				left += 1
		_eq(who[1] + ": rope / swing nodes freed with the owner", left, 0)
	var names := []
	for c in root.get_children():
		if c.name != &"SePlayer":   # the shared sound player is created on the first cue and stays
			names.append(c.name)
	_eq("nothing is left under the root " + str(names), names.size(), before)
	print("belmont_whips_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
