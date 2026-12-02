# Headless test: godot --headless --path godot --script res://tests/survival/survival_targets_test.gd
# Survival fix list 10 (docs/SURVIVAL.md "Player attacks that pick a player target"; roadmap M5/28): what exists today. The bone shot of Soma's Skeleton soul breaks
# when a player-side bone is struck, only in Survival (the play mode feeds EnemyBone.survival). The Puppet Master soul, Nebula and the guard-box stop of the
# Gergoth soul beam are not built (no class / no remote guard regions): see the doc.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	for mode in [StageSession.MODE_SOLO, StageSession.MODE_COOP, StageSession.MODE_SURVIVAL]:
		StageSession.play_mode = mode
		var s := StageSession.new()
		root.add_child(s)
		var pl := Player.new()
		root.add_child(pl)
		pl.set_physics_process(false)
		var so := StageObjects.new()
		s.setup(pl, so, Hud.create([pl]))
		th.check("play mode %d: EnemyBone.survival = %s" % [mode, mode == 2], EnemyBone.survival == (mode == 2))
		var b := EnemyBone.new()
		b.flags = 0x80000009   # a player-side bone
		root.add_child(b)
		b.struck()
		th.check("play mode %d: a struck player-side bone %s" % [mode, "breaks" if mode == 2 else "stays"], b.dead == (mode == 2))
		b.free()
		s.free()
		pl.free()
	StageSession.play_mode = StageSession.MODE_SOLO
	EnemyBone.survival = false
	th.finish()
