# Headless test: godot --headless --path godot --script res://tests/characters/hurt_test.gd
# Hurt states (docs/roadmap/M1/12, COMBAT.md "Hurt states"): knockback hop 0x1c and invincibility (+0x9a0). PASS/FAIL per check.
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
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	p = Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	dmg = PlayerDamage.new()   # not in the tree: only invincible() is used
	dmg.player = p
	await physics_frame
	await physics_frame
	# hop distance = |vx| * airtime; airtime 2*|vy|/580 (Euler adds up to a frame)
	for c in [[5, 1, -1.0, 128.0, 128.0], [6, 1, 1.0, 128.0, 128.0], [7, 1, -1.0, 96.0, 64.0], [8, -1, -1.0, 96.0, 64.0]]:
		p.facing = c[1]
		var x0 := p.position.x
		p.knockback(c[0])
		_check("type %d vx" % c[0], p.knock_vx, c[2] * c[3], 0.0)
		var inv_air: bool = dmg.invincible()
		var frames := 0
		while p.knock and frames < 120:
			await physics_frame; frames += 1
		var t: float = 2.0 * c[4] / Player.GRAVITY
		_check("type %d airtime" % c[0], frames / 60.0, t, 2.5 / 60.0)
		_check("type %d distance" % c[0], (p.position.x - x0) * c[2], c[3] * t, 4.0)
		_check("type %d invincible until landing" % c[0], 1.0 if inv_air and not dmg.invincible() else 0.0, 1.0, 0.0)
		await physics_frame
	# other types: no hop (state 0x1a / 0x1b / ...)
	p.knockback(1)
	_check("type 1 no hop", 1.0 if p.knock else 0.0, 0.0, 0.0)
	# flinch: invincible and no control while hurt_t > 0 (0.2 s)
	p.hurt_t = PlayerDamage.FLINCH
	var x1 := p.position.x
	p.script_in = Vector3(1, 0, 0)
	var n := 0
	while dmg.invincible() and n < 60:
		await physics_frame
		p.hurt_t = maxf(p.hurt_t - Player.DT, 0.0)   # what player_damage.gd does each frame
		n += 1
	_check("flinch invincible time", n / 60.0, 0.2, 1.5 / 60.0)
	_check("no movement in flinch", p.position.x - x1, 0.0, 1.5)
	# hurt animation (DLL ids 0x36 flinch -> OPD 32, 0x38 hop -> 33, 0x32 type 1 -> 30) must be current after a hit
	await physics_frame
	p.hurt_anim = Player.A_HURT; p.hurt_t = PlayerDamage.FLINCH
	await physics_frame
	_check("flinch anim", 1.0 if p.cur_anim == "a%03d" % Player.A_HURT else 0.0, 1.0, 0.0)
	p.hurt_t = 0.0
	p.knockback(5)
	await physics_frame
	_check("hop anim", 1.0 if p.cur_anim == "a%03d" % Player.A_HURT_HOP else 0.0, 1.0, 0.0)
	# two hits in a row (crowd): second inside the hurt state does nothing, one after it lands
	p.hurt_t = 0.0; p.knock = false; p.hp = 300.0; p.max_hp = 300.0
	dmg.hit_count = 0; dmg.hit_win = 0.0
	p.on_ground = true; p.fy = FLOOR
	_check("hit 1 lands", 1.0 if dmg.take_hit(10.0) else 0.0, 1.0, 0.0)
	_check("hit 2 inside flinch ignored", 1.0 if dmg.take_hit(10.0) else 0.0, 0.0, 0.0)
	_check("hp after 2 hits", p.hp, 290.0, 0.0)
	p.hurt_t = 0.0
	_check("hit 3 after flinch lands", 1.0 if dmg.take_hit(10.0) else 0.0, 1.0, 0.0)
	_check("hp after 3 hits", p.hp, 280.0, 0.0)
	p.hurt_t = 0.0
	dmg.hit_type = 5
	dmg.take_hit(10.0)
	_check("hit during hop ignored", 1.0 if dmg.take_hit(10.0) else 0.0, 0.0, 0.0)
	for i in 20:   # no blink while invincible (COMBAT.md "Invincibility visuals")
		await physics_frame
		if p.spr.modulate.a < 1.0: break
	_check("no alpha blink while invincible", p.spr.modulate.a, 1.0, 0.0)
	print("ALL PASS" if fails == 0 else "%d FAIL" % fails)
	quit(fails)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)
