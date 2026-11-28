# Debug probe (headless): where the boss chest of 00_00 is and what solid rows lie below it.
extends SceneTree
func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	p.hit = hit
	p.position = Vector2(400, 400)
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var c: GimmickChest = so.boss_chest
	print("chest ", c.position, " boss ", so.boss.position, " room ", so.boss_room)
	var x := int(c.position.x)
	var rows := []
	for ty in range(int(c.position.y) >> 4, 140):
		var t := hit.type_at(x >> 4, ty)
		if t != 0:
			rows.append("%d:%d" % [ty * 16, t])
	print("solid rows below chest x ", x, ": ", rows)
	for f in so.fafni_floors:
		print("floor ", f.rect())
	quit()
