# Headless test: godot --headless --path godot --script res://tests/characters/body_trail_test.gd --fixed-fps 60
# Body afterimage trail (DLL effect event 1) in normal play for the characters with ability bit 2 (obj+0x210: Soma 0x83, Alucard 0x123), none for the
# others (Jonathan 0x41); stopped while dead (gate 0x82464e20). EFFECTS.md "Player DLL effect events", CHARACTERS.md "Colour variants" neighbour section.
extends SceneTree
const FLOOR := 480
var fails := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var want := {CharacterRegistry.SOMA: true, CharacterRegistry.ALUCARD: true, CharacterRegistry.JONATHAN: false, CharacterRegistry.FUMA: false}
	for cid in want:
		var kit := CharacterRegistry.kit(cid)
		var p := Player.new()
		p.def = kit.player_def()
		p.hit = h
		p.use_script = true
		p.fx = 300.0; p.fy = FLOOR; p.on_ground = true
		p.position = Vector2(300, FLOOR)
		world.add_child(p)
		kit.build(p, null, SaveData.new())
		if want[cid]:
			# BT-F1: no sample before the sprite is placed: standing still for 30 frames, no ghost has the unplaced (0, 0) offset or lies below the feet line
			for i in 30:
				await physics_frame
				if p.body_trail != null:
					for g in p.body_trail.ghosts():
						if g.pos.y > p.global_position.y + 1.0 or (g.off as Vector2) == Vector2.ZERO and p.spr.position != Vector2.ZERO:
							_eq(p.def.key + ": BT-F1 ghost sampled before the sprite was placed", g.off, p.spr.position)
		else:
			await physics_frame
		p.script_in = Vector3(1, 0, 0)   # walk right
		for i in 30:
			await physics_frame
		p.script_in = Vector3.ZERO
		var has: bool = p.body_trail != null and p.body_trail.shown and p.body_trail.ghosts().size() > 0
		_eq("%s: body trail in normal play = %s (ability mask 0x%x)" % [p.def.key, want[cid], p.def.ability_mask], has, want[cid])
		if want[cid]:
			var g: Array = p.body_trail.ghosts()
			_eq(p.def.key + ": ghosts lag behind the walking body", float(g[-1].pos.x) < p.global_position.x, true)
			p.dead = true
			await physics_frame
			_eq(p.def.key + ": dead stops the trail", p.body_trail.shown, false)
		p.queue_free()
		await physics_frame
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)
