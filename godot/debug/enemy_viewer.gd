# Enemy/boss browser (godot/assets/enemies, tools/enemies2godot.mjs). Run: godot --path godot res://debug/enemy_viewer.tscn
# Left/Right = previous/next asset, Up/Down = animation, P/O = palette offset +1/-1 (shifts every cell by 16 entries), B = hit boxes, Esc quits.
# Browses enemies, players and fx (godot/assets/{enemies,players,fx/<folder>}, tools/bake_opd_tree.mjs; docs/SPRITE_ASSETS.md); the label shows the group.
# `-- --selftest` loads every asset, plays its first animation for a few frames, prints a summary and exits.
extends Node2D
const GROUPS := ["enemies", "players", "fx/weapon", "fx/skill", "fx/glyph", "fx/common", "fx/surface"]
var assets: Array = []
var ai := 0
var anim_i := 0
var pal := 0
var show_boxes := true
var spr := AnimatedSprite2D.new()
var holder := Node2D.new()
var label := Label.new()
var sf: SpriteFrames
var info := {}
var selftest := "--selftest" in OS.get_cmdline_user_args()

func _ready() -> void:
	for g in GROUPS:
		var p: String = "res://assets/" + g + "/index.json"
		if not FileAccess.file_exists(p):
			continue
		for a in JSON.parse_string(FileAccess.get_file_as_string(p)).assets:
			a["dir"] = "res://assets/%s/%s" % [g, a.get("path", a.id)]
			a["group"] = g
			if not a.has("stats"):
				a["stats"] = null
			if not a.has("kind"):
				a["kind"] = g
			assets.append(a)
	holder.position = Vector2(640, 420)
	holder.scale = Vector2(3, 3)
	add_child(holder)
	spr.centered = false
	holder.add_child(spr)
	spr.frame_changed.connect(_sync)
	label.position = Vector2(16, 12)
	add_child(label)
	if selftest:
		_selftest()
		return
	_load(0)

func _load(i: int) -> void:
	ai = (i + assets.size()) % assets.size()
	info = assets[ai]
	var dir: String = info.dir
	sf = OpdLoader.load_object(dir)
	spr.sprite_frames = sf
	spr.material = OpdLoader.make_material(dir)
	pal = 0
	anim_i = 0
	_play()

func _play() -> void:
	var names := sf.get_animation_names()
	if names.is_empty():
		spr.stop()
		spr.sprite_frames = SpriteFrames.new()
		_update_label("-")
		queue_redraw()
		return
	anim_i = (anim_i + names.size()) % names.size()
	spr.sprite_frames = sf
	sf.set_animation_loop(names[anim_i], true)
	spr.play(names[anim_i])
	_update_label(names[anim_i])
	_sync()

func _set_pal() -> void:
	var m := spr.material as ShaderMaterial
	if m:
		m.set_shader_parameter("palette_offset", pal)

func _update_label(a: String) -> void:
	var st = info.stats
	var s := "%s  (%d/%d, %s/%s)" % [info.id, ai + 1, assets.size(), info.group, info.folder]
	if st:
		s += "\n%s  HP %d" % [st.display_name if st.display_name else st.name, st.hp]
	else:
		s += "\nno EnemyParam row"
	s += "\nanim %s (%d/%d)  frames %d  palette +%d  boxes %s\n[Left/Right] asset [Up/Down] anim [P/O] palette [B] boxes" % [a, anim_i + 1, sf.get_animation_names().size(), info.frames, pal, "on" if show_boxes else "off"]
	label.text = s

func _sync() -> void:
	if spr.sprite_frames == null or not sf.get_meta("offsets").has(spr.animation):
		return
	var o: Vector2 = sf.get_meta("offsets")[spr.animation][spr.frame]
	spr.position = o
	queue_redraw()

func _draw() -> void:   # origin cross + boxes of the current frame
	var c := holder.position
	draw_line(c + Vector2(-10, 0) * 3, c + Vector2(10, 0) * 3, Color(1, 1, 1, 0.3))
	draw_line(c + Vector2(0, -10) * 3, c + Vector2(0, 10) * 3, Color(1, 1, 1, 0.3))
	if not show_boxes or sf == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation(spr.animation):
		return
	for b in HitCheck.frame_boxes(sf, spr.animation, spr.frame):
		draw_rect(Rect2(c + Vector2(b.x, b.y) * 3, Vector2(b.w, b.h) * 3), Color(1, 0.2, 0.2, 0.9), false, 1.0)

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match e.keycode:
		KEY_ESCAPE: get_tree().quit()
		KEY_RIGHT: _load(ai + 1)
		KEY_LEFT: _load(ai - 1)
		KEY_DOWN: anim_i += 1; _play(); _set_pal()
		KEY_UP: anim_i -= 1; _play(); _set_pal()
		KEY_P: pal += 1; _set_pal(); _update_label(spr.animation)
		KEY_O: pal -= 1; _set_pal(); _update_label(spr.animation)
		KEY_B: show_boxes = not show_boxes; queue_redraw(); _update_label(spr.animation)

func _selftest() -> void:
	var bad := 0
	var total_anims := 0
	for i in assets.size():
		_load(i)
		await get_tree().process_frame
		var n := sf.get_animation_names().size()
		total_anims += n
		if spr.material == null or (n > 0 and spr.sprite_frames == null):
			bad += 1
			print("FAIL ", info.id)
	print("enemy_viewer selftest: %d assets, %d anims, %d failures" % [assets.size(), total_anims, bad])
	_load(maxi(0, assets.find_custom(func(a): return a.id == "imp")))
	_set_pal()
	pal = 1
	_set_pal()
	await get_tree().create_timer(0.3).timeout
	if DisplayServer.get_name() != "headless":   # no framebuffer headless
		get_viewport().get_texture().get_image().save_png("res://_selftest_enemy.png")
	get_tree().quit(1 if bad else 0)
