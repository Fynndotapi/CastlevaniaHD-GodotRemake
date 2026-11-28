# Headless test: godot --headless --path godot --script res://tests/net/copy_character_test.gd
# Online copies (V play-test: "player two sees the host as Soma but the host is Alucard"): every console builds each slot with the roster's
# character: def, body sprite set and palette variant, also after a Preparations change (set_character), for 3 players.
extends SceneTree
var fails := 0
var port := 25010
func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _wait(cond: Callable, max_s := 4.0) -> bool:
	var t := 0.0
	while not cond.call():
		if t > max_s:
			return false
		await physics_frame
		t += 1.0 / 60.0
	return true

func _node(nm: String) -> NetSession:
	var side := Node2D.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _init() -> void:
	GameInput.setup()
	await process_frame
	var t := [_node("H"), _node("C0"), _node("C1")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 3, "hard": false, "chapter": 2}, port)
	t[1].char_id = 3
	t[2].char_id = 7
	for i in 2:
		t[i + 1].join_lobby("127.0.0.1", port)
		await _wait(func(): return t[0].roster.size() == i + 2 and t[i + 1].in_team)
	# Preparations: the host changes to Alucard (2), colour 3; client 1 to Maria (9)
	t[0].set_character(2, 3)
	t[2].set_character(9, 1)
	await _wait(func(): return t.all(func(x): return int(x.roster[0][NetSession.R_CHAR]) == 2 and int(x.roster[2][NetSession.R_CHAR]) == 9), 2.0)
	t[0].finalize()
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await _wait(func(): return t[0].all_ready())
	t[0].try_start()
	await _wait(func(): return t.all(func(x): return x.started))
	var want := [2, 3, 9]
	var ld := []
	for n in t:
		var specs := []
		for r in n.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": int(r[NetSession.R_COLOR])})
		seed(n.start_seed)
		var l := StageLoader.new()
		l.build(n.get_parent(), "00_01", specs, n.local_slot)
		for i in l.players.size():
			l.players[i].set_variant(int(specs[i].color))
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	await process_frame
	await process_frame
	for k in 3:
		var ok := true
		var info := ""
		for i in 3:
			var p: Player = ld[k].players[i]
			var def_id: int = p.def.char_id
			info += " slot%d def=%d dir=%s var=%d;" % [i, def_id, p.def.sprite_dir.get_file(), p.variant]
			if def_id != want[i]:
				ok = false
		_ok("console %d: every slot is the roster's character" % k, ok, info)
	# the copies' sprite set is the character's (not Soma's): compare the sprite dir and the loaded frames' resource
	for k in 3:
		for i in 3:
			var p: Player = ld[k].players[i]
			var expect_dir: String = CharacterRegistry.kit(want[i]).player_def().sprite_dir
			_ok("console %d slot %d: sprite dir %s" % [k, i, expect_dir.get_file()], p.def.sprite_dir == expect_dir)
	# comrade panels: each shows the portrait of that player's own character (they all showed Soma)
	for k in 3:
		var hud: Hud = ld[k].hud
		await process_frame
		var good := hud._busts.size() == 2
		var info := ""
		for i in hud._busts:
			var tex: Texture2D = (hud._busts[i] as Sprite2D).texture
			var want_dir: String = hud.players[i].def.sprite_dir
			info += " " + (tex.resource_path.get_base_dir().get_base_dir().get_file() if tex != null else "none")
			good = good and tex != null and tex.resource_path.begins_with(want_dir)
		_ok("console %d: comrade portraits are the characters' own" % k, good, info)
	_ok("colour variants follow the roster", [0, 1, 2].all(func(k): return ld[k].players[0].variant == 3 and ld[k].players[2].variant == 1))
	for n in t:
		n.shutdown()
	print("copy_character_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
