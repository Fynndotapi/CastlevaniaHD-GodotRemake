# Headless test: godot --headless --path godot --script res://tests/combat/hit_type_test.gd
# Hit type resolution (COMBAT.md "Hit type resolution", host 0x8244c6f8). V-OBSERVED oracles (Xenia 2026-10-18): zombie contact on the
# ground = flinch in place; contact in the air = thrown back; knight projectile = thrown back. 4th hit in 1.6 s = knockback hop.
extends SceneTree
const FLOOR := 480
var p: Player
var dmg: PlayerDamage
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	dmg = PlayerDamage.new()
	dmg.player = p
	await physics_frame
	await physics_frame
	p.facing = 1
	var x0 := p.position.x
	dmg.take_hit(10.0, x0 + 20.0)
	_check("ground contact type", dmg.hit_type, 1, 0)
	_check("ground contact no hop", 1.0 if p.knock else 0.0, 0.0, 0.0)
	_check("ground contact flinch", p.hurt_t, PlayerDamage.FLINCH, 0.001)
	_check("ignored while flinching", 1.0 if dmg.take_hit(10.0, x0) else 0.0, 0.0, 0.0)
	for i in 2:
		p.hurt_t = 0.0
		dmg.take_hit(10.0, x0 + 20.0)
		_check("hit %d flinch" % (i + 2), dmg.hit_type, 1, 0)
	p.hurt_t = 0.0
	dmg.take_hit(10.0, x0 + 20.0)
	_check("4th hit type (strong ground, attacker in front)", dmg.hit_type, 5, 0)
	_check("4th hit hop", 1.0 if p.knock else 0.0, 1.0, 0.0)
	_check("counter stays 3 (0x8244c8b4 skipped when strong)", dmg.hit_count, 3, 0)
	var n := 0
	while p.knock and n < 120:
		await physics_frame; n += 1
	var moved := p.position.x - x0
	_check("hop moves away from attacker", moved, -128.0 * 2.0 * 128.0 / Player.GRAVITY, 6.0)
	_check("hop clears a 40 px contact box", 1.0 if absf(moved) > 20.0 else 0.0, 1.0, 0.0)
	await physics_frame
	root.add_child(dmg)   # window timer runs in _physics_process (0x82447650)
	dmg.stage = null
	dmg.hit_win = 1.55
	p.hurt_t = 1.0   # keeps _physics_process out of the contact scan (no stage here)
	await physics_frame
	await physics_frame
	await physics_frame
	await physics_frame
	_check("window 1.6 s resets the counter", dmg.hit_count, 0, 0)
	root.remove_child(dmg)
	p.hurt_t = 0.0
	dmg.hit_count = 0
	p.on_ground = false
	dmg.take_hit(10.0, p.position.x - 20.0)
	_check("air contact type (attacker behind)", dmg.hit_type, 8, 0)
	_check("air contact hop", 1.0 if p.knock else 0.0, 1.0, 0.0)
	n = 0
	while p.knock and n < 200:
		await physics_frame; n += 1
	p.on_ground = true
	dmg.hit_count = 0
	dmg.take_hit(10.0, p.position.x + 30.0, true)
	_check("projectile type", dmg.hit_type, 5, 0)
	_check("projectile hop", 1.0 if p.knock else 0.0, 1.0, 0.0)
	# V-OBSERVED: ground contact never knocks back, even as the 4th hit; 1.5 s post-contact invincibility (INFERRED value)
	p.knock = false; p.knock_vx = 0.0; p.hurt_t = 0.0; p.on_ground = true
	p.land = 0; p.land_t = 0.0   # the projectile hop above ended in a hard landing (low posture = type 3); this check is a standing player
	dmg.hit_count = 3; dmg.hit_win = 0.0
	dmg.take_hit(10.0, p.position.x + 20.0, false, 0x40000009, true)
	_check("4th contact hit stays a flinch", dmg.hit_type, 1, 0)
	_check("contact no hop", 1.0 if p.knock else 0.0, 0.0, 0.0)
	p.hurt_t = 0.0
	_check("post-contact invincible after flinch", 1.0 if dmg.invincible() else 0.0, 1.0, 0.0)
	dmg.post_inv = 0.0
	print("ALL PASS" if fails == 0 else "%d FAIL" % fails)
	quit(fails)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)
