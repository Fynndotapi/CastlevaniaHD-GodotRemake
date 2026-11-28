# Headless test: godot --headless --path godot --script res://tests/characters/alucard_valmanway_test.gd
# Alucard + Valmanway (row 0x11): the cast row runs in place while a direction is held (no swing state, no rooting, cooldown 0.2 s, slash chain
# spawned), and plays the rooting body anim 0x7d (0.5 s) when he stands still (dllAlucard 0x83012070 args 1 / 1 from the walk / run Updates, Enter 0x83011ab8).
extends SceneTree
const FLOOR := 480
var fails := 0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	await physics_frame
	var a := AlucardAttack.new()
	p.add_child(a)
	a.setup_alucard(p, null, p.def)
	p.attack = a
	await physics_frame
	a.cooldowns = [0.0, 0.0]
	a.set_hands(ItemDef.of(51 + 0x11), null)
	# running: direction held
	p.script_in = Vector3(1, 0, 0)
	a.script_aim = Vector2(1, 0)
	var s0 := a.slashes.size()
	_check("running: Valmanway accepted", a.request(0))
	_check("running: no swing state, not rooted", not a.attacking and p._input_vec().x == 1.0)
	_check("running: cooldown 0.2 s and a slash chain started", absf(a.cooldowns[0] - 0.2) < 0.001 and a.slashes.size() == s0 + 1)
	_check("running: a second press inside the cooldown is refused", not a.request(0))
	for i in 15:
		await physics_frame
	_check("running: spam works again after the cooldown", a.request(0) and not a.attacking)
	# standing still: the Enter plays body 0x7d and roots him
	a.cooldowns = [0.0, 0.0]
	a.script_aim = Vector2.ZERO
	p.script_in = Vector3.ZERO
	for i in 30:
		await physics_frame
	_check("standing: accepted, swing state with body 0x7d, rooted", a.request(0) and a.attacking and a.body_anim() == "a%03d" % maxi(p.def.opd_of(0x7d), 0))
	var t := 0.0
	while a.attacking and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	_check("standing: rooted for the 0x7d anim (about 0.5 s)", t > 0.4 and t < 0.6, str(t))
	print("alucard_valmanway_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
