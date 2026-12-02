# Headless test: godot --headless --path godot --script res://tests/enemies/plant_shots_breakable_test.gd   (docs/enemies/syoku.md "Shots", V 2026-10-30)
# Both Man-eating Plant projectiles (seed ball, Demonseed seed) must be breakable by a player attack (CharacterAttack._apply_boxes -> take_player_hit).
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	SePlayer.enabled = false
	var ball := EnemySeedBall.make(Vector2(100, 100), 1, 50.0, 10.0)
	root.add_child(ball)
	th.check("seed ball: has a target box", ball.has_method("hurt_rect") and ball.hurt_rect().has_point(ball.position))
	th.check("seed ball: alive and harmful", not ball.dead and ball.harmful)
	ball.take_player_hit(5.0, 0, Vector2.ZERO)
	th.check("seed ball: a player hit breaks it", ball.dead and not ball.harmful)
	var seeds := CharlotteDemonseed.make_cast(1, 10.0, Vector2(300, 100), 0, EnemyDemonseed)
	th.check("demonseed: 3 seeds", seeds.size() == 3, str(seeds.size()))
	for s in seeds:
		root.add_child(s)
	var s0: EnemyDemonseed = seeds[0]
	th.check("demonseed seed: has a target box", s0.hurt_rect().has_point(s0.position))
	s0.take_player_hit(5.0, 0, Vector2.ZERO)
	th.check("demonseed seed: a player hit breaks it", s0.dead and not s0.harmful)
	th.check("demonseed: the others are untouched", not seeds[1].dead and not seeds[2].dead)
	th.finish()
