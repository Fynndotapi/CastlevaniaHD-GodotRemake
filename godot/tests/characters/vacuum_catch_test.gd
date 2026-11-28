# Headless test: godot --headless --path godot --script res://tests/characters/vacuum_catch_test.gd
# Persephone's vacuum, player side (docs/enemies/pros.md "Suction"; host 0x8244b018 -> hit type 0xd -> DLL state 0x1d, Enter 0x831c85b0, Update 0x831c8680):
# only female DLLs (vt+0x248 = 1) on the ground, not untouchable, empty re-hit list, room to stand; caught = anim 0xfd, no motion, voice vt+0x478 once;
# released one update after the last catch; another hit takes over. Prints PASS/FAIL per check.
extends SceneTree
const FLOOR := 480
var fails := 0

func _make(path: String) -> Player:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	var p := Player.new()
	p.def = load(path)
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	var d := PlayerDamage.new()
	d.player = p
	p.damage = d
	# not in the tree (no stage): take_hit / invincible / the re-hit list only
	return p

func _suck_frames(p: Player, n: int, input := Vector3.ZERO) -> void:
	for i in n:
		SuctionPoints.add(false, p.target_point())
		p.script_in = input
		await physics_frame

func _init() -> void:
	SePlayer.enabled = false
	var p := _make("res://characters/charlotte/charlotte.tres")
	for i in 20: await physics_frame
	# --- catch
	SePlayer.played.clear()
	await _suck_frames(p, 2)
	_check("Charlotte caught (state 0x1d)", 1.0 if p.vacuum else 0.0, 1.0, 0)
	_check("anim 0xfd -> OPD 41 tyaku", 1.0 if p.spr.animation == "a%03d" % 41 else 0.0, 1.0, 0)
	_check("voice vt+0x478 = 0x48 VX_CHA_ETC3", 1.0 if "VX_CHA_ETC3" in SePlayer.played else 0.0, 1.0, 0)
	var x0 := p.position.x
	SePlayer.played.clear()
	await _suck_frames(p, 30, Vector3(1, 0, 0))
	_check("held still with walk input", p.position.x, x0, 0.0)
	_check("voice not repeated while held", 1.0 if not "VX_CHA_ETC3" in SePlayer.played else 0.0, 1.0, 0)
	_check("velocity 0", p.vel.length(), 0.0, 0.0)
	# --- release: the update clears the last 0xd, the next one returns to idle
	p.script_in = Vector3.ZERO
	await physics_frame
	_check("still caught one update after the last catch", 1.0 if p.vacuum else 0.0, 1.0, 0)
	await physics_frame
	await physics_frame
	_check("released after that", 1.0 if not p.vacuum else 0.0, 1.0, 0)
	# --- gates
	p.damage.rehit_list["x"] = 0.5
	await _suck_frames(p, 3)
	_check("running re-hit entry blocks the catch (0x82451df8)", 1.0 if not p.vacuum else 0.0, 1.0, 0)
	p.damage.rehit_list.clear()
	for i in 3: await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame
	p.script_in = Vector3.ZERO
	for i in 3: await physics_frame
	await _suck_frames(p, 3)
	_check("airborne: not caught (motion mode must be 0 / 1)", 1.0 if not p.vacuum or p.on_ground else 0.0, 1.0, 0)
	var f := 0
	while not p.on_ground and f < 200:
		await physics_frame; f += 1
	for i in 10: await physics_frame
	# --- a hit while caught takes over (hurt dispatch 0x831caa40)
	await _suck_frames(p, 3)
	_check("caught again on the ground", 1.0 if p.vacuum else 0.0, 1.0, 0)
	p.damage.take_hit(5.0, p.position.x + 20.0)
	SuctionPoints.add(false, p.target_point())
	await physics_frame
	_check("hit while caught -> hurt state, vacuum off", 1.0 if not p.vacuum and p.hurt_t > 0.0 else 0.0, 1.0, 0)
	p.damage.free()
	p.queue_free()
	await physics_frame
	# --- other characters
	for e in [["res://characters/soma/soma.tres", false, ""], ["res://characters/maria/maria.tres", true, "VX_MAR_ETC1"],
			["res://characters/yoko/yoko.tres", true, "VX_YOK_ETC5"], ["res://characters/shanoa/shanoa.tres", true, ""]]:
		SuctionPoints.clear()
		var q := _make(e[0])
		for i in 20: await physics_frame
		SePlayer.played.clear()
		await _suck_frames(q, 2)
		var name := String(q.def.key)
		_check("%s caught = %s (vt+0x248)" % [name, e[1]], 1.0 if q.vacuum == e[1] else 0.0, 1.0, 0)
		if e[1]:
			var v := ""
			for c in SePlayer.played:
				if String(c).begins_with("VX_"):
					v = c
			_check("%s vacuum voice '%s'" % [name, e[2]], 1.0 if v == e[2] else 0.0, 1.0, 0)
			_check("%s anim 0xfd" % name, 1.0 if q.spr.animation == "a%03d" % q.def.opd_of(0xfd) else 0.0, 1.0, 0)
		q.damage.free()
		q.queue_free()
		await physics_frame
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit(1 if fails else 0)

func _check(label: String, got: float, want: float, tol: float) -> void:
	var ok := absf(got - want) <= tol
	if not ok:
		fails += 1
	print("%s %s: got %s want %s" % ["PASS" if ok else "FAIL", label, got, want])
