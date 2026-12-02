# Headless test: godot --headless --path godot --script res://tests/coop/copy_look_test.gd
# M5/34 player copy audit, two consoles on 00_00 (lobby -> StageLoader, real_stage_online_test pattern): what the client's own player shows must show on
# the host's copy (Player.visual_state()). Covers the PLAYER status / motion / look fields added 2026-11-30: body modulate, rotation, draw offset, hidden
# body, Cape fade, colour row, ailment bits + status look, low posture, exe state / walk dir (diffusionFloor, PushBox), down + the copy's grave, skeleton,
# and the Water of Life use (WATER message: the target's own console revives it).
extends SceneTree
var th := TestHarness.new(self)
var port := 25110

func _same(own: Player, copy: Player, keys: Array) -> Dictionary:
	var a := own.visual_state()
	var b := copy.visual_state()
	var out := {}
	for k in keys:
		if a[k] != b[k]:
			out[k] = [a[k], b[k]]
	return out

func _init() -> void:
	await th.setup()
	var t := [th.net_node("H"), th.net_node("C")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 2, "hard": false, "chapter": 1}, port)
	t[1].char_id = 2
	t[1].join_lobby("127.0.0.1", port)
	await th.wait_until(func(): return t[0].roster.size() == 2 and t[1].in_team)
	t[0].finalize()
	await th.wait_until(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await th.wait_until(func(): return t[0].all_ready())
	t[0].try_start()
	await th.wait_until(func(): return t.all(func(x): return x.started))
	var ld := []
	for n in t:
		var specs := []
		for r in n.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": 3})
		seed(n.start_seed)
		var l := StageLoader.new()
		l.build(n.get_parent(), "00_00", specs, n.local_slot)
		for i in l.players.size():
			l.players[i].set_variant(3)
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	var own: Player = ld[1].players[1]     # the client's player
	var copy: Player = ld[0].players[1]    # its copy on the host
	for k in 30:
		await physics_frame
	var base := ["anim", "frame", "facing", "visible", "modulate", "rotation", "draw_offset", "palette", "invis", "skeleton", "dead", "down", "low", "ailments", "exe_state", "walk_dir", "pos"]
	th.check("idle: copy matches the owner", _same(own, copy, base).is_empty(), str(_same(own, copy, base)))
	# A: body look and motion fields, the owner frozen (its physics would recompute them)
	own.set_physics_process(false)
	own.spr.modulate = Color(1, 0.5, 0.5, 0.6)
	own.spr.rotation = 0.5
	own.draw_offset = Vector2(0, -12)
	own.body_hidden = true
	own.exe_state = 0xa
	own.exe_prev_state = 3
	own.walk_dir = -1
	own.crouching = true
	own.ailments.has[PlayerAilments.POISON] = true
	own.equip_stat = {}
	await th.wait_until(func(): return _same(own, copy, base).is_empty(), 60)
	th.check("look + motion: modulate, rotation, draw offset, hidden body, exe state, walk dir, low posture, poison", _same(own, copy, base).is_empty(), str(_same(own, copy, base)))
	th.check("copy's body rect is the low one", copy.body_rect() == own.body_rect(), "%s vs %s" % [copy.body_rect(), own.body_rect()])
	await th.wait_until(func(): return copy.get_children().any(func(c): return c is PlayerStatusLook), 60)
	th.check("poison: the copy draws the status look", copy.get_children().any(func(c): return c is PlayerStatusLook))
	own.body_hidden = false
	own.spr.modulate = Color.WHITE
	own.spr.rotation = 0.0
	own.draw_offset = Vector2.ZERO
	own.crouching = false
	own.ailments.has[PlayerAilments.POISON] = false
	own.equip_stat = {0x23: 1}   # Cape of Invisibility worn
	own.invis_fade = 0.6
	own._look._invis_look()
	await th.wait_until(func(): return _same(own, copy, base).is_empty(), 60)
	th.check("cape fade on the copy", _same(own, copy, base).is_empty() and copy._invis_mat != null, str(_same(own, copy, base)))
	th.check("cape bit: copy's equip_stat 0x23", int(copy.equip_stat.get(0x23, 0)) > 0)
	own.equip_stat = {}
	own.invis_fade = 0.0
	own._look._invis_look()
	own._colour_shown = false
	own._apply_colour()
	await th.wait_until(func(): return _same(own, copy, base).is_empty(), 60)
	th.check("colour row off (anim without colour) on the copy", _same(own, copy, base).is_empty() and copy._invis_mat == null, str(_same(own, copy, base)))
	own._colour_shown = true
	own._apply_colour()
	# B: death -> grave on both consoles -> skeleton on both -> Water of Life from the host's player revives it on its own console
	own.set_physics_process(true)
	var hp0 := own.max_hp
	own.hp = 0.0
	own.die(0)
	th.check("down reaches the copy", await th.wait_for(func(): return copy.down, 180))
	th.check("grave on the owner's console", await th.wait_for(func(): return ld[1].session.coop_death.graves.size() == 1, 60))
	th.check("grave on the other console too", await th.wait_for(func(): return ld[0].session.coop_death.graves.size() == 1, 60))
	var g0: Grave = ld[0].session.coop_death.graves[0].grave if ld[0].session.coop_death.graves.size() > 0 else null
	var g1: Grave = ld[1].session.coop_death.graves[0].grave if ld[1].session.coop_death.graves.size() > 0 else null
	await th.wait_until(func(): return g0 != null and g1 != null and g0.respawn_point().distance_to(g1.respawn_point()) < 1.0, 60)   # the active part may still be falling on one console
	th.check("same grave place", g0 != null and g1 != null and g0.respawn_point().distance_to(g1.respawn_point()) < 1.0, "%s vs %s" % [g0.respawn_point() if g0 else null, g1.respawn_point() if g1 else null])
	th.check("skeleton on both consoles", await th.wait_for(func(): return SkeletonForm.is_skeleton(own) and SkeletonForm.is_skeleton(copy), 240))
	for k in 20:
		await physics_frame
	th.check("skeleton: no second grave on either console", ld[0].session.coop_death.graves.size() == 1 and ld[1].session.coop_death.graves.size() == 1)
	var hp_ := ld[0].players[0] as Player
	hp_.set_meta("water_of_life", true)
	hp_.set_physics_process(false)
	hp_.position = copy.position + Vector2(10, 0)
	hp_.fx = hp_.position.x
	hp_.fy = hp_.position.y
	await th.wait_until(func(): return ld[0].session.coop_death.water_target(0) == 1, 60)
	th.check("host's player sees the skeleton copy in range", ld[0].session.coop_death.water_target(0) == 1)
	ld[0].session.coop_death.use_water(0, 1)
	th.check("the target's own console revives it", await th.wait_for(func(): return not SkeletonForm.is_skeleton(own), 120))
	th.check("revived: full max HP back", own.hp == own.max_hp and own.max_hp == hp0, "%s / %s" % [own.hp, own.max_hp])
	th.check("the copy follows the revive", await th.wait_for(func(): return not SkeletonForm.is_skeleton(copy), 120))
	th.check("the user's flag reaches the other console cleared", await th.wait_for(func(): return not SkeletonForm.holds_water(ld[1].players[0]), 120))
	for n in t:
		n.shutdown()
	th.finish()
