# Headless test: godot --headless --path godot --script res://tests/characters/maria_sprite_test.gd
# Maria's OPD frames are canvas-origin (pivot 16, 26): without use_pivot / sprite_origin her sprite hung 48 px below the feet (underground).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var p := Player.new()
	p.def = load("res://characters/maria/maria.tres")
	var hit := StageHit.new()   # an empty stage: only the sprite placement is checked
	hit.w = 20; hit.h = 20
	hit.data.resize(hit.w * hit.h * 2)
	p.hit = hit
	p.set_physics_process(false)
	root.add_child(p)
	await process_frame
	for a in ["a000", "a001", "a002", "a003"]:
		p.spr.animation = a
		p.spr.frame = 0
		p._place_sprite()
		var tex: Texture2D = p.spr.sprite_frames.get_frame_texture(a, 0)
		var bottom: float = p.spr.position.y + p.spr.offset.y + tex.get_size().y
		_check("%s: sprite bottom on the feet line" % a, absf(bottom) <= 0.5, str(bottom))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
