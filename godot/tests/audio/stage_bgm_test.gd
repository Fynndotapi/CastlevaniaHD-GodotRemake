# Headless: godot --headless --path godot -s res://tests/audio/stage_bgm_test.gd
# Stage -> BGM cue per the exe stage table (docs/AUDIO.md): stage00_00 plays BGM_1_1 (NOT BGM_001), boss cue BGM_1_B1.
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1
func _init() -> void:
	var want := {"00_00": ["BGM_1_1", "BGM_1_B1"], "00_01": ["BGM_1_2", "BGM_1_B1"], "00_02": ["BGM_1_3", "BGM_1_B2"],
		"00_05": ["BGM_2_3", "BGM_2_B2"], "00_07": ["BGM_3_2", "BGM_3_B1"], "00_08": ["BGM_3_3", "BGM_3_B2"]}
	for k in want:
		check(StageBgm.cue(k) == want[k][0], "%s bgm cue %s" % [k, want[k][0]])
		check(StageBgm.cue(k, true) == want[k][1], "%s boss cue %s" % [k, want[k][1]])
	var s := StageBgm.stream("BGM_1_1")
	if s == null:
		print("skip stream checks (audio not built)")
	else:
		check(s.loop and absf(s.loop_offset - 895744.0 / 47999.0) < 0.001, "BGM_1_1 loops from 895744 samples (%.3f s)" % s.loop_offset)
	process_frame.connect(_boss, CONNECT_ONE_SHOT)

func _boss() -> void:
	# boss switch (0x82599f08): a boss's fight-start signal switches to the boss cue once; same cue = no restart
	var b := BgmPlayer.create("00_00")
	root.add_child(b)
	# web: sample playback ignores loop_offset and restarts the track at 0 on every loop, so the music must be a stream
	check(b.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "music uses stream playback (web loop point)")
	b.play_stage()
	check(b.cue_name == "BGM_1_1" and b.slot == -1, "starts on the stage cue")
	var boss := Node.new()
	boss.add_user_signal("boss_fight_started")
	b.watch([boss, null])
	boss.emit_signal("boss_fight_started")
	check(b.cue_name == "BGM_1_B1" and b.slot == 0, "boss fight start -> BGM_1_B1")
	if b.stream != null:
		check(b.playing, "boss cue playing")
		var pos := b.get_playback_position()
		boss.emit_signal("boss_fight_started")
		check(b.playing and b.get_playback_position() >= pos, "second start does not restart")
	# message 0xd = an instant cut (docs/AUDIO.md "Stop message 0xd"): a boss-death stop is silent at once (no 1 s fade), a switch has no overlap
	var stopper := Node.new()
	stopper.add_user_signal("boss_music_stop")
	b.watch([stopper])
	b.volume_db = 0.0
	stopper.emit_signal("boss_music_stop")
	check(not b.playing and b.slot == -2 and b.cue_name == "", "stop_music: silent at once, state cleared")
	check(b.volume_db == StageBgm.gain_db(""), "stop_music: no fade left running (volume restored at once)")
	b.play_stage()
	var first := b.stream
	b.boss_start()
	check(b.cue_name == "BGM_1_B1" and (b.stream == null or b.stream != first) and (b.stream == null or b.playing), "a cue switch replaces the stream with no overlap (one player)")
	b.queue_free()
	print("DONE fails=%d" % fails)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
