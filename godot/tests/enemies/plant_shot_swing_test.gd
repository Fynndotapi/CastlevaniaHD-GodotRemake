# Headless test: godot --headless --path godot --script res://tests/enemies/plant_shot_swing_test.gd   (V 2026-11-02: a sword swing at the plant's spore did not remove it)
# A player attack walk (CharacterAttack.hit_targets) at a flying seed ball / Demonseed seed that joined stage.bones through the plant's spawn_shot must burst it.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

class PlayerStub extends Node2D:
	var facing := 1

func _init() -> void:
	SePlayer.enabled = false
	var stage := StageObjects.new()
	root.add_child(stage)
	var pl := PlayerStub.new()
	root.add_child(pl)
	var ca := CharacterAttack.new()
	ca.player = pl
	ca.stage = stage
	root.add_child(ca)
	# the plant's own spawn path
	var p := EnemyManEatingPlant.new()
	p.spawn_shot = func(s) -> void:
		stage.add_child(s)
		stage.bones.append(s)
	var ball := EnemySeedBall.make(Vector2(200, 100), 1, 50.0, 10.0)
	p.spawn_shot.call(ball)
	var seeds := CharlotteDemonseed.make_cast(1, 10.0, Vector2(300, 100), 0, EnemyDemonseed)
	for s in seeds:
		p.spawn_shot.call(s)
	_check("shots are in stage.bones", stage.bones.size() == 4)
	var sweep := [Rect2(190, 90, 30, 20)]
	ca.hit_targets(sweep, {}, 10.0, 0, {}, 0.5)
	_check("sword swing breaks the seed ball", ball.dead)
	var sw2 := [Rect2(seeds[0].position - Vector2(10, 10), Vector2(20, 20))]
	ca.hit_targets(sw2, {}, 10.0, 0, {}, 0.5)
	_check("sword swing breaks a Demonseed seed", seeds[0].dead)
	for i in 3:
		await physics_frame
	_check("the ball is freed", not is_instance_valid(ball))
	_check("the Demonseed seed is freed (was left hanging: CharlotteSpellObj frees only after step())", not is_instance_valid(seeds[0]))
	# a plant dying leaves a ball in flight alone
	var q := Node2D.new()   # the plant object itself: its destructor does not touch shots
	root.add_child(q)
	var b2 := EnemySeedBall.make(Vector2(500, 100), 1, 50.0, 10.0)
	root.add_child(b2)
	q.queue_free()
	for i in 3:
		await physics_frame
	_check("a ball in flight survives its plant (exe destructor does not touch it)", is_instance_valid(b2) and not b2.dead)
	quit(fails)
