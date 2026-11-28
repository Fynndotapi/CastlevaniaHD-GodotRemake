# Headless test: godot --headless --path godot --script res://tests/coop/water_hud_flag_test.gd   (roadmap M5/10)
# Water of Life held flag: status word bit 2 in the PLAYER stream, the copy follows it unless it is a skeleton, HUD icon texture (item 0x927) exists.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _initialize() -> void:
	var p := Player.new()
	root.add_child(p)
	_check("no flag: status 0", NetSession.status_of(p) == 0)
	p.set_meta("water_of_life", true)
	_check("flag: status bit 2 (4)", NetSession.status_of(p) == 4)
	var sk := Player.new()
	root.add_child(sk)
	SkeletonForm.become(sk)
	_check("skeleton never holds: status 0", NetSession.status_of(sk) == 0)
	var tex := Pickup.icon_texture(0x927)
	_check("HUD icon of item 0x927 is available (16x16 sheet tile)", tex != null and tex.get_size() == Vector2(16, 16), str(tex))
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
