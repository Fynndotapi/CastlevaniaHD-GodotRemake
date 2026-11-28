# Headless: godot --headless --path godot --script res://tests/gimmicks/viscera_test.gd
# viscera (docs/gimmicks/viscera.md): Init params (00_02 object 0), scroll 0.1 /s wrapped to [0, 1), wobble 0.4488 rad/s wrapped, light axis (fix 7). Draw: tube mesh arrays (docs "RE pass 2").
extends SceneTree
var fails := 0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var so := Node2D.new()
	root.add_child(so)
	# p6 -1, p7 0x333333ff, p8 10.0 (0x41200000), p9 7.0 (0x40e00000)
	var g := GimmickViscera.add_to(so, {"x": 1952, "y": 1152, "params": [8, 1, 1200, 32, 2, 12, -1, 0x333333ff, 0x41200000, 0x40e00000]})
	_check("Init: centre, p0, depth range 1199, segments 32, rows 2 x 12", g.centre == Vector2(1952, 1152) and g.p0 == 8 and g.depth_range == 1199.0 and g.segments == 32 and g.rows_a * g.rows_b == 24)
	_check("scroll speed 1 / 10 = 0.1 /s, wobble speed pi / 7 = 0.4488", absf(g.scroll_speed - 0.1) < 1e-6 and absf(g.wobble_speed - PI / 7.0) < 1e-5, str([g.scroll_speed, g.wobble_speed]))
	_check("colours p6 0xffffffff, p7 0x333333ff", g.colour_a == 0xffffffff and g.colour_b == 0x333333ff)
	for i in 60:
		await physics_frame
	_check("1 s: scroll about 0.1, wobble about 0.449, clock about 1", absf(g.scroll - 0.1) < 0.02 and absf(g.wobble - 0.4488) < 0.05 and absf(g.clock - 1.0) < 0.1, str([g.scroll, g.wobble, g.clock]))
	g.scroll = 0.99
	for i in 20:
		await physics_frame
	_check("scroll wraps to [0, 1)", g.scroll >= 0.0 and g.scroll < 0.1)
	_check("light axis: a = pi/6 cos(pi t/2), b = -pi/6 sin^2(pi t/2), unit vector", absf(g.light_ab().x - PI / 6.0 * cos(PI * 0.5 * g.clock)) < 1e-6 and absf(g.light_ab().y + PI / 6.0 * pow(sin(PI * 0.5 * g.clock), 2.0)) < 1e-6 and absf(g.light_vec().length() - 1.0) < 1e-5)
	g.clock = 0.0
	_check("light axis at t = 0: a = pi/6, b = 0 (vector (0, -0.5, 0.866))", absf(g.light_ab().x - PI / 6.0) < 1e-6 and absf(g.light_ab().y) < 1e-6 and absf(g.light_vec().y + 0.5) < 1e-5)
	# draw: 32 x 24 quads, edge radii from p1, centre-to-rim colour lerp, layer 2 depth 5000 band
	g.wobble = 0.0
	g.scroll = 0.25
	var arr := g.build_arrays()
	var verts: PackedVector2Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	_check("mesh: 32 x 24 quads x 4 vertices, 6 indices each", verts.size() == 32 * 24 * 4 and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == 32 * 24 * 6)
	var r := g.edge_radii(3)
	_check("edge radii start at p1 = 1 and grow (step 49.96)", r.size() == 25 and r[0] == 1.0 and r[24] > r[0] + 24 * 49.96 * 0.2 and r[24] < 1.0 + 24 * 49.96 * 2.2 + 1.0, str(r[24]))
	_check("edge 0 and edge 32 reuse the wave of edge 1", g.edge_radii(0) == g.edge_radii(1) and g.edge_radii(32) == g.edge_radii(1))
	# quad 0 (segment 0, ring 0): corner 1 = (r(0, 0), theta 0) = (1, 0); corner 0 = (r(0, 1), 0) on +x
	_check("quad 0 corner 1 is (p1, 0), corner 0 lies on +x", verts[1].is_equal_approx(Vector2(1, 0)) and absf(verts[0].y) < 1e-4 and verts[0].x > 1.0)
	_check("u = 1 - row / 24 - scroll, v = i / 32", absf(uvs[1].x - (1.0 - 0.25)) < 1e-5 and absf(uvs[0].x - (1.0 - 1.0 / 24.0 - 0.25)) < 1e-5 and uvs[1].y == 0.0 and absf(uvs[2].y - 1.0 / 32.0) < 1e-6)
	_check("colour: white at ring 0, 0x333333 at the rim ring", cols[1].is_equal_approx(Color.WHITE) and cols[0].r < 1.0 and absf(cols[0].r - (1.0 - (1.0 - 0.2) / 24.0)) < 1e-3)
	var last := (23 * 4)
	_check("last ring colour reaches 0x333333", absf(cols[last].r - 0.2) < 1e-3, str(cols[last]))
	_check("layer 2 depth 5000: behind the room tiles", g.z_index < DrawOrder.STAGE_FG and g.z_index == DrawOrder.layer_depth(2, 5000.0))
	print("fails ", fails)
	quit(1 if fails > 0 else 0)
