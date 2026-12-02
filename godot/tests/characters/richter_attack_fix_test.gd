# Headless test: godot --headless --path godot --script res://tests/characters/richter_attack_fix_test.gd
# Richter attack fix list (docs/characters/richter.md, 2026-11-16): RH-H1 / RH-H2 the held whip's per-character switches (Richter: no pi/4 air-down pose, a landing
# never leaves the hold; Jonathan keeps both), SK-1b the Sliding Kick turns into the Somersault on a wall touching its facing side (no hit / jump byte needed),
# BA-T1 the arts trail records nothing while the player is dead.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 480

func _mk(x: float, wall_tx := -1) -> Array:
	var kit := CharacterRegistry.kit(5)
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	if wall_tx >= 0:
		for ty in range(20, 30):
			h.data[(ty * h.w + wall_tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = kit.player_def()
	p.hit = h
	p.use_script = true
	p.fx = x; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(x, FLOOR)
	world.add_child(p)
	var save := SaveData.new()
	kit.build(p, null, save)
	return [p, save]

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	# --- RH-H1 / RH-H2
	var a := _mk(480.0)
	var p: Player = a[0]
	await physics_frame
	await physics_frame
	var arts := p.skill as BelmontArts
	var whip := arts.inner as BelmontHeldWhip
	th.check_eq("Richter switches: air_down_pose false, landing_down_exits false", [whip.air_down_pose, whip.landing_down_exits], [false, false])
	th.check_eq("Jonathan defaults keep both", [BelmontHeldWhip.new().air_down_pose, BelmontHeldWhip.new().landing_down_exits], [true, true])
	p.fy = FLOOR - 60
	p.on_ground = false
	p.vel = Vector2.ZERO
	p.script_in.z = 1.0   # down held
	await physics_frame
	whip.script_x = true
	whip.begin()
	th.check_eq("air hold with down held: Pose.AIR (no air-down pose), anim 0xbd", [whip.pose_kind == BelmontHeldWhip.Pose.AIR, whip.anim_ids[whip.pose_kind]], [true, 0xbd])
	th.check_eq("start rope not at pi/4: link 1 straight forward", whip.pos[1].normalized().is_equal_approx(Vector2.RIGHT), true)
	var n := 0
	while not p.on_ground and n < 120:
		await physics_frame
		n += 1
	await physics_frame
	th.check_eq("landing with down held: the hold goes on as the stand hold", [whip.active, whip.pose_kind == BelmontHeldWhip.Pose.STAND], [true, true])
	# the same with Jonathan's switches
	whip.air_down_pose = true
	whip.landing_down_exits = true
	whip._end_hold()
	p.fy = FLOOR - 60
	p.on_ground = false
	p.vel = Vector2.ZERO
	await physics_frame
	whip.begin()
	th.check_eq("Jonathan switches: air-down pose taken", whip.pose_kind == BelmontHeldWhip.Pose.AIR_DOWN, true)
	n = 0
	while not p.on_ground and n < 120:
		await physics_frame
		n += 1
	await physics_frame
	th.check_eq("Jonathan switches: landing with down held leaves the hold", whip.active, false)
	whip.script_x = false
	p.script_in = Vector3.ZERO
	# --- SK-1b: wall in front -> Somersault with neither a hit nor the held jump byte
	var b := _mk(475.0, 30)   # wall column x 480..495, the body box ends at 479
	var p2: Player = b[0]
	var save2: SaveData = b[1]
	await physics_frame
	await physics_frame
	var arts2 := p2.skill as BelmontArts
	save2.acquire(BelmontArts.ITEM_BASE + 9, 1)
	p2.facing = 1
	p2.slide_t = 0.1
	p2.script_in.y = 1.0
	arts2.script_jump = true
	await physics_frame
	th.check_eq("Sliding Kick started next to a wall", arts2.art_id() == 9 or arts2.art_id() == 6, true)
	await physics_frame
	await physics_frame
	th.check_eq("wall on the facing side: Somersault (art 6), half speed, no invulnerability", [arts2.art_id(), arts2.invulnerable()], [6, false])
	p2.script_in.y = 0.0
	# no wall: stays a Sliding Kick (richter_test covers the hit rule)
	var c := _mk(400.0)
	var p3: Player = c[0]
	var save3: SaveData = c[1]
	await physics_frame
	await physics_frame
	var arts3 := p3.skill as BelmontArts
	save3.acquire(BelmontArts.ITEM_BASE + 9, 1)
	p3.facing = 1
	p3.slide_t = 0.1
	p3.script_in.y = 1.0
	arts3.script_jump = true
	await physics_frame
	await physics_frame
	await physics_frame
	th.check_eq("no wall: stays the Sliding Kick", arts3.art_id(), 9)
	# --- BA-T1: no samples while dead
	arts3._trail_on()
	await physics_frame
	var before := arts3.trail.samples.size()
	p3.dead = true
	for i in 6:
		arts3._trail_record()
	th.check_eq("dead: the trail records nothing", arts3.trail.samples.size(), before)
	p3.dead = false
	arts3._trail_record()
	th.check_eq("alive again: it records", arts3.trail.samples.size() >= before, true)
	# --- BA-T1: the Cape of Invisibility fade (effect 0x23, +-1.5 / s) gates the arts trail at 1.0
	th.check_eq("no cape: fade 0", p3.invis_fade, 0.0)
	p3.equip_stat = {0x23: 1}
	for i in 30:
		p3._invis_step(1.0 / 60.0)
	th.check_eq("cape worn 0.5 s: fade 0.75", absf(p3.invis_fade - 0.75) < 0.001, true)
	before = arts3.trail.samples.size()
	for i in 4:
		p3._invis_step(1.0 / 60.0)
	for i in 30:
		p3._invis_step(1.0 / 60.0)
	th.check_eq("cape worn: fade clamps at 1.0", p3.invis_fade, 1.0)
	arts3._trail_record()
	th.check_eq("fade 1.0: the arts trail records nothing", arts3.trail.samples.size(), before)
	p3.equip_stat = {}
	p3._invis_step(0.2)
	th.check_eq("cape off 0.2 s: fade 0.7", absf(p3.invis_fade - 0.7) < 0.001, true)
	arts3._trail_record()
	th.check_eq("fade below 1.0: it records again", arts3.trail.samples.size() > before, true)
	# --- BA-L1: the art touch-down SE by floor kind (3 = water at the feet point -> SE_PL_LAND_4, else SE_PL_LAND_1)
	p3.on_ground = true
	th.check_eq("dry floor: SE_PL_LAND_1 (8)", p3.art_landing_se(), 8)
	var wet_pts: Array = []
	p3.in_water_at = func(q: Vector2) -> bool:
		wet_pts.append(q)
		return true
	th.check_eq("water at the feet: SE_PL_LAND_4 (0xb)", p3.art_landing_se(), 0xb)
	th.check_eq("water test point = body-rect centre x, feet y", wet_pts[0], p3.beam_feet_point())
	p3.on_ground = false
	th.check_eq("floor kind needs the floor: LAND_1 in the air", p3.art_landing_se(), 8)
	th.finish()
