# Reference: shared attachment decoder 0x823cf090, not sprite bounds.
extends SceneTree
var th := TestHarness.new(self)
func _init() -> void:
	for e in [EnemyGurkhaMaster.new(), EnemyTreant.new(), EnemyGergoth.new(), EnemyMenace.new(), EnemyDullahan.new(), EnemyFireDemon.new(), EnemySeaDemon.new(), EnemyThunderDemon.new()]:
		var jp := JntPlayer.new()
		jp.sk = {"joints": [{"flipX": false, "flipY": false}]}
		jp.wx = PackedFloat32Array([0]); jp.wy = PackedFloat32Array([0]); jp.wa = PackedInt32Array([0])
		jp.body_scale = 2.0 if e is EnemyMenace else 1.0
		e.jp = jp
		var origin: Vector2 = e.jnt_point() if e.has_method("jnt_point") else e.position
		if e is EnemySeaDemon: origin += jp.position
		# Height byte 16 has bit 4 set, but it is not a flip flag.
		var rec: Array = [0x40, 0, 10, 8, 16, 0, 3, 0]
		var b: Rect2 = e._pts_box(rec)
		var s := jp.body_scale
		th.check(e.get_script().resource_path + " height byte does not reverse attachment offset", b.get_center().distance_to(origin + Vector2(0, 10 * s)) < 0.001, str(b))
		jp.sk.joints[0].flipY = true
		b = e._pts_box(rec)
		th.check("joint flipY reverses attachment offset", b.get_center().distance_to(origin + Vector2(0, -10 * s)) < 0.001, str(b))
		jp.sk.joints[0].flipY = false
		jp.sk.joints[0].flipX = true
		rec[0] = 0
		b = e._pts_box(rec)
		th.check("joint flipX reverses horizontal offset", b.get_center().distance_to(origin + Vector2(-10 * s, 0)) < 0.001, str(b))
		jp.flip = true
		b = e._pts_box(rec)
		th.check("facing XOR joint flipX", b.get_center().distance_to(origin + Vector2(10 * s, 0)) < 0.001, str(b))
		th.check("attachment extents use object scale", b.size == Vector2(8, 16) * s, str(b.size))
		if "husk" in e and e.husk.get_parent() == null: e.husk.free()
		jp.free(); e.spr.free(); e.free()
	var part := JntPlayer.new()
	part.sk = {"joints": [{"flipX": true, "flipY": false}]}
	part.wx = PackedFloat32Array([20]); part.wy = PackedFloat32Array([30]); part.wa = PackedInt32Array([16384])
	part.flip = true
	var detached := part.attachment_box([0, 0, 10, 9, 17, 0, 3, 0], Vector2(900, 900), Vector2(100, 200), PI / 2.0)
	th.check("detached point and rotation replace skeleton pose", detached.get_center().distance_to(Vector2(100, 210)) < 0.001, str(detached))
	th.check("odd extents truncate before scaling", detached.size == Vector2(8, 16), str(detached.size))
	part.free()
	th.finish()
