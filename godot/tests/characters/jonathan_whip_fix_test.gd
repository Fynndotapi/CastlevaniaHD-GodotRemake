# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_whip_fix_test.gd
# Whip fix list 2026-11-15 (docs/attacks/weapon-type/whip-jonathan.md): W1 air lash anim only with down held, W2 air-down hold angle pi/4, W3 ground release
# recovery anim, W4 air hold keeps the rising vy (damped).
extends SceneTree
const FLOOR := 480
var fails := 0
var p: Player
var atk: JonathanAttack
var whip: BelmontHeldWhip

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.def = load("res://characters/jonathan/jonathan.tres")
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	root.add_child(p)
	atk = JonathanAttack.new()
	p.add_child(atk)
	atk.setup_jonathan(p, null, p.def, SaveData.new())
	p.attack = atk
	var guard := BelmontGuard.new()
	p.add_child(guard)
	guard.setup(p, p.def)
	whip = BelmontHeldWhip.new()
	p.add_child(whip)
	whip.setup_whip(p, atk, guard)
	atk.held_whip = whip
	p.max_hp = 300.0
	p.hp = 300.0
	await physics_frame
	await physics_frame

	# --- W1: falling air lash without down = rising anim 0xbd; with down = 0xc1
	atk.cooldowns = [0.0, 0.0]
	p.on_ground = false
	p.air = Player.Air.FALL
	p.position.y = FLOOR - 100.0
	atk.script_aim = Vector2.ZERO
	p.down_input = false
	atk.request(0)
	_eq("W1: falling lash without down plays 0xbd", atk.body_anim(), "a%03d" % p.def.opd_of(0xbd))
	atk.cancel()
	atk.cooldowns = [0.0, 0.0]
	atk.script_aim = Vector2(0, 1)
	p.down_input = true
	atk.request(0)
	_eq("W1: falling lash with down plays 0xc1", atk.body_anim(), "a%03d" % p.def.opd_of(0xc1))
	atk.cancel()
	atk.script_aim = Vector2.ZERO
	p.down_input = false

	# --- W2: air-down hold lays the rope at pi / 4
	p.position = Vector2(320, FLOOR - 100.0)
	p.vel = Vector2.ZERO
	p.on_ground = false
	p.air = Player.Air.FALL
	p.down_input = true
	whip.script_x = true
	whip.begin()
	_eq("W2: air-down pose", whip.pose_kind, BelmontHeldWhip.Pose.AIR_DOWN)
	_eq("W2: link 13 at (36.77, 36.77) from the hand", [snappedf(whip.pos[13].x, 0.01), snappedf(whip.pos[13].y, 0.01)], [36.77, 36.77])
	_eq("W2: hand (18, -25)", whip.hand(), Vector2(18, -25) * Vector2(p.facing, 1))
	whip._end_hold()
	p.down_input = false
	# the plain air hold stays at angle 0
	whip.script_x = true
	whip.begin()
	_eq("W2: plain air hold link 13 straight out", whip.pos[13], Vector2(52, 0))
	whip._end_hold()

	# --- W4: a hold entered from a jump keeps its rise (damped), then 0
	p.on_ground = false
	p.air = Player.Air.RISE
	p.position = Vector2(320, FLOOR - 100.0)
	p.fx = 320.0; p.fy = FLOOR - 100.0
	p.vel = Vector2(0, -200)
	whip.script_x = true
	whip.begin()
	_eq("W4: vy kept at the hold start", p.vel.y, -200.0)
	await physics_frame
	await physics_frame
	_eq("W4: still rising a few frames later", p.vel.y < 0.0 and p.position.y < FLOOR - 100.0 - 1.0, true)
	var n := 0
	while p.vel.y < 0.0 and n < 300:
		await physics_frame
		n += 1
	_eq("W4: the rise ends", p.vel.y >= 0.0 and n < 300, true)
	whip.script_x = false
	await physics_frame
	n = 0
	while not p.on_ground and n < 400:
		await physics_frame
		n += 1
	await physics_frame
	atk.cooldowns = [0.0, 0.0]

	# --- W3: ground release = recovery anim 0xbf (stand), 0xc0 (crouch)
	p.on_ground = true
	p.position = Vector2(320, FLOOR)
	p.vel = Vector2.ZERO
	p.air = Player.Air.NONE
	whip.script_x = true
	atk.crouch = false
	p.script_in = Vector3.ZERO
	whip.begin()
	_eq("W3: stand hold", whip.pose_kind, BelmontHeldWhip.Pose.STAND)
	whip.script_x = false
	await physics_frame
	_eq("W3: stand release -> recovery 0xbf", atk.recovery, "a%03d" % p.def.opd_of(0xbf))
	atk.recovery = ""
	whip.script_x = true
	atk.crouch = true
	p.script_in = Vector3(0, 0, 1)
	await physics_frame
	whip.begin()
	_eq("W3: crouch hold", whip.pose_kind, BelmontHeldWhip.Pose.CROUCH)
	whip.script_x = false
	await physics_frame
	_eq("W3: crouch release -> recovery 0xc0", [atk.recovery, atk.recovery_crouch], ["a%03d" % p.def.opd_of(0xc0), true])
	atk.recovery = ""
	atk.crouch = false
	p.script_in = Vector3.ZERO
	# landing with down held: no recovery
	p.crouching = false
	whip.script_x = true
	p.on_ground = false
	p.air = Player.Air.FALL
	p.position.y = FLOOR - 40.0
	p.vel = Vector2.ZERO
	p.script_in = Vector3(0, 0, 1)
	whip.begin()
	n = 0
	while not p.on_ground and n < 300:
		await physics_frame
		n += 1
	await physics_frame
	_eq("W3: landing with down held: hold ends, no recovery", [whip.active, atk.recovery], [false, ""])
	print("jonathan_whip_fix_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
