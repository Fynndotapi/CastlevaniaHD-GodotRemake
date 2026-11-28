# Headless test: godot --headless --path godot --script res://tests/enemies/medusa_effects_free_test.gd   (docs/enemies/medusa.md step 11)
# The death spark, the flame-blob burst and the flight loop sound belong to no one once started: kill a flying head, free it at once, and after 5 s nothing of it
# is left on the stage; a head freed while flying drops its loop sound node.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

const DT := 1.0 / 60.0

func _mk(root: Node) -> EnemyMedusaHead:
	var e := EnemyMedusaHead.new()
	root.add_child(e)
	e.setup("res://assets/enemies/medusa", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/medusa/enemy.json")), null)
	e.zone = Rect2(0, 0, 100000, 100)
	e.delay = 0.0
	return e

func _init() -> void:
	SePlayer.enabled = true   # the loop player is only made with sound on (headless uses the dummy audio driver)
	var root := Node2D.new()
	get_root().add_child(root)
	var e := _mk(root)
	for i in 100:
		e._physics_process(DT)
	_check("flying", e.state == 3)
	var loops := root.get_children().filter(func(c): return c is AudioStreamPlayer2D)
	_check("the flight loop sound is a node on the stage", loops.size() == 1 and e.se_loop_on, str(loops.size()))
	e.kill()
	e._physics_process(DT)
	e._physics_process(DT)
	_check("death stopped the loop sound", not e.se_loop_on)
	var spawned := root.get_child_count()
	e.free()   # owner gone while its spark and burst emitter still run
	await physics_frame
	var alive := root.get_children().filter(func(c): return c is FxBurst or c is FxBlob or c is FxSprite)
	_check("effects outlive the owner for now", alive.size() >= 1, str(alive.size()))
	for i in 360:
		await physics_frame
	_check("5 s after the death nothing is left (%d children before)" % spawned, root.get_child_count() == 0, str(root.get_children().map(func(c): return c.get_class())))
	# freed while flying
	var g := _mk(root)
	for i in 100:
		g._physics_process(DT)
	_check("loop node made", root.get_children().any(func(c): return c is AudioStreamPlayer2D))
	g.free()
	await physics_frame
	await physics_frame
	_check("freed head took its loop sound with it", not root.get_children().any(func(c): return c is AudioStreamPlayer2D), str(root.get_child_count()))
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
