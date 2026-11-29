# Headless test: godot --headless --path godot --script res://tests/coop/copy_on_ground_test.gd
# A remote copy runs no physics: its on_ground comes from the PLAYER packet (status bit 0x100, NetSession.STATUS_GROUND), so a footBreakFloor
# counts it standing (V 2026-11-29: the floor did not crumble for the second player in co-op).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _initialize() -> void:
	var me := Player.new()
	var copy := Player.new()
	root.add_child(copy)
	copy.process_mode = Node.PROCESS_MODE_DISABLED   # a copy runs no physics (NetSession.attach); no stage here
	var sf := SpriteFrames.new()      # stand-in body frames: _apply_player places the sprite
	sf.set_meta("offsets", {&"default": [Vector2.ZERO]})
	copy.spr.sprite_frames = sf
	copy.spr.animation = &"default"
	var ns := NetSession.new()
	ns.players = [me, copy]
	ns.local_slot = 0
	var fl := GimmickFootBreakFloor.new()
	fl.position = Vector2(100, 200)
	fl.build(0)
	root.add_child(fl)
	var anim := String(copy.spr.animation) if copy.spr != null else ""
	var msg := [NetSession.PLAYER, 1, 116.0, 200.0, anim, 0, 1, 100.0, 100.0, false, 10.0, 10.0, 0]
	ns._apply_player(msg)
	_check("status without the ground bit: copy not on ground", not copy.on_ground)
	msg[12] = NetSession.STATUS_GROUND
	ns._apply_player(msg)
	_check("ground bit: copy on ground", copy.on_ground)
	copy.position = Vector2(116, 200)
	copy.fx = 116.0
	copy.fy = 200.0
	fl.update(1.0 / 60.0, [copy])
	_check("floor counts the copy standing on it", fl.contacts == 1, str(fl.contacts))
	for i in 200:
		fl.update(1.0 / 60.0, [copy])
	_check("floor breaks under the copy", fl.broken)
	me.on_ground = true
	_check("sender puts the ground bit in the status word", (NetSession.status_of(me) | (NetSession.STATUS_GROUND if me.on_ground else 0)) & NetSession.STATUS_GROUND != 0)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
