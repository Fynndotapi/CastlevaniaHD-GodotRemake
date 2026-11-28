# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_sounds_test.gd   (roadmap M1/21)
# Recording stub = SePlayer.played (cue names in order). Checks the enemy trigger -> cue mapping of docs/enemies/SOUNDS.md.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _json(dir: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s/enemy.json" % dir))

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(1000, 200)
	root.add_child(target)

	SePlayer.played.clear()
	var g := EnemyGhost.new()
	g.position = Vector2(100, 100)
	root.add_child(g)
	g.setup("res://assets/enemies/sf_bor", _json("sf_bor"), target)
	await physics_frame
	await physics_frame
	_check("ghost appears: SE_EN_GHOST_SHUTSUGEN", SePlayer.played.has("SE_EN_GHOST_SHUTSUGEN"), str(SePlayer.played))
	SePlayer.played.clear()
	g._on_death()
	_check("ghost death: no sound at the kill (state 4 plays it in the next Think)", SePlayer.played.is_empty(), str(SePlayer.played))
	for i in 3:
		await physics_frame
	_check("ghost death: SE_EN_ZAKO_OUT_SMALL", SePlayer.played == ["SE_EN_ZAKO_OUT_SMALL"], str(SePlayer.played))

	SePlayer.played.clear()
	var e := EnemyEye.new()
	e.position = Vector2(200, 200)
	root.add_child(e)
	e.setup("res://assets/enemies/eye", _json("eye"), target)
	await physics_frame
	e._on_death()
	_check("eye death: no sound at the kill (it comes with each state 5 burst)", SePlayer.played.is_empty(), str(SePlayer.played))
	for i in 4:
		await physics_frame
	_check("eye death: SE_EN_ZAKO_OUT_SMALL", SePlayer.played.has("SE_EN_ZAKO_OUT_SMALL"), str(SePlayer.played))

	SePlayer.played.clear()
	var sp := EnemySpittleBone.new()
	sp.position = Vector2(200, 299.5)
	sp.facing = 1
	root.add_child(sp)
	sp.setup("res://assets/enemies/boosk", _json("boosk"), target)
	await physics_frame
	sp._on_death()
	_check("spittle bone death: SE_EN_SKEL_SMALL_OUT", SePlayer.played.has("SE_EN_SKEL_SMALL_OUT"), str(SePlayer.played))

	SePlayer.played.clear()
	var b := EnemyBone.new()
	b.vel = Vector2(80, -50)
	root.add_child(b)
	_check("bone thrown: SE_EN_SKELTON_NAGE", SePlayer.played.has("SE_EN_SKELTON_NAGE"), str(SePlayer.played))
	b._bounce()
	_check("bone bounce: SE_EN_SOCCERBOY_BOUND", SePlayer.played.has("SE_EN_SOCCERBOY_BOUND"), str(SePlayer.played))

	SePlayer.played.clear()
	var z := EnemyZombie.new()
	z.position = Vector2(300, 200)
	root.add_child(z)
	z.setup("res://assets/enemies/zombi", _json("zombi"), target)
	z.receive_hit(99999.0, 0x20)
	_check("zombie hit + death cues (VX_ZONBIE_OUT is 50 %, not asserted)", SePlayer.played.has("SE_HIT_SLASH") and SePlayer.played.has("SE_EN_ZOMBI_OUT"), str(SePlayer.played))

	print("DONE fails=", fails)
	quit(1 if fails else 0)
