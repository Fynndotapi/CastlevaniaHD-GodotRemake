# Headless test: godot --headless --path godot --script res://tests/gimmicks/chest_prompt_owner_test.gd
# treasureBox.md "Chest choice" (fix 12): a player has one prompt slot; the chest that created the prompt keeps it while the player reaches its area.
# Fix 13 (appear-burst objects): p_com00 anim 0x1f / 0x1b / 0x23 / 0x24, palette 6, 64 px/s at 60..120 deg, scale 1.5..2 + 0.5 over 0.5 s with a fade, layer 5.
extends SceneTree
var th := TestHarness.new(self)


func _init() -> void:
	GameInput.setup()
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar gold := 0\nvar mp := 0.0\nvar max_mp := 100.0\nvar mp_recovery := 0.0\nvar inventory := []\n"
	s.reload()
	var p: Node2D = s.new()
	root.add_child(p)
	var so := StageObjects.new()
	so.data = StageObjects.load_data("00_00")
	so.players = [p]
	root.add_child(so)
	var cs: Array = []
	for o in so.data.get("objects", []):
		if o.name == "treasureBox" and int(o.mode) == 0:
			cs.append(GimmickChest.add_to(so, o))
			if cs.size() == 2:
				break
	await physics_frame
	var a: GimmickChest = cs[0]
	var b: GimmickChest = cs[1]
	# put both chests side by side so one player overlaps both open areas (x +-26): b is 20 px right of a, same floor
	b.position = a.position + Vector2(20, 0)
	p.position = a.position + Vector2(8, 0)    # inside both areas
	await physics_frame
	var t := GimmickChest.press_target(self)
	th.check("first chest in object order takes the prompt", t.size() == 2 and t[0] == a, str(t))
	p.position = a.position + Vector2(18, 0)
	await physics_frame
	t = GimmickChest.press_target(self)
	th.check("still a's prompt although b is now closer (the creator keeps it)", t.size() == 2 and t[0] == a)
	p.position = a.position + Vector2(40, 0)   # left a's area (x + 26), still in b's
	await physics_frame
	t = GimmickChest.press_target(self)
	th.check("after the player left a's area b takes over", t.size() == 2 and t[0] == b)
	p.position = a.position + Vector2(22, 0)   # inside both again: b holds it now
	await physics_frame
	t = GimmickChest.press_target(self)
	th.check("b keeps it while both overlap (no flip-flop)", t.size() == 2 and t[0] == b)
	# fix 15: one prompt slot per player shared by every prompt kind (lever 0 .. chest 4): a different kind does not replace the shown prompt, a lapsed one does
	var lever := Node2D.new()
	root.add_child(lever)
	ActionPrompt.release_all(b)
	th.check("a lever (kind 0) takes the empty slot", ActionPrompt.claim(p, ActionPrompt.KIND_LEVER, lever))
	await physics_frame
	t = GimmickChest.press_target(self)
	th.check("fix 15: the player inside a lever box and a chest area keeps the lever prompt", t.is_empty(), str(t))
	th.check("the lever refreshes its own prompt", ActionPrompt.claim(p, ActionPrompt.KIND_LEVER, lever))
	for i in 3:   # nobody refreshes it: lapsed on the first update without a refresh
		await physics_frame
	t = GimmickChest.press_target(self)
	th.check("lapsed lever prompt: the chest prompt appears", t.size() == 2 and t[0] == b, str(t))
	th.check("a chest prompt (kind 4) blocks the lever", not ActionPrompt.claim(p, ActionPrompt.KIND_LEVER, lever))
	ActionPrompt.release_all(b)
	th.check("released: the slot is free again", ActionPrompt.claim(p, ActionPrompt.KIND_LEVER, lever))
	ActionPrompt.release_all(lever)
	# fix 13: burst objects
	var host := a.get_parent()
	var before := host.get_child_count()
	var anims := {}
	var ok := true
	for i in 80:
		a._burst_spark(Vector2(100, 100))
	for c in host.get_children():
		if c is FxSprite and c.life == 0.5:
			anims[c.animation] = true
			var v: Vector2 = c.vel
			var ang := rad_to_deg(atan2(-v.y, v.x))
			ok = ok and absf(v.length() - 64.0) < 0.01 and ang >= 59.99 and ang <= 120.01 and c.scale.x >= 1.5 and c.scale.x <= 2.0 and absf(c.grow - 1.0) < 1e-6 and c.fade_out and c.z_index == DrawOrder.FRONT
	th.check("burst objects: 64 px/s at 60..120 deg, scale 1.5..2, +0.5 / 0.5 s, fade, layer 5", ok and host.get_child_count() >= before + 80)
	th.check("burst anims only 0x1f / 0x1b / 0x23 / 0x24, all four seen", anims.keys().all(func(k): return k in ["a031", "a027", "a035", "a036"]) and anims.size() == 4, str(anims.keys()))
	th.finish()
