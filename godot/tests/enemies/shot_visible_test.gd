# Headless: every enemy shot class has something visible when spawned (non-blank sprite texture or a _draw override).
# godot --headless --path godot --script res://tests/enemies/shot_visible_test.gd
extends SceneTree
var fails := 0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _nonblank(t: Texture2D) -> bool:
	if t == null: return false
	var img := t.get_image()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0: return true
	return false

func _visible(n: Node) -> bool:
	for c in n.get_children():
		if c is Sprite2D and _nonblank(c.texture): return true
		if c is AnimatedSprite2D and c.sprite_frames and _nonblank(c.sprite_frames.get_frame_texture(c.animation, 0)): return true
	return n.has_method("_draw")

func _init() -> void:
	await process_frame
	var axe := EnemyAxe.new(); axe.launch(1, 0); root.add_child(axe)
	await process_frame
	_check("axe", _visible(axe))
	var arrow := EnemyArrow.new(); arrow.facing = -1; root.add_child(arrow)
	_check("arrow", _visible(arrow))
	var bone := EnemyBone.new(); root.add_child(bone)
	_check("bone", _visible(bone))
	var ms := EnemyMermanShot.new(); root.add_child(ms)
	_check("merman shot", _visible(ms))
	var sp := EnemySpray.SprayParticle.new(); root.add_child(sp)
	_check("spray particle", _visible(sp))
	var dir := "res://assets/enemies/honeb"
	var f := EnemyFireball.new(); root.add_child(f)
	f.setup(dir, OpdLoader.load_object(dir), OpdLoader.make_material(dir))
	_check("fireball", _visible(f))
	await process_frame
	print("DONE fails=", fails)
	print("ALL PASS" if fails == 0 else "FAILS")
	quit()
