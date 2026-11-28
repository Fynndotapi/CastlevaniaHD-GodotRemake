# Tile type census of a stage hit.bin: godot --headless --path godot --script res://tests/tools/hit_types_scan.gd -- 00_01
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var id: String = a[0] if a.size() > 0 else "00_01"
	var h := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [id, id])
	var cnt := {}; var ex := {}; var rooms := {}
	for ty in h.h:
		for tx in h.w:
			var t := h.type_at(tx, ty)
			cnt[t] = cnt.get(t, 0) + 1
			if not ex.has(t): ex[t] = []
			if ex[t].size() < 3: ex[t].append(Vector2i(tx, ty))
			rooms[h.room_at(tx, ty)] = true
	print("size ", h.w, "x", h.h, " rooms ", rooms.size())
	var ks := cnt.keys(); ks.sort()
	for k in ks:
		print("type 0x%02x count %d e.g. %s" % [k, cnt[k], ex[k]])
	quit()
