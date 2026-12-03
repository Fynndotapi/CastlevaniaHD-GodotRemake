extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	for cid in CharacterRegistry.KITS:
		await _run(1, cid)
		await _run(-1, cid)
	th.finish()

func _run(side: int, cid: int) -> void:
	var h := StageHit.new()
	h.w = 50; h.h = 40; h.data.resize(h.w * h.h * 2)
	for tx in range(10, 20):
		var ty := tx + 10
		var column := tx if side > 0 else 39 - tx
		h.set_grid_type(column, ty, 0x41 if side > 0 else 0x45)
		for below in range(ty + 1, 40): h.set_grid_type(column, below, 3)
	var p := Player.new()
	var kit := CharacterRegistry.kit(cid)
	p.def = kit.player_def()
	p.hit = h; p.use_script = true
	root.add_child(p)
	kit.build(p, null, SaveData.new())
	await physics_frame
	var start_x := 164.0 if side > 0 else 475.0
	p.fx = start_x; p.fy = 320.0; p.position = Vector2(start_x, 320)
	while not p._floor_below(floori(p.fx), floori(p.fy), true): p.fy += 1.0
	p.position.y = p.fy
	p.on_ground = true; p.air = Player.Air.NONE
	p._set_land(0x14, side * 315.0)
	var retained := true
	for i in 8:
		await physics_frame
		retained = retained and p.on_ground and p.land == 0x14
	var label := p.def.key + " downhill " + str(side)
	th.check(label + " retains ground and roll", retained)
	th.check(label + " continues down the ramp", (p.fx - start_x) * side > 26.0 and p.fy > 345.0)
	# exe rule (0x824571b0): the centre rests on the surface, the uphill trailing edge may overlap the slope; only the centre and the leading edge must be free
	th.check(label + " remains outside geometry", not h.solid(floori(p.fx), floori(p.fy) - 1) and not p._wall_ahead(floori(p.fx), floori(p.fy), side))
	p.queue_free()
	await physics_frame
