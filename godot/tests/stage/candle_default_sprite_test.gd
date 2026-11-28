# Headless test: godot --headless --path godot --script res://tests/stage/candle_default_sprite_test.gd
# Candles with dest 0xff load the default sprite p_com00 and play its ani_cand (anim 0x22); no placeholder box.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var c := StageObjects.Candle.new()
	c.entry = [0x00, 0xff, 0x22, 0xff, 0x00, 0x01, 0x1e, 0x00]
	root.add_child(c)
	c.build()
	_check("sprite loaded for dest 0xff", c.spr != null)
	_check("plays a034 (ani_cand)", c.spr != null and c.spr.animation == &"a034", str(c.spr.animation if c.spr else ""))
	var r := c.hurt_rect()
	_check("no frame boxes: hurt rect = drawn frame (-9,-12,17,23)", r == Rect2(-9, -12, 17, 23), str(r))
	_check("broken by a hit", c.take_hit(1.0, null) and c.broken)
	quit(1 if fails > 0 else 0)
