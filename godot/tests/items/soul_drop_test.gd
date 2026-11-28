# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/items/soul_drop_test.gd
# Soul drop (roadmap M1/61): luck in the roll (local player's LCK + Soul Eater Rings), drop kind, the flying drop object
# (0x82239560 / 0x822398d0: fade in, homing, touch, fade out, pick-up after 0.5 s) and the session spawning it on a kill.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

class Body extends Node2D:   # stand-in player: body box 16 x 40 above the feet
	var lck := 5.0
	var lck_bonus := 0.0
	var equip_stat := {}
	var dead := false
	func body_rect() -> Rect2:
		return Rect2(position + Vector2(-8, -40), Vector2(16, 40))

func _init() -> void:
	GameInput.setup()
	# Luck: LCK = base + bonus; roll 9 of word 0x010203 drops at rate 5 only with LCK >= 5
	var b := Body.new()
	b.lck = 3.0; b.lck_bonus = 2.0
	_check("soul LCK = base + bonus", StageSession.soul_lck(b) == 5)
	b.equip_stat = {0x0a: 2}
	_check("Soul Eater Ring count = stat 0x0a", StageSession.soul_rings(b) == 2)
	var rec := {"o24": 0, "o26": 23, "o2c": 5}
	_check("rate 5, LCK 0: no drop", SomaSouls.kill_drop(rec, 0x010203, 0, 0) == 0)
	_check("rate 5, LCK 5: drops", SomaSouls.kill_drop(rec, 0x010203, 5, 0) == 38)
	# Kinds (0x8246ec70): bullet 0, guardian (RB) 1, enchant 2
	var kinds := {}
	for r in SomaSouls.table():
		kinds[SomaSouls.drop_kind(int(r.id))] = true
	_check("Skeleton soul 38 is kind 0 (bullet)", SomaSouls.drop_kind(38) == 0)
	_check("enchant soul 60 is kind 2", SomaSouls.drop_kind(60) == 2)
	_check("all three kinds exist in the soul table", kinds.has(0) and kinds.has(1) and kinds.has(2), str(kinds.keys()))

	# Flight: drop 160 px left of and 40 px above the player
	var world := Node2D.new()
	root.add_child(world)
	var p := Body.new()
	p.position = Vector2(400, 300)
	world.add_child(p)
	var got := []
	var d := SoulDrop.spawn(world, Vector2(240, 260), 38, p, func(sid, who): got.append([sid, who]))
	await physics_frame
	var ticks := 0
	var touch_tick := -1
	var max_alpha := 0.0
	while ticks < 600 and got.is_empty():
		await physics_frame
		ticks += 1
		if is_instance_valid(d) and d.state < 2: max_alpha = maxf(max_alpha, d.alpha)
		if touch_tick < 0 and is_instance_valid(d) and d.state >= 2:
			touch_tick = ticks
	_check("fades in to 192/255 (states 0-1)", absf(max_alpha - 192.0 / 255.0) < 0.01, "%.3f" % max_alpha)
	_check("reaches the player", touch_tick > 0 and touch_tick < 240, "touch at tick %d" % touch_tick)
	_check("pick-up 1.5625 s after the touch", not got.is_empty() and absi((ticks - touch_tick) - 94) <= 2, "%d ticks" % (ticks - touch_tick))
	_check("callback gets the soul and the player", not got.is_empty() and got[0][0] == 38 and got[0][1] == p)
	await physics_frame
	_check("drop removed", not is_instance_valid(d))

	# Session: a kill with a sure drop spawns a SoulDrop (not absorbed at once); the pick-up raises the level
	var s := StageSession.new()
	world.add_child(s)
	s.players = [p]
	s.souls = SomaSouls.new()
	var e := Node2D.new()
	e.position = Vector2(300, 300)
	world.add_child(e)
	var before: int = s.souls.level_of(38)
	s.call("_drop_soul", e, {"o24": 0, "o26": 23, "o2c": 1000})
	await physics_frame
	var drops := world.get_children().filter(func(n): return n is SoulDrop)
	_check("kill spawns a soul drop", drops.size() == 1)
	_check("not absorbed at the kill", s.souls.level_of(38) == before)
	for i in 400: await physics_frame
	_check("absorbed after the flight: level + 1", s.souls.level_of(38) == before + 1, "%d -> %d" % [before, s.souls.level_of(38)])
	p.dead = true
	s.call("_drop_soul", e, {"o24": 0, "o26": 23, "o2c": 1000})
	await physics_frame
	_check("dead local player: no drop", world.get_children().filter(func(n): return n is SoulDrop).is_empty())
	print("DONE fails=", fails)
	quit(1 if fails else 0)
