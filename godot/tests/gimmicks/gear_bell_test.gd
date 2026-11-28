# Headless test: godot --headless --path godot --script res://tests/gimmicks/gear_bell_test.gd   (docs/roadmap/M1/44, 45)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	var gears := so.movers.filter(func(m): return m is GimmickGear)
	var decos := so.get_children().filter(func(c): return c is GimmickGearDeco)
	_check("one solid gear0, 35 gearobj decorations", gears.size() == 1 and decos.size() == 35, "%d %d" % [gears.size(), decos.size()])
	var g: GimmickGear = gears[0]
	_check("gear0 radius 48, one turn per 6 s reversed", g.radius == 48.0 and absf(g.rate + TAU / 6.0) < 1e-4, str(g.rate))
	_check("gear0 is the one-way kind: not solid (jump through from below / the sides), top rim is a one-way floor", not g.solid_kind() and not hit.solid(2170, 1184 + 40) and not hit.solid(2170, 1184) and hit.oneway_floor(2170, 1184 - 48) and not hit.oneway_floor(2170, 1184 + 48) and not hit.oneway_floor(2170 + 60, 1184 - 40))
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)   # isolate the carry from player physics
	so.players.append(p)
	p.fx = 2170.0
	p.fy = 1184.0 - 48.0
	p.position = Vector2(p.fx, p.fy)
	p.on_ground = true
	for i in 30: await physics_frame
	var ang := (Vector2(p.fx, p.fy) - g.position).angle()
	_check("rider is turned round the centre (0.5 s = 30 deg)", absf(absf(wrapf(ang + PI / 2.0, -PI, PI)) - deg_to_rad(30.0)) < 0.05, str(rad_to_deg(ang)))
	var bells := so.movers.filter(func(m): return m is GimmickBell)
	_check("3 bells", bells.size() == 3)
	var b: GimmickBell = bells[0]
	_check("bell depth 20000 layer 3: in front of the players", b.z_index == DrawOrder.layer_depth(3, 20000.0) and b.z_index > DrawOrder.PLAYER)
	_check("crown and lips solid", hit.solid(int(b.position.x), int(b.position.y) - 25) and hit.solid(int(b.position.x) - 40, int(b.position.y) + 34))
	p.fx = b.position.x + 5
	p.fy = b.position.y - 33
	p.position = Vector2(p.fx, p.fy)
	await physics_frame
	await physics_frame
	_check("landing rings it once (swing to the right)", b.swinging and b.rings == 1 and b.dir == 1, "%s %d" % [b.swinging, b.rings])
	_check("SE 0x104 SE_GM_CHURCH_CHIME when the swing starts", SePlayer.cue(0x104) != "" and SePlayer.cue(0x104) in SePlayer.played, SePlayer.cue(0x104))
	for i in 60: await physics_frame
	_check("0.8 s swing then idle, no re-ring while still standing", not b.swinging and b.rings == 1, "%d" % b.rings)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
