# Headless test: godot --headless --fixed-fps 60 --path godot --script res://tests/characters/julius_attack_fix_test.gd
# Julius attack fix list batch 3 (docs/characters/julius.md "Sonnet fix list"): JS-R1 rope points (straight / bowed, effect 13 draw), JS-P1 no landing on one-way
# floors in the swing and the first 0.1 s of the flight, JS-H1 a down hold that lands has no 0xbf recovery, JS-H2 the held-whip rise damping only from 0xb / 0xc.
extends SceneTree
const FLOOR := 480
const PLAT := 400
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
	print("PASS " if got == want else "FAIL ", name, " ", got)

func _near(name: String, got: Vector2, want: Vector2) -> void:
	_eq(name, got.distance_to(want) < 0.01, true)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	_rope()
	await _rope_transform()
	await _held_whip()
	await _one_way()
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _rope() -> void:
	var m := Vector2(100, 100)
	var e := Vector2(100, 130)
	var pts := JuliusSwing.rope_points(m, e, 0.5, 30.0, 10)
	_eq("rope: 10 links", pts.size(), 10)
	_near("rope straight: link 0 at the magnet", pts[0], m)
	_near("rope straight: link 9 at the hand", pts[9], e)
	_near("rope straight: link 3 at t = 1/3", pts[3], m + (e - m) / 3.0)
	var bowed := JuliusSwing.rope_points(m, e, PI * 0.8, 30.0, 10)
	_near("rope bowed: link 0 at the magnet", bowed[0], m)
	_near("rope bowed: link 9 at the hand (w = 1 - cos(pi/2) = 1)", bowed[9], e)
	var t := 3.0 / 9.0
	var a := Vector2(0.7071, -0.7071) * (t * 30.0)
	_near("rope bowed: link 3 = (t d - A) w + A", bowed[3], m + ((e - m) * t - a) * (1.0 - cos(PI * 0.5 * t)) + a)
	var left := JuliusSwing.rope_points(m, Vector2(70, 130), -PI * 0.8, 30.0, 10)
	var al := Vector2(-0.7071, -0.7071) * (t * 30.0)
	_near("rope bowed, d.x < 0: s = -1", left[3], m + ((Vector2(70, 130) - m) * t - al) * (1.0 - cos(PI * 0.5 * t)) + al)

## JS-R2 / JS-R3: the rope lives in the stage node (a transformed ancestor), link 0 on the magnet, link 9 on the hand point, every link wpa9 frame 0, freed with the player.
func _rope_transform() -> void:
	var r := _player(_hit())
	var world: Node2D = r[0]
	var p: Player = r[1]
	world.scale = Vector2(2, 2)
	world.position = Vector2(50, 30)
	await physics_frame
	var sw := ((p.skill as BelmontArts).inner as JuliusHeldWhip).swing
	sw.begin(Vector2(480, FLOOR - 70))
	await physics_frame
	var rope: Node2D = sw._rope
	_eq("JS-R2 rope exists, child of the stage node", [rope != null, rope.get_parent() == world], [true, true])
	sw._swing(0.0)
	sw._place_rope()
	_near("JS-R2 link 0 on the magnet (stage space)", world.to_local((rope.get_child(0) as Sprite2D).global_position), sw.mag)
	_near("JS-R2 link 9 on the hand point", world.to_local((rope.get_child(9) as Sprite2D).global_position), sw.hand_point())
	var tex0: Texture2D = (rope.get_child(0) as Sprite2D).texture
	_eq("JS-R3 every link is wpa9 frame 0", rope.get_children().all(func(c): return (c as Sprite2D).texture == tex0), true)
	p.queue_free()
	await physics_frame
	await physics_frame
	_eq("JS-R2 rope freed with the player", is_instance_valid(rope) and not rope.is_queued_for_deletion(), false)

func _player(h: StageHit, ch := 4) -> Array:
	var kit := CharacterRegistry.kit(ch)
	var world := Node2D.new()
	root.add_child(world)
	var p := Player.new()
	p.def = kit.player_def()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	return [world, p]

func _hit(plat := false) -> StageHit:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
		if plat:
			h.data[((PLAT >> 4) * h.w + tx) * 2 + 1] = 1
	return h

func _held_whip() -> void:
	var r := _player(_hit())
	var world: Node = r[0]
	var p: Player = r[1]
	await physics_frame
	await physics_frame
	var arts := p.skill as BelmontArts
	var whip := arts.inner as JuliusHeldWhip
	# JS-H2: the rise damping only from the jump rise 0xb / 0xc
	p.vel.y = -200.0
	p.on_ground = false
	p.air = Player.Air.RISE
	whip._air_start()
	_eq("JS-H2: hold from the rise 0xb is damped", whip._rising, true)
	p.vel.y = -200.0
	p.air = Player.Air.DOUBLE
	whip._air_start()
	_eq("JS-H2: hold from the double jump 0xc is damped", whip._rising, true)
	p.vel.y = -200.0
	p.air = Player.Air.DAMP
	whip._air_start()
	_eq("JS-H2: hold from the damped rise 0xd is not damped", whip._rising, false)
	p.vel.y = -200.0
	p.air = Player.Air.FALL
	whip._air_start()
	_eq("JS-H2: hold from a fall / swing flight is not damped", whip._rising, false)
	# JS-H1: a down hold (stroke 8) that lands -> idle without the 0xbf recovery
	p.fy = FLOOR - 200.0
	p.position.y = p.fy
	p.vel = Vector2.ZERO
	p.on_ground = false
	p.facing = 1
	p._air(Player.Air.FALL)
	p.attack.script_aim = Vector2(0.0, 1.0)
	await physics_frame
	p.attack.request(0)
	whip.script_x = true
	var n := 0
	while not (whip.active) and n < 400:
		await physics_frame
		n += 1
	_eq("JS-H1: the down hold starts (stroke 8)", [whip.active, whip.stroke], [true, 8])
	n = 0
	while p.on_ground == false and n < 400:
		await physics_frame
		n += 1
	for i in 3:
		await physics_frame
	_eq("JS-H1: landed down hold is over with no recovery anim", [whip.active, p.attack.recovery], [false, ""])
	world.queue_free()
	await physics_frame

func _one_way() -> void:
	var r := _player(_hit(true))
	var world: Node = r[0]
	var p: Player = r[1]
	await physics_frame
	await physics_frame
	var sw := ((p.skill as BelmontArts).inner as JuliusHeldWhip).swing
	# one-way platform at row PLAT: a falling body lands on it; with the drop-through bit it passes and lands on the solid floor
	p.fx = 480.0; p.fy = PLAT - 3.0
	p.position = Vector2(480, p.fy)
	p.on_ground = false
	sw.phase = JuliusSwing.Phase.FLIGHT
	sw.vx = 0.0; sw.vy = 100.0; sw.ax = 0.0
	sw.drop_through = false
	var n := 0
	var landed := false
	while not landed and n < 400:
		landed = sw._step(1.0 / 60.0)
		n += 1
	_eq("JS-P1 control: without the bit the flight lands on the one-way floor", int(p.fy), PLAT)
	p.fx = 480.0; p.fy = PLAT - 3.0
	p.position = Vector2(480, p.fy)
	p.on_ground = false
	sw.vy = 100.0
	sw.drop_through = true
	sw._drop_t = 0.1
	landed = false
	n = 0
	while not landed and n < 600:
		landed = sw._step(1.0 / 60.0)
		n += 1
	_eq("JS-P1: with the bit (swing / first 0.1 s) it passes through and lands on the solid floor", int(p.fy), FLOOR)
	_eq("JS-P1: the bit is cleared on landing on a solid floor", sw.drop_through, false)
	world.queue_free()
	await physics_frame
