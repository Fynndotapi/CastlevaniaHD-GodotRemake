# Headless test: godot --headless --path godot --script res://tests/characters/shotel_phase3_test.gd
# WA-AL15c (docs/attacks/art/weapon-art-alucard.md row 15): Shotel phase 3 (tile probe 25 px ahead, 60 s life): alpha 1 - 3.333 t, falls 1000 px/s^2, removed after 0.3 s.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1

func _ready_hit() -> StageHit:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	return h

func _initialize() -> void:
	# a wall tile 40 px ahead: the probe (position + 25 px) reaches it after the shot has flown 15 px
	var h := _ready_hit()
	h.data[(9 * h.w + 8) * 2 + 1] = 3   # tile x 8 = px 128..143, y 160..175
	var s := ShotelArt.new()
	s.setup_art(1, Callable(), Vector2(60.0, 168.0))
	s.terrain = h
	root.add_child(s)
	var t := 0.0
	while s.phase < 3 and t < 1.0:
		s.step(1.0 / 60.0); t += 1.0 / 60.0
	_check("tile probe ahead starts phase 3 in the first half second", s.phase == 3 and t < 0.5)
	var y0 := s.position.y
	for i in 6:
		s.step(1.0 / 60.0)
	_check("phase 3 falls", s.position.y > y0)
	_check("phase 3 alpha fades", s.part.pivot == null or s.part.pivot.modulate.a < 1.0)
	for i in 30:
		s.step(1.0 / 60.0)
	_check("removed after 0.3 s", s.dead)
	# 60 s life in free air (no terrain): phase 3, not a plain removal
	var s2 := ShotelArt.new()
	s2.setup_art(1, Callable(), Vector2(60.0, 168.0))
	root.add_child(s2)
	s2.age = 59.99
	s2.step(0.02)
	_check("60 s life starts phase 3", s2.phase == 3 and not s2.dead)
	for i in 25:
		s2.step(1.0 / 60.0)
	_check("then removed", s2.dead)
	print("shotel_phase3_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
