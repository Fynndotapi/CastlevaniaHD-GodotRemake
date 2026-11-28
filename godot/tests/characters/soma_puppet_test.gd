# Headless test: godot --headless --path godot --script res://tests/characters/soma_puppet_test.gd   (docs/attacks/soul/puppet-master.md PM-1..5)
# The Puppet Master soul: spawn / launch, flight, landing -> owner swap over 0.5 s, no room -> vanish, no answer in 0.25 s -> vanish, buried -> removed.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

class StubSkill extends CharacterSkill:
	var is_busy := false
	var is_rooted := false
	func busy() -> bool:
		return is_busy
	func rooted() -> bool:
		return is_rooted

func _flat() -> StageHit:
	var h := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for ty in range(8, 23):
		for tx in range(10, 50):
			h.set_grid_type(tx, ty, 0)
	for tx in range(10, 50):
		h.set_grid_type(tx, 21, 1)   # floor row: top at y = 336
	return h

func _mk(h: StageHit, owner_at: Vector2) -> Array:
	var p := Player.new()
	root.add_child(p)
	p.set_physics_process(false)
	p.position = owner_at
	var pu := SomaSoulPuppet.new()
	pu.stage_hit = h
	pu.owner_player = p
	pu.setup_soul(1, 1, 0.0)
	root.add_child(pu)
	pu.place(owner_at + Vector2(0, -20))
	return [p, pu]

func _run(pu: SomaSoulPuppet, p: Player, secs: float, until_state := -1) -> void:
	var n := int(secs * 60.0)
	for i in n:
		if p != null and p.skill != null:
			p.skill.update(1.0 / 60.0)
		if is_instance_valid(pu) and not pu.dead:
			pu._physics_process(1.0 / 60.0)
		if until_state >= 0 and is_instance_valid(pu) and pu.state == until_state:
			return

func _init() -> void:
	GameInput.setup()
	var h := _flat()
	# spawn point and launch velocity (PM-1)
	var a := _mk(h, Vector2(200, 336))
	var p: Player = a[0]
	var pu: SomaSoulPuppet = a[1]
	_check("spawn = cast point + (10, -8)", pu.position == Vector2(210, 308), str(pu.position))
	_check("launch (100, -100)", pu.vel == Vector2(100, -100))
	var left := _mk(h, Vector2(300, 336))
	left[1].setup_soul(1, -1, 0.0)
	left[1].place(Vector2(300, 316))
	_check("facing left mirrors", left[1].vel.x == -100.0 and left[1].position.x == 290.0)
	left[1].remove()
	# flight to the floor, landing -> the owner answers (PM-2, PM-3)
	_run(pu, p, 3.0, 3)
	_check("lands and asks the owner: swap state", pu.state == 3, str(pu.state))
	_check("the owner is locked (skill set)", p.skill != null)
	var land := pu.position
	var old_owner := p.position
	_check("puppet lands on the floor top", absf(land.y - 336.0) < 17.0, str(land))
	_run(pu, p, 0.45)
	_check("not swapped before 0.5 s", p.position == old_owner and pu.state == 3)
	_run(pu, p, 0.1)
	_check("SO-P5-11 owner placed at the puppet x, y + 1 after 0.5 s", p.position == land + Vector2(0, 1), "%s %s" % [p.position, land])
	_check("puppet moved to the owner's old point and falls (state 4)", pu.state == 4 or pu.position.distance_to(old_owner) < 40.0, str(pu.state))
	_check("the skill is released", p.skill == null)
	_run(pu, p, 2.0)   # PM-4: falls, vanishes on landing (anim then removed)
	_check("puppet is gone after its vanish", pu.dead or not is_instance_valid(pu))
	# no room (a ceiling 32 px above the landing spot) -> vanish without a swap
	var h2 := _flat()
	for tx in range(15, 18):
		h2.set_grid_type(tx, 18, 3)
	var b := _mk(h2, Vector2(200, 336))
	_run(b[1], b[0], 3.0, 5)
	_check("no room: vanish (5), no swap", b[1].state == 5 and b[0].skill == null, str(b[1].state))
	# no answer within 0.25 s -> vanish
	var c := _mk(h, Vector2(200, 336))
	c[0].dead = true
	_run(c[1], c[0], 3.0, 2)
	_check("owner cannot act: waits (2)", c[1].state == 2)
	_run(c[1], c[0], 0.3)
	_check("no answer within 0.25 s: vanish", c[1].state in [5, 6, 7] or c[1].dead)
	# SO-P7-9: the can-act gate
	var gh := _mk(h, Vector2(200, 336))
	_check("P7-9 a plain owner (a swing or cast is no skill) can act", gh[1]._owner_can_act(gh[0]))
	var stub := StubSkill.new()
	gh[0].add_child(stub)
	gh[0].skill = stub
	_check("P7-9 a skill that is not busy does not block", gh[1]._owner_can_act(gh[0]))
	stub.is_busy = true
	_check("P7-9 a weapon art / swap running (skill busy): refused", not gh[1]._owner_can_act(gh[0]))
	stub.is_busy = false
	stub.is_rooted = true
	_check("P7-9 an RB hold (skill rooted): refused", not gh[1]._owner_can_act(gh[0]))
	gh[0].skill = null
	gh[0].body_hidden = true
	_check("P7-9 body hidden by an art: refused", not gh[1]._owner_can_act(gh[0]))
	gh[0].body_hidden = false
	gh[0].draw_offset = Vector2(0, -8)
	_check("P7-9 art draw offset: refused", not gh[1]._owner_can_act(gh[0]))
	gh[0].draw_offset = Vector2.ZERO
	gh[0].possessed_by = Node.new()
	_check("P7-9 possessed: refused", not gh[1]._owner_can_act(gh[0]))
	gh[0].possessed_by.free()
	gh[0].possessed_by = null
	gh[0].held_by = Node.new()
	_check("P7-9 held / charmed: refused", not gh[1]._owner_can_act(gh[0]))
	gh[0].held_by.free()
	gh[0].held_by = null
	_check("P7-9 and answers again once free", gh[1]._owner_can_act(gh[0]))
	# buried -> removed (state 7)
	var h3 := _flat()
	for tx in range(10, 50):
		h3.set_grid_type(tx, 18, 3)
	var d := _mk(h3, Vector2(200, 336))
	d[1].position = Vector2(200, 18 * 16 + 8)
	_run(d[1], d[0], 0.2)
	_check("spawned inside a wall: removed", d[1].dead or not is_instance_valid(d[1]))
	# SO-P5-8: air probes of the contact test
	var hw := _flat()
	for ty in range(8, 21):
		hw.set_grid_type(30, ty, 3)   # wall column x 480..495
	var w := _mk(hw, Vector2(200, 336))
	w[1].position = Vector2(480 + 6 - 8, 300)   # right probe x + 8 is 6 px inside the wall
	w[1].vel = Vector2(100, 0)
	w[1].state = 1
	var rc: int = w[1]._contact()
	_check("SO-P5-8 right wall: pushed out (x + 8 <= 479), vx = -0.7 v", rc == 0 and w[1].position.x + 8.0 <= 479.5 and absf(w[1].vel.x + 70.0) < 0.01, "%d %s %s" % [rc, w[1].position, w[1].vel])
	var wl := _mk(hw, Vector2(200, 336))
	wl[1].position = Vector2(496 + 8 - 6, 300)
	wl[1].vel = Vector2(-100, 0)
	rc = wl[1]._contact()
	_check("SO-P5-8 left wall: pushed out, vx = +0.7 |v|", rc == 0 and wl[1].position.x - 8.0 >= 495.5 and absf(wl[1].vel.x - 70.0) < 0.01, "%d %s %s" % [rc, wl[1].position, wl[1].vel])
	var hc := _flat()
	for tx in range(10, 50):
		hc.set_grid_type(tx, 12, 3)   # ceiling row y 192..207
	var cl := _mk(hc, Vector2(200, 336))
	cl[1].position = Vector2(300, 208 + 32 - 3)   # y - 32 is 3 px inside the ceiling cell
	cl[1].vel = Vector2(40, -100)
	rc = cl[1]._contact()
	_check("SO-P5-8 ceiling while rising: pushed down, vy = 0.8 |vy|, vx * 0.7", rc == 0 and absf(cl[1].vel.y - 80.0) < 0.01 and absf(cl[1].vel.x - 28.0) < 0.01, "%d %s" % [rc, cl[1].vel])
	var hb := _flat()
	for tx in range(10, 50):
		hb.set_grid_type(tx, 19, 3)
		hb.set_grid_type(tx, 18, 3)
		hb.set_grid_type(tx, 17, 3)   # ceiling 48 px thick: probe at y - 32 is deeper than 32 px
	var bu := _mk(hb, Vector2(200, 336))
	bu[1].position = Vector2(300, 17 * 16 + 32 + 4)
	bu[1].vel = Vector2(0, -100)
	_check("SO-P5-8 probe deep inside a ceiling: removed (2)", bu[1]._contact() == 2)
	var hd := _flat()
	for ty in range(8, 21):
		for tx in range(30, 34):
			hd.set_grid_type(tx, ty, 3)   # a wall 64 px thick
	var dd := _mk(hd, Vector2(200, 336))
	dd[1].position = Vector2(480 - 8 + 40, 300)   # right probe 40 px inside
	dd[1].vel = Vector2(100, 0)
	_check("SO-P5-8 40 px inside a wall: removed (2)", dd[1]._contact() == 2)
	# rule 9: no attack box, no HP
	var e := _mk(h, Vector2(200, 336))
	_check("rule 9: no hit rects (ATK 0), not breakable", e[1].hit_rects().is_empty() and not e[1].has_method("take_player_hit"))
	print("soma_puppet_test: ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails else 0)
