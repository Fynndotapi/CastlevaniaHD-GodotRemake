# Headless test: godot --headless --path godot --script res://tests/gimmicks/set_item_test.gd   (docs/roadmap/M1/57)
# stage00_00 setItem: 5 persistent item pickups (cat 13 use items), spawned at init, collected on touch.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var data := StageObjects.load_data("00_00")
	var objs := []
	for o in data.get("objects", []):
		if o.name == "setItem":
			objs.append(o)
	_check("1 setItem object in stage00_00", objs.size() == 1, str(objs.size()))
	var es := GimmickSetItem.entries(objs[0].params)
	_check("5 triples", es.size() == 5, str(es))
	var ids := es.map(func(e): return e[2])
	_check("ids 2376 / 2342 / 2329 / 2376 / 2352", ids == [2376, 2342, 2329, 2376, 2352], str(ids))
	_check("category 13 base 2321 (+55)", GimmickSetItem.BASE[13] + 55 == 2376)
	_check("no hit map: y unchanged", GimmickSetItem.place(null, 5, 5) == 5)

	GameInput.setup()
	var far := Player.new()
	far.hit = hit
	far.position = Vector2(-1000, -1000)
	root.add_child(far)
	var so := StageObjects.new()
	so.data = {"objects": objs}
	so.hit = hit
	so.players = [far]
	root.add_child(so)
	var made := GimmickSetItem.add_to(so, objs[0])
	_check("5 pickups spawned", made.size() == 5, str(made.size()))
	_check("all persistent", made.all(func(m): return m.persistent))
	for i in 600:
		await physics_frame
	for m in made:
		print("  item ", m.id, " at ", m.position)
	var alive := made.filter(func(m): return is_instance_valid(m) and not m.done)
	_check("no expiry after 10 s", alive.size() == 5, str(alive.size()))
	var m0: Pickup = made[0]
	var got := []
	m0.collected.connect(func(_pk, pl): got.append(pl))
	var pl := Player.new()
	pl.hit = hit
	root.add_child(pl)
	pl.fx = m0.position.x
	pl.fy = m0.position.y
	m0.players = [pl]
	pl.position = m0.position
	for i in 3:
		await physics_frame
	_check("touch collects the item", got.size() == 1 and not is_instance_valid(m0), str(got.size()))
	# online (docs/gimmicks/setItem.md fix 1): each console keeps its own copy; only the local player (slot 0 here) can take it, a remote copy standing on it does not
	var pa := Player.new()
	pa.hit = hit
	pa.position = Vector2(-2000, -2000)
	root.add_child(pa)
	var pb := Player.new()
	pb.hit = hit
	pb.position = Vector2(-3000, -3000)
	root.add_child(pb)
	var so2 := StageObjects.new()
	so2.data = {"objects": objs}
	so2.hit = hit
	so2.players = [pa, pb]
	so2.net_act = func(_n, _k, _a): pass   # online: the world event path exists
	root.add_child(so2)
	var made2 := GimmickSetItem.add_to(so2, objs[0])
	var m1: Pickup = made2[1]
	pb.fx = m1.position.x
	pb.fy = m1.position.y
	pb.position = m1.position
	for i in 4:
		await physics_frame
	_check("online: a remote copy standing on the item does not take it", is_instance_valid(m1) and not m1.done)
	pb.position = Vector2(-3000, -3000)
	pa.fx = m1.position.x
	pa.fy = m1.position.y
	pa.position = m1.position
	for i in 4:
		await physics_frame
	_check("online: the local player takes it", not is_instance_valid(m1) or m1.done)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
