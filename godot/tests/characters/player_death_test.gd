# Headless test: godot --headless --path godot --script res://tests/characters/player_death_test.gd
# Player death = DLL state 0x1f (docs/PLAYER_DEATH.md, roadmap M1/75): anim 0x46 -> OPD 35, hop (+-24, -64) with gravity 78.4,
# down on landing; crouch / slide death has no hop; other characters play their own 0x46 anim. PASS/FAIL per check.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 480
var died_n := 0

func _init() -> void:
	# 1) standing, hit from the front (type 1, odd): hop away from facing
	var p := _player()
	await physics_frame
	await physics_frame
	var dmg := _damage(p)
	p.facing = 1
	var x0 := p.position.x
	th.check_near("lethal hit lands", 1.0 if dmg.take_hit(1000.0, p.position.x + 20.0) else 0.0, 1.0, 0.0)
	th.check_near("hit type 1 (front)", dmg.hit_type, 1.0, 0.0)
	th.check_near("dead", 1.0 if p.dead else 0.0, 1.0, 0.0)
	th.check_near("died emitted once", died_n, 1.0, 0.0)
	th.check_near("hp 0", p.hp, 0.0, 0.0)
	th.check_near("no flinch / knockback", 1.0 if p.hurt_t == 0.0 and not p.knock else 0.0, 1.0, 0.0)
	th.check_near("vx away from facing", p.death_vx, -Player.DEATH_VX, 0.0)
	th.check_near("vy -64", p.vel.y, Player.DEATH_VY, 0.0)
	th.check_near("gravity 78.4", p.gravity, Player.DEATH_GRAVITY, 0.0)
	th.check_near("further hits ignored", 1.0 if dmg.take_hit(10.0) else 0.0, 0.0, 0.0)
	var frames := 0
	while not p.down and frames < 240:
		await physics_frame; frames += 1
	var t: float = 2.0 * -Player.DEATH_VY / Player.DEATH_GRAVITY   # 1.63 s
	th.check_near("airtime", frames / 60.0, t, 2.5 / 60.0)
	th.check_near("distance", x0 - p.position.x, Player.DEATH_VX * t, 2.0)
	th.check_near("death anim", 1.0 if p.cur_anim == "a%03d" % Player.A_DEATH else 0.0, 1.0, 0.0)
	var ps := p.position
	p.script_in = Vector3(1, 1, 0)   # input does nothing while dead
	for i in 30:
		await physics_frame
	th.check_near("body stays (x)", p.position.x - ps.x, 0.0, 0.0)
	th.check_near("body stays (y)", p.position.y - ps.y, 0.0, 0.0)
	th.check_near("still death anim", 1.0 if p.cur_anim == "a%03d" % Player.A_DEATH else 0.0, 1.0, 0.0)
	th.check_near("death anim does not loop", 1.0 if not p.spr.sprite_frames.get_animation_loop(p.spr.animation) else 0.0, 1.0, 0.0)
	p.queue_free()
	# 2) hit from behind (type 2, even): hop toward facing
	p = _player()
	await physics_frame
	dmg = _damage(p)
	p.facing = -1
	dmg.take_hit(1000.0, p.position.x + 20.0)
	th.check_near("type 2 (behind)", dmg.hit_type, 2.0, 0.0)
	th.check_near("vx toward facing", p.death_vx, -Player.DEATH_VX, 0.0)
	p.queue_free()
	# 3) crouching on the ground (motion mode 1): no hop, down at once
	p = _player()
	await physics_frame
	p.script_in = Vector3(0, 0, 1)
	await physics_frame
	await physics_frame
	th.check_near("crouching", 1.0 if p.crouching else 0.0, 1.0, 0.0)
	dmg = _damage(p)
	ps = p.position
	dmg.take_hit(1000.0, p.position.x + 20.0)
	th.check_near("crouch death: no vy", p.vel.y, 0.0, 0.0)
	await physics_frame
	await physics_frame
	th.check_near("crouch death: down", 1.0 if p.down else 0.0, 1.0, 0.0)
	th.check_near("crouch death: no move", (p.position - ps).length(), 0.0, 0.0)
	p.queue_free()
	# 4) dying in the air falls to the floor before it is down
	p = _player()
	p.fy = FLOOR - 64; p.on_ground = false
	await physics_frame
	dmg = _damage(p)
	dmg.take_hit(1000.0, p.position.x + 20.0)
	frames = 0
	while not p.down and frames < 400:
		await physics_frame; frames += 1
	th.check_near("air death lands on the floor", p.position.y, FLOOR, 0.0)
	p.queue_free()
	# 5) data-driven anim: every character's table maps DLL anim 0x46; the remap turns Soma's a035 into it
	for id in [CharacterRegistry.SOMA, CharacterRegistry.ALUCARD, CharacterRegistry.JONATHAN, CharacterRegistry.CHARLOTTE, CharacterRegistry.SHANOA,
			CharacterRegistry.YOKO, CharacterRegistry.MARIA, CharacterRegistry.JULIUS, CharacterRegistry.RICHTER, CharacterRegistry.SIMON, CharacterRegistry.FUMA]:
		var def := CharacterRegistry.kit(id).player_def()
		var o := def.opd_of(0x46)
		var r: Dictionary = def.soma_remap()
		var got: String = r.get("a%03d" % Player.A_DEATH, "a%03d" % Player.A_DEATH)
		th.check_near("%s death anim = its 0x46" % def.key, 1.0 if o >= 0 and got == "a%03d" % o else 0.0, 1.0, 0.0)
	th.finish()

func _player() -> Player:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	return p

func _damage(p: Player) -> PlayerDamage:
	var dmg := PlayerDamage.new()   # not in the tree: take_hit only
	dmg.player = p
	died_n = 0
	dmg.died.connect(func(): died_n += 1)
	return dmg

