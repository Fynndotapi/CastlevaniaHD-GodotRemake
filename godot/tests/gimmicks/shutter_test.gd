# Headless test: godot --headless --path godot --script res://tests/gimmicks/shutter_test.gd   (docs/roadmap/M1/59)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	var lever: LeverSwitch = so.nodes_by_index[110]
	var s: GimmickShutter = so.nodes_by_index[111]
	_check("params: type 1 (16 x 112), open 96 px up, 1 s", s.type == 1 and s.tex_h == 112.0 and s.y_closed == 1848.0 and s.y_open == 1752.0 and s.dur == 1.0, "%s %s %s" % [s.type, s.y_open, s.dur])
	_check("starts down: box x 2512..2527, y 1849..1927 solid", s.rect() == Rect2(2512, 1849, 15, 78) and hit.mover_solid(2515, 1900) and not hit.mover_solid(2530, 1900), str(s.rect()))
	s.message(true)   # byte differs from direction 0 -> request
	s.message(false)  # same byte as the direction does nothing (still one request)
	s.step(1.0 / 60.0)
	_check("moving: direction flipped, request consumed", s.dir and s.state == 2 and not s.requested, "state=%d" % s.state)
	for i in 29: s.step(1.0 / 60.0)
	hit.invalidate_movers()
	_check("half way (0.5 s): y 1800", absf(s.y - 1800.0) < 2.0, str(s.y))
	for i in 40: s.step(1.0 / 60.0)
	hit.invalidate_movers()
	_check("open after 1 s: y 1752, doorway 1900 free", s.y == 1752.0 and s.state in [1, 3] and not hit.mover_solid(2515, 1900) and hit.mover_solid(2515, 1800), "y=%.1f st=%d" % [s.y, s.state])
	s.step(1.0 / 60.0)
	s.message(true)
	_check("same byte as direction: no request", not s.requested)
	s.message(false)
	_check("opposite byte: closes again", s.requested)
	for i in 80: s.step(1.0 / 60.0)
	hit.invalidate_movers()
	_check("closed again, solid at 1900", s.y == 1848.0 and not s.dir and hit.mover_solid(2515, 1900), str(s.y))
	# through the switch: throw takes 0.2 s then sends 0x20a(true)
	lever.message()
	for i in 20: await physics_frame
	_check("switch 110 -> 0x20a(1): shutter requests / opens", s.dir or s.requested, "dir=%s" % s.dir)
	for i in 80: await physics_frame
	_check("opened by the switch within ~1.3 s", s.y == 1752.0, str(s.y))
	_check("sprite strip u 16, 16 x 112", s.spr != null and s.spr.region_rect == Rect2(16, 0, 16, 112))
	# ---- end hurt boxes (0x823a5450): top for types 0 / 1, bottom for types 0..2, none for type 3; players only, 10 %, 0.5 s
	_check("type 1: two end boxes, top (x + 4, y - 8) 8 x 8 and bottom (x + 4, y + h - 32)", s.ends.size() == 2 and s.ends[0].box() == Rect2(2516, s.y - 8.0, 8, 8) and s.ends[1].box() == Rect2(2516, s.y + 80.0, 8, 8), str(s.ends[0].box()) + str(s.ends[1].box()))
	_check("hurt power 10 (10 % max HP), flags 0x30081, in the stage bones", s.ends[0].atk == 10.0 and s.ends[0].flags == 0x30081 and so.bones.has(s.ends[0]) and s.ends[0].harmful)
	var pr := Rect2(2516, s.y + 78.0, 6, 8)
	_check("a player rect on the bottom end is hit, then 0.5 s re-hit", s.ends[1].hits_rect(pr) and (func(): s.ends[1].on_player_hit(); return not s.ends[1].hits_rect(pr)).call())
	s.step(0.51)
	_check("re-hit after 0.5 s", s.ends[1].hits_rect(pr))
	var t0 := GimmickShutter.add_to(so, {"x": 100, "y": 200, "params": [0, -50, 0x3f800000, 0]})
	var t2 := GimmickShutter.add_to(so, {"x": 100, "y": 200, "params": [2, -50, 0x3f800000, 0]})
	var t3 := GimmickShutter.add_to(so, {"x": 100, "y": 200, "params": [3, -50, 0x3f800000, 288]})
	_check("type 0: both boxes; type 2: bottom only; type 3: none", t0.ends.size() == 2 and t2.ends.size() == 1 and not t2.ends[0].top and t3.ends.is_empty())
	_check("type 3: height min(288, 192) = 192, no collider, layer 2 BG", t3.tex_h == 192.0 and not t3.active() and t3.z_index == DrawOrder.BG_OBJECT, str(t3.tex_h))
	_check("types 0..2 draw in FRONT, the picture 16 px above the position", s.z_index == DrawOrder.FRONT and s.spr.position == Vector2(0, -16) and t0.spr.region_rect == Rect2(0, 0, 16, 192))
	# ---- SE 0xef at the move start, 0xee at the end
	var s2 := GimmickShutter.add_to(so, {"x": 100, "y": 200, "params": [1, -96, 0x3f800000, 0]})
	SePlayer.played.clear()
	s2.message(true)
	s2.step(1.0 / 60.0)
	_check("SE 0xef when the move starts", SePlayer.played.has(SePlayer.cue(0xef)) and not SePlayer.played.has(SePlayer.cue(0xee)), SePlayer.cue(0xef))
	for i in 70: s2.step(1.0 / 60.0)
	_check("SE 0xee when it ends", SePlayer.played.has(SePlayer.cue(0xee)), SePlayer.cue(0xee))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
