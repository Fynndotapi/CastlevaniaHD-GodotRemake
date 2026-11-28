# Headless: godot --headless --path godot --script res://tests/gimmicks/cloud_test.gd   (docs/gimmicks/cloud.md "Cloud projection RE", fix list 1-4)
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
	var c := GimmickCloud.add_to(so, {"params": [1, 6]})
	c.set_physics_process(false)
	_check("p1 = 6 clouds, state 0, alpha 0", c.clouds.size() == 6 and c.clouds[0].state == 0 and c.clouds[0].alpha == 0.0)
	var ok := true
	for r in c.clouds:
		var s: float = r.z
		var d: float = s * 0.5 + 1.0
		ok = ok and s >= 70.0 and s <= 200.0 and absf(r.x) <= d * 1.575 + 1e-3 and r.y >= d * 0.25 - 1e-3 and r.y <= d * 0.7 + 1e-3 and r.vz >= -150.0 and r.vz <= -80.0 and r.f4 >= 100.0 and r.f4 <= 300.0 and absf(r.spin) <= 0.3 and absf(r.rot) <= PI
	_check("spawn: s 70..200, lanes = D x (ndc x +-1.575, ndc y 0.25..0.7), vz -150..-80, f4 100..300, spin +-0.3", ok)
	var r0: Dictionary = c.clouds[0]
	var z0: float = r0.z
	var x0: float = r0.x
	c.step(1.0 / 60.0)
	_check("tick: z += vz dt, x / y unchanged", absf(r0.z - (z0 + r0.vz / 60.0)) < 1e-4 and r0.x == x0)
	_check("fade in +2/s", absf(r0.alpha - 2.0 / 60.0) < 1e-5)
	for i in 30:
		c.step(1.0 / 60.0)
	_check("alpha reaches 1 after 0.5 s: state 1", r0.alpha == 1.0 and r0.state == 1 or r0.state >= 1)
	# visibility box
	_check("visibility: aspect 16/9, d <= 0 false, x beyond 1.1 aspect false, y beyond 1.1 false", not GimmickCloud.visible_test(0, 0, -2.0, 1.78) and not GimmickCloud.visible_test(2.0 * 3.0, 0, 4.0, 1.78) and not GimmickCloud.visible_test(0, 3.4, 4.0, 1.78) and GimmickCloud.visible_test(1.5 * 3.0, 0.5 * 3.0, 4.0, 1.78))
	# the approach: ndc grows as z shrinks -> the cloud leaves the box, fades out in 0.2 s, respawns (count stays p1)
	var n0: int = c.spawned
	var t := 0
	while c.spawned == n0 and t < 1200:
		c.step(1.0 / 60.0)
		t += 1
	_check("a cloud leaves the box (divisor 1 + z / 2 shrinks), fades out at -5/s and respawns; the count stays 6", c.spawned > n0 and c.clouds.size() == 6, "%d ticks" % t)
	var rr: Dictionary = c.clouds[0]
	c._place(rr)
	var d1: float = 1.0 + rr.z * 0.5
	var expect: Vector2 = c.view.get_center() + Vector2(rr.x / d1, -rr.y / d1) * (c.view.size.y * 0.5)
	_check("screen position = centre + (x, -y) / (1 + z / 2) x H / 2", rr.node.position.is_equal_approx(expect))
	_check("size = tex x f4 / (1 + z / 2) (128 px texture, f4 200, z 100 -> 502 px; f4 300, z 70 -> 1067 px; f4 100, z 200 -> 127 px)", absf(GimmickCloud.cloud_scale(200.0, 100.0) * 128.0 - 502.0) < 0.5 and absf(GimmickCloud.cloud_scale(300.0, 70.0) * 128.0 - 1067.0) < 1.0 and absf(GimmickCloud.cloud_scale(100.0, 200.0) * 128.0 - 126.7) < 0.5 and absf(rr.node.scale.x - GimmickCloud.cloud_scale(rr.f4, rr.z) / 0.98) < 1e-5)
	# fix 7-9: flip_v, rotation = -rot, uv inset region, zoom-free size
	var sp: Sprite2D = rr.node
	_check("fix 8: flip_v and rotation = -rot", sp.flip_v and absf(sp.rotation + rr.rot) < 1e-6)
	var ts := sp.texture.get_size()
	_check("fix 9: region = 0.01 .. 0.99 of the texture", sp.region_enabled and sp.region_rect.position.is_equal_approx(ts * 0.01) and sp.region_rect.size.is_equal_approx(ts * 0.98))
	_check("fix 9: on-screen width = tex x f4 / (1 + z / 2)", absf(sp.region_rect.size.x * sp.scale.x - ts.x * GimmickCloud.cloud_scale(rr.f4, rr.z)) < 0.01)
	var w1: float = sp.region_rect.size.x * sp.scale.x
	c.zoom = 0.5
	c._place(rr)
	_check("fix 7: sprite scale x zoom constant (on-screen size independent of the camera zoom)", absf(sp.region_rect.size.x * sp.scale.x * 0.5 - w1) < 0.01)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
