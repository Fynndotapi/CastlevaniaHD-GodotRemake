# Headless test: godot --headless --path godot --script res://tests/net/player_sound_sync_test.gd
# Player sounds online (M5/34): a cue the owner's console plays (Player.se / SePlayer.voice) is played once on the other console at the owner's copy; the
# copy's own sound_made never fires (no echo) and the owner does not play it twice. Both consoles share this process, so SePlayer.played (the cue log) counts both.
extends SceneTree
var th := TestHarness.new(self)
var port := 25011
func plays(cue: String) -> int:
	return SePlayer.played.count(cue)

func _init() -> void:
	await th.setup()
	var t := [th.net_node("H"), th.net_node("C")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 2, "hard": false, "chapter": 2}, port)
	t[1].char_id = 2
	t[1].join_lobby("127.0.0.1", port)
	await th.wait_until(func(): return t[0].roster.size() == 2 and t[1].in_team)
	t[0].finalize()
	await th.wait_until(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await th.wait_until(func(): return t[0].all_ready())
	t[0].try_start()
	await th.wait_until(func(): return t.all(func(x): return x.started))
	var ld := []
	for n in t:
		var specs := []
		for r in n.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
		seed(n.start_seed)
		var l := StageLoader.new()
		l.build(n.get_parent(), "00_01", specs, n.local_slot)
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	var own: Player = ld[0].players[0]
	var copy: Player = ld[1].players[0]
	var echoes := [0]
	SePlayer.played.clear()
	copy.sound_made.connect(func(_c, _o): echoes[0] += 1)
	var cue := SePlayer.cue(0)
	th.check("cue id 0 has a name", cue != "", cue)
	var base := plays(cue)
	own.se(0)
	th.check("the owner plays it at once", plays(cue) == base + 1)
	th.check("the other console plays it once more (at the copy)", await th.wait_for(func(): return plays(cue) == base + 2, 120))
	await th.wait_seconds(0.3)
	th.check("no echo and no third play", plays(cue) == base + 2 and echoes[0] == 0, str(plays(cue) - base))
	# a shot (a node under the level, no owner reference) plays at the shot and the other console plays it at the copy + the same offset
	var shot := Node2D.new()
	own.get_parent().add_child(shot)
	shot.position = own.position + Vector2(40, 0)
	var scue := SePlayer.cue(0x1d)
	var sb := plays(scue)
	Player.attack_se(shot, 0x1d, shot.position)
	th.check("the shot cue plays on the owner once at once", plays(scue) == sb + 1)
	th.check("and once at the other console", await th.wait_for(func(): return plays(scue) == sb + 2, 120))
	# a spell object inside the player resolves the player through its ancestry
	var spell := Node2D.new()
	own.add_child(spell)
	var spb := plays(scue)
	Player.attack_se(spell, 0x1d)
	th.check("a spell cue reaches the other console too", await th.wait_for(func(): return plays(scue) == spb + 2, 120))
	# a loop starts on the other console at the copy and stops there when the owner stops it
	var lb := plays(scue)
	var h := Player.attack_loop(shot, 0x1d, shot.position)
	th.check("the loop plays on the owner once at once", plays(scue) == lb + 1)
	th.check("and starts on the other console", await th.wait_for(func(): return plays(scue) == lb + 2 and t[1]._loops.size() == 1, 120))
	Player.attack_loop_stop(h)
	th.check("the loop stops there when the owner stops it", await th.wait_for(func(): return t[1]._loops.is_empty(), 120))
	Player.attack_loop_stop(h)
	th.check("a second stop is silent", t[1]._loops.is_empty())
	th.check("no echo from the shots", echoes[0] == 0)
	# a client's voice goes through the host to the host console's copy
	var cown: Player = ld[1].players[1]
	var vcue := SePlayer.voice_cue(7, cown)
	var vb := plays(vcue)
	SePlayer.voice(7, cown.position, cown)
	th.check("the client's voice reaches the host's copy (owner + one)", await th.wait_for(func(): return plays(vcue) == vb + 2, 120), str(plays(vcue) - vb))
	# a client's loop reaches the host and ends there when that player leaves
	var ch := Player.attack_loop(cown, 0x1d, cown.position)
	th.check("the client's loop starts on the host", await th.wait_for(func(): return t[0]._loops.size() == 1, 120))
	t[0]._on_peer_left(int(t[0].roster[1][0]))
	th.check("the loop is stopped when its owner leaves", t[0]._loops.is_empty())
	SePlayer.stop(ch)
	# a Charlotte static spawner announces its cue through the owner it is given
	var seed_cue := SePlayer.cue(CharlotteDemonseed.SE_SPAWN)
	var seb := plays(seed_cue)
	CharlotteDemonseed.make_cast(1, 1.0, own.position, 0, null, own)
	th.check("the Demonseed spawn cue reaches the other console", await th.wait_for(func(): return plays(seed_cue) == seb + 2, 120), str(plays(seed_cue) - seb))
	for n in t:
		n.shutdown()
	th.finish()
