# Headless: godot --headless --path godot -s res://tests/audio/se_test.gd
# Sound effects (docs/AUDIO.md "Sound effects in Godot"): id -> cue table, hit cue by element, streams load,
# enemy hits / player hits / merman shot queue their cue, playing headless does not crash.
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1

func _init() -> void:
	check(SePlayer.hit_cue(0) == "SE_HIT_NL", "no element -> SE_HIT_NL")
	check(SePlayer.hit_cue(0x40000009) == "SE_HIT_NL", "enemy contact flags -> SE_HIT_NL")
	check(SePlayer.hit_cue(0x20) == "SE_HIT_SLASH", "slash")
	check(SePlayer.hit_cue(0x1020) == "SE_HIT_DARK", "dark wins over slash (table order)")
	check(SePlayer.hit_cue(0x100 | 0x40) == "SE_HIT_FLAME", "fire before blunt")
	if not FileAccess.file_exists("res://assets/audio/se.json"):
		print("skip asset checks (audio not built)")
	else:
		check(SePlayer.cue(0x2a) == "SE_HIT_NL", "id 0x2a = SE_HIT_NL")
		check(SePlayer.cue(0x9b) == "SE_EN_HANGYOJIN_SHOT", "id 0x9b = merman shot")
		check(SePlayer.cue(0x9f) == "SE_EN_BAT_OUT", "id 0x9f = bat death")
		for c in ["SE_HIT_NL", "SE_HIT_SLASH", "SE_EN_ZOMBI_COME", "VX_ZONBIE_COME", "SE_EN_HANGYOJIN_SHOT"]:
			check(SePlayer.stream(c) != null, "stream " + c)
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	await process_frame
	SePlayer.played.clear()
	SePlayer.play(0x2a, Vector2(100, 100))
	SePlayer.play(0x9b)
	await process_frame
	SePlayer.play(0x2a)
	check(SePlayer.played == ["SE_HIT_NL", "SE_EN_HANGYOJIN_SHOT", "SE_HIT_NL"], "played log " + str(SePlayer.played))
	# stage teardown (main.gd _exit_tree -> SePlayer.stop_loops) cuts a loop whose owner was freed with the stage (correctness audit 2026-11-28)
	var lp := SePlayer.play_loop(0x17, Vector2.ZERO)   # SE_SW_BIBLE
	if FileAccess.file_exists("res://assets/audio/se.json"):
		check(lp != null and lp.playing, "loop handle plays")
		if lp != null and lp.stream is AudioStreamOggVorbis and lp.stream.loop:
			check(lp.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "looping SE uses stream playback (web loop point)")
	SePlayer.stop_loops()
	check(lp == null or lp.is_queued_for_deletion(), "stop_loops frees a loop left playing")
	check(SePlayer._loops.is_empty(), "stop_loops clears the list")
	# an owner freed mid-stage cuts its own loop voice (correctness audit 2026-11-28)
	var bb := BelmontBible.new()
	root.add_child(bb)
	SePlayer.stop(bb.se)   # _ready may start its own loop; plant one handle after it
	bb.se = SePlayer.play_loop(0x17, Vector2.ZERO)
	var bse = bb.se
	bb.free()
	check(bse == null or not is_instance_valid(bse) or bse.is_queued_for_deletion(), "Bible freed mid-loop leaves no loop voice")
	var gb := EnemyGergothBeam.new()
	gb._snd = SePlayer.play_loop_cue(EnemyGergothBeam.SE_FIRE, Vector2.ZERO)
	var gse = gb._snd
	root.add_child(gb)
	gb.free()
	check(gse == null or not is_instance_valid(gse) or gse.is_queued_for_deletion(), "Gergoth beam freed mid-loop leaves no loop voice")
	for i in 40:
		SePlayer.play(0x2a)
	var host := root.get_node_or_null("SePlayer")
	check(host != null and host.get_child_count() <= SePlayer.MAX_VOICES, "voice cap")
	# enemy hit queues the hit cue
	var z = load("res://enemies/zombie/enemy_zombie.gd").new()
	z.set_physics_process(false)
	root.add_child(z)
	z.max_hp = 100.0; z.hp = 100.0
	SePlayer.played.clear()
	z.receive_hit(50.0, 0x20)
	check(SePlayer.played.has("SE_HIT_SLASH"), "enemy hit by slash -> SE_HIT_SLASH " + str(SePlayer.played))
	await process_frame
	print("DONE fails=%d" % fails)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
