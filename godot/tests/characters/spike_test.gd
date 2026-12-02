# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/spike_test.gd
# Spike tiles (player check 0x8244bb88): collision type 0x04 (bit 4, no bit 8, no slope, sub-type 0/1) hurts 10 % of max HP
# (power 10, percent flag 0x10000) and plays SE_HIT_SPIKE (0x33); other tile types do not hurt (V 2026-10-24: wall spikes hurt).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	_check("type 0x04 is a spike, 0x14 too (sub-type 1)", PlayerDamage.is_spike(0x04) and PlayerDamage.is_spike(0x14))
	_check("not spikes: 0x00, 0x03, 0x25 (sub-type 2 one-way), 0x35, 0x44 (slope), 0x0c (bit 8)", not PlayerDamage.is_spike(0) and not PlayerDamage.is_spike(3) and not PlayerDamage.is_spike(0x25) and not PlayerDamage.is_spike(0x35) and not PlayerDamage.is_spike(0x44) and not PlayerDamage.is_spike(0x0c))
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((320 >> 4) * h.w + tx) * 2 + 1] = 3            # floor at y 320
	for ty in range(256 >> 4, 320 >> 4):
		h.data[(ty * h.w + (416 >> 4)) * 2 + 1] = 4            # a spike strip at x 416..431 (non-solid)
	var so := StageObjects.new()
	so.hit = h
	root.add_child(so)
	var p := Player.new()
	p.hit = h
	p.fx = 300.0; p.fy = 320.0; p.position = Vector2(300, 320); p.on_ground = true
	p.use_script = true
	root.add_child(p)
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, so)
	p.damage = pd
	for i in 10: await physics_frame
	_check("away from the spikes: no damage", p.hp == p.max_hp, str(p.hp))
	p.script_in = Vector3(1, 0, 0)   # walk right into the strip
	var hit_at := -1
	var knocked := false
	for i in 240:
		await physics_frame
		if p.hp < p.max_hp and hit_at < 0:
			hit_at = i
		if hit_at >= 0 and i == hit_at + 2:
			knocked = p.knock and not p.on_ground
	p.script_in = Vector3.ZERO
	_check("walking into the strip hurts", hit_at >= 0, str(hit_at))
	_check("first hit = 10 % of max HP", p.hp <= p.max_hp * 0.9 + 0.01, "%.0f / %.0f" % [p.hp, p.max_hp])
	_check("SE_HIT_SPIKE played", SePlayer.played.has("SE_HIT_SPIKE"), str(SePlayer.played.slice(-4)))
	# Sub-type 0 flags 0x830007 carry 0x20000 without bit 31 = strong (resolver 0x8244c6f8, re-read 2026-12-02): a grounded hit knocks back
	# (hit type 5/6, state 0x1c hop), as in the RPCS3 footage of the Discord report 2026-12-01.
	_check("grounded sub-type 0 hit = strong 5/6 (knockback)", pd.hit_type == 5 or pd.hit_type == 6, str(pd.hit_type))
	_check("knockback hop started (state 0x1c, airborne 2 frames after the hit)", knocked)
	_check("resolver: flags 0x830007 on the ground = 5/6", pd.resolve_hit_type(p.position.x + 50.0 * p.facing, false, false, 0x830007) == 5)
	_check("resolver: flags 0x10007 (sub-type 1) on the ground = 1/2", pd.resolve_hit_type(p.position.x + 50.0 * p.facing, false, false, 0x10007) == 1)
	_check("resolver: rotate needle 0x30081 on the ground = 5/6", pd.resolve_hit_type(p.position.x - 50.0 * p.facing, false, false, 0x30081) == 6)
	_check("resolver: 0x20000 with bit 31 (player-side) is not strong", pd.resolve_hit_type(p.position.x + 50.0 * p.facing, false, false, 0x80020001) == 1)
	p.equip_stat[0x13] = 10
	_check("resolver: Hercules Ring clears the flag strong", pd.resolve_hit_type(p.position.x + 50.0 * p.facing, false, false, 0x830007) == 1)
	p.equip_stat.erase(0x13)
	for i in 120: await physics_frame   # land, leave the hurt state and the 1.0 s gate
	# Stunlock check on a sub-type 1 strip (0x14: flags 0x10007, normal flinch, no SE)
	for ty in range(256 >> 4, 320 >> 4):
		h.data[(ty * h.w + (416 >> 4)) * 2 + 1] = 0x14
	# Stunlock regression (2026-10-25): standing in a sub-type 1 strip, hits come 1.2 s apart (0.2 s flinch + 1.0 s rumble-entry gate 0x8224aea0)
	# and Soma is not in the hurt state for ~1 s between them.
	p.fx = 424.0; p.position.x = 424.0; p.vel = Vector2.ZERO; p.max_hp = 100000.0; p.hp = 100000.0
	var hits := []
	var free_frames := 0
	var t0 := [0.0]
	pd.hurt.connect(func(_d): hits.append(t0[0]))
	for i in 600:
		await physics_frame
		t0[0] += 1.0 / Engine.physics_ticks_per_second
		if p.hurt_t <= 0.0 and not p.knock and not hits.is_empty():
			free_frames += 1
	_check("standing in the strip for 10 s: 8 hits (not a stunlock every 0.2 s)", hits.size() >= 7 and hits.size() <= 9, str(hits.size()))
	_check("gap between hits is about 1.2 s", hits.size() >= 2 and absf((hits[1] - hits[0]) - 1.2) < 0.1, str(hits))
	_check("input possible between hits (free for ~80 % of the time)", free_frames > 400, str(free_frames))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
