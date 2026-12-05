extends SceneTree
var th := TestHarness.new(self)
func _parts_below_player(m: EnemyPuppet) -> bool:
	for n in m.get_children():
		if n is Sprite2D or n is AnimatedSprite2D:
			if DrawOrder.effective_z(n) >= DrawOrder.PLAYER:
				return false
	return true
func _init() -> void:
	var m := EnemyPuppet.new()
	m.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(m)
	m.setup("res://assets/enemies/boss_puppet", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/boss_puppet/enemy.json")))
	th.check("all Puppet Master body parts remain below player and shots", _parts_below_player(m))
	th.check_eq("front body remains at native enemy depth band", DrawOrder.effective_z(m.spr), DrawOrder.ENEMY)
	m.z_index = DrawOrder.ENEMY + 5 - m.PART_DEPTH_MAX
	th.check("entrance depth lift keeps every part below the player", _parts_below_player(m))
	th.check("entrance body is in front of normal enemy depth", DrawOrder.effective_z(m.spr) > DrawOrder.ENEMY)
	m.queue_free(); await process_frame
	th.finish()
