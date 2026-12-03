# godot --headless --path godot --script res://tests/tools/replica_audit.gd
# Which scripts can NetVisuals replicate (M5/34 "VIS gaps")? Builds each characters/ and combat/ script bare (what a replica starts as: no setup, no object
# variables), adds it with processing disabled and prints "REPLICA <path> (n driven)" for those that draw (themselves or an inner-class child its _ready builds),
# so a SCRIPT ERROR in the output belongs to the line above it.
extends SceneTree
func _init() -> void:
	await process_frame
	var vis := NetVisuals.new()
	var root := Node2D.new()
	get_root().add_child(root)
	var paths := []
	for dir in ["res://characters", "res://combat"]:
		_scan(dir, paths)
	paths.sort()
	var me := Player.new()
	for p in paths:
		var s: Script = load(p)
		if s == null or not s.can_instantiate() or not (s.get_instance_base_type() in ["Node2D", "Node", "Sprite2D", "AnimatedSprite2D"]):
			continue
		print("BUILD ", p)
		var n = s.new()
		if not (n is Node2D) or n is Player:
			if n is Node:
				n.free()
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(n)
		var d := []
		if vis._replicable(n, me, d):
			print("REPLICA ", p, " (", d.size(), " driven)")
			n.queue_redraw()
			await process_frame
			await process_frame
		n.queue_free()
	me.free()
	print("replica audit done")
	quit()

func _scan(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, out)
