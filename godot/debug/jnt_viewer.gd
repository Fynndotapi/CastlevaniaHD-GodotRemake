# jnt2 skeleton viewer (docs/JNT2.md): every godot/assets/enemies/<id> with a skeleton.json. Run: godot --path godot res://debug/jnt_viewer.tscn
# Left/Right = asset, Up/Down = animation, F = flip, Esc quits. `-- --shot <id> <anim> <ticks>` saves res://_jnt_shot.png and exits.
extends Node2D
const ROOT := "res://assets/enemies/"
var ids: Array[String] = []
var ai := 0
var an := 0
var player := JntPlayer.new()
var label := Label.new()

func _ready() -> void:
	for d in DirAccess.get_directories_at(ROOT):
		if FileAccess.file_exists(ROOT + d + "/skeleton.json"):
			ids.append(d)
	player.position = Vector2(640, 440)
	player.scale = Vector2(3, 3)
	add_child(player)
	label.position = Vector2(16, 12)
	add_child(label)
	var a := OS.get_cmdline_user_args()
	var k := a.find("--shot")
	if k >= 0:
		_shot(a[k + 1], int(a[k + 2]), int(a[k + 3]))
		return
	_load(ids.find("final00"))

func _load(i: int) -> void:
	ai = (i + ids.size()) % ids.size()
	player.load_dir(ROOT + ids[ai])
	an = 0
	_play()

func _play() -> void:
	an = (an + player.anim_count()) % player.anim_count()
	player.play(an)
	label.text = "%s  anim %d/%d  (%d steps)   Left/Right asset, Up/Down anim, F flip" % [ids[ai], an, player.anim_count(), player.sk.anims[an].steps.size()]

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match e.keycode:
		KEY_ESCAPE: get_tree().quit()
		KEY_RIGHT: _load(ai + 1)
		KEY_LEFT: _load(ai - 1)
		KEY_DOWN: an += 1; _play()
		KEY_UP: an -= 1; _play()
		KEY_F: player.flip = not player.flip; player._solve()

func _shot(id: String, anim: int, ticks: int) -> void:
	set_process(false)
	player.set_physics_process(false)
	_load(ids.find(id))
	an = anim
	_play()
	for t in ticks:
		player.tick()
	await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png("res://_jnt_shot.png")
	get_tree().quit()
