# Debug render (not headless): godot --path godot --script res://tests/tools/stage_rooms_render.gd -- <stage id> [<out prefix>] [room ids ...]
# Stage checklist step 12 (docs/stages/00_00.md fix 9): one picture per room id of the stage's .hit2 grid (the high byte of every cell). The stage is loaded through main.tscn
# (the real StageLoader path); after 1 s of updates the camera is held on the room's grid bounds (zoom so the room fits, never above 1, never below 0.35) and the view is saved
# as <prefix>_<room>.png (default user://rooms_<stage>); the player stands on the first floor cell of the room. Look at the pictures: every room should show its art, objects and
# enemies on their floors. Prints one line per room: id, bounds (tiles), picture.
extends SceneTree
var ticks := 0
var main: Node
var rooms: Array = []   # room ids to render, in order
var bounds := {}        # room id -> Rect2i in tiles
var pre := "user://rooms"
var idx := 0
var stage := "00_05"
var only_ids: Array = []

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		stage = a[0]
	pre = a[1] if a.size() > 1 else "user://rooms_" + stage
	var only: Array = []
	for i in range(2, a.size()):
		only.append(int(a[i]))
	main = load("res://main/main.tscn").instantiate()
	main.stage_id = stage
	root.add_child(main)
	only_ids = only

func _collect() -> void:
	var hit: StageHit = main.hit
	for ty in hit.h:
		for tx in hit.w:
			var r := hit.room_at(tx, ty)
			if r == 0:   # room 0 = no room (the hit-box search always includes it)
				continue
			var b: Rect2i = bounds.get(r, Rect2i(tx, ty, 1, 1))
			bounds[r] = b.expand(Vector2i(tx, ty)).expand(Vector2i(tx + 1, ty + 1))
	rooms = only_ids if not only_ids.is_empty() else bounds.keys()
	rooms.sort()
	print("stage ", stage, ": ", bounds.size(), " room ids, rendering ", rooms.size())

func _floor_cell(hit: StageHit, room: int, b: Rect2i) -> Vector2:
	var best := Vector2.INF
	for ty in range(b.position.y, b.end.y):
		for tx in range(b.position.x, b.end.x):
			if hit.room_at(tx, ty) == room and hit.grid_type_at(tx, ty) == 0 and hit.grid_type_at(tx, ty + 1) != 0 and hit.grid_type_at(tx, ty + 1) != 4:
				var c := Vector2(tx * 16 + 8, (ty + 1) * 16)
				if best == Vector2.INF or absf(c.x - (b.position.x + b.size.x * 0.5) * 16.0) < absf(best.x - (b.position.x + b.size.x * 0.5) * 16.0):
					best = c
		if best != Vector2.INF:
			return best
	return best

func _process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 90:
		return false
	if bounds.is_empty():
		_collect()
	if idx >= rooms.size():
		return true
	var room: int = rooms[idx]
	var b: Rect2i = bounds[room]
	var hit: StageHit = main.hit
	var cam: PlayerCamera = main.cam
	var k := (ticks - 90) % 8
	if k == 0:
		var f := _floor_cell(hit, room, b)
		if f != Vector2.INF:
			p.position = f
			p.fx = f.x
			p.fy = f.y
			p.vel = Vector2.ZERO
		cam.intro_state = 6
		var size := Vector2(b.size) * 16.0
		var zoom := clampf(minf(cam.atlas.x / maxf(size.x, 1.0), cam.atlas.y / maxf(size.y, 1.0)), 0.35, 1.0)
		var centre := (Vector2(b.position) + Vector2(b.size) * 0.5) * 16.0
		cam.focus_pt = centre
		cam.set_view(zoom, centre)
	elif k == 6:
		var path := "%s_%03d.png" % [pre, room]
		root.get_texture().get_image().save_png(path)
		print("room %d tiles %s -> %s" % [room, str(b), path])
		idx += 1
	return false
