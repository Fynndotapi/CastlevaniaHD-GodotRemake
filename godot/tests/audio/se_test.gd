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
	await _levels()
	print("DONE fails=%d" % fails)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)

func near(a: float, b: float, msg: String, eps := 0.02) -> void:
	check(absf(a - b) <= eps, "%s (%.3f, want %.3f)" % [msg, a, b])

func _clear_host() -> void:
	var host := root.get_node_or_null("SePlayer")
	if host != null:
		for ch in host.get_children():
			ch.free()
	SePlayer._active.clear()

## M6/01 volume balance (AUDIO.md "Distance curves", "Instance limits", "Headroom")
func _levels() -> void:
	# camera zoom -> XACT CameraMode variable (0x82598bb8)
	check(SePlayer.mode_for_zoom(3.0, false) == 7 and SePlayer.mode_for_zoom(2.0, false) == 8 and SePlayer.mode_for_zoom(1.0, false) == 9, "zoom 3 / 2 / 1 -> Small / Normal / Big")
	check(SePlayer.mode_for_zoom(0.6, false) == 10 and SePlayer.mode_for_zoom(0.6, true) == 11, "full screen -> Huge, or All with Play All SFX")
	# 2D players: Godot's own falloff is off (levels carry the exe curves)
	var p2 := SePlayer._player_2d(Vector2.ZERO)
	check(p2.attenuation == 0.0 and p2.max_distance >= 100000.0, "2D player has no Godot falloff")
	p2.free()
	# Master bus: hard limiter for sums over full scale
	var lim := false
	for i in AudioServer.get_bus_effect_count(0):
		lim = lim or AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter
	check(lim, "Master bus has the hard limiter (default_bus_layout.tres)")
	if not FileAccess.file_exists("res://assets/audio/se.json"):
		return
	# curves (XGS RPC, y in dB)
	near(SePlayer.curve_db(1, 360.0), 0.0, "Normal 360 px = 0 dB")
	near(SePlayer.curve_db(1, 650.0), -6.0, "Normal 650 px = -6 dB")
	near(SePlayer.curve_db(1, 1125.0), -51.0, "Normal 1125 px = -51 dB (linear)")
	near(SePlayer.curve_db(4, 0.0), -4.0, "All at 0 = -4 dB")
	near(SePlayer.curve_db(0, 0.0), -0.131, "Small below its first point = -0.13 dB")
	# rpc sum: depth z per mode, inactive variables at 0
	SePlayer.listener = Vector2(1000, 1000)
	SePlayer.cam_mode = 9   # Big, z 1000: centre d = 1000 -> 0; + Small(0) -0.13 + All(0) -4
	near(SePlayer.rpc_db(Vector2(1000, 1000)), -4.131, "Big mode at the view centre")
	near(SePlayer.rpc_db(Vector2(1000 + sqrt(1650.0 * 1650.0 - 1000.0 * 1000.0), 1000)), -4.131 - 7.144, "Big mode at d 1650")
	near(SePlayer.rpc_db(Vector2(4000, 1000)), -96.0, "Big mode far away = floor")
	SePlayer.cam_mode = 8   # Normal, z 500: centre d 500 -> -2.9
	near(SePlayer.rpc_db(Vector2(1000, 1000)), -0.131 - 6.0 * 140.0 / 290.0 - 4.0, "Normal mode at the view centre")
	SePlayer.cam_mode = 11  # All: z 2000 -> -5 at the centre, never silent
	near(SePlayer.rpc_db(Vector2(1000, 1000)), -0.131 - 5.0, "All mode at the centre")
	near(SePlayer.rpc_db(Vector2(9000, 1000)), -0.131 - 8.0, "All mode far away = -8 dB")
	near(SePlayer.rpc_db(null), -4.131, "no position: every variable 0")
	SePlayer.cam_mode = 9
	var c: Dictionary = SePlayer._load()["cues"]["SE_HIT_NL"]
	near(SePlayer.level_db("SE_HIT_NL", Vector2(1000, 1000)), float(c.db) + SoundVolume.offset_db(SoundVolume.Group.SFX) - 4.131, "SE_HIT_NL level = gain + slider + curves")
	# headroom: no cue is above 0 dB at its loudest (view centre, best mode) at the default sliders
	var best := -999.0
	for m in [7, 8, 9, 10, 11]:
		SePlayer.cam_mode = m
		best = maxf(best, SePlayer.rpc_db(SePlayer.listener))
	var worst := ""
	var top := -999.0
	for k in SePlayer._load()["cues"]:
		var e: Dictionary = SePlayer._load()["cues"][k]
		var v := float(e.db) + (best if e.get("rpc", false) else 0.0)
		if v > top:
			top = v; worst = k
	check(top <= 0.0, "loudest cue <= 0 dB (%s %.2f dB)" % [worst, top])
	SePlayer.cam_mode = 9
	# cue instance limit, replace (SE_HIT_NL: 6, behaviour 4)
	_clear_host()
	for i in 8:
		SePlayer.play_cue("SE_HIT_NL", Vector2(1000, 1000))
	check(SePlayer.active_count("SE_HIT_NL") == 6, "SE_HIT_NL capped at 6 live instances (%d)" % SePlayer.active_count("SE_HIT_NL"))
	# cue limit 1 fail-to-play + category Solo Player limit 1 replace (voices)
	_clear_host()
	SePlayer.play_cue("VX_SOM_ATK1")
	var first = SePlayer._active.back().node
	SePlayer.play_cue("VX_SOM_ATK1")
	check(SePlayer.active_count("VX_SOM_ATK1") == 1 and SePlayer._live(SePlayer._active[0]) and SePlayer._active[0].node == first, "second VX_SOM_ATK1 fails, the first keeps playing")
	SePlayer.play_cue("VX_SOM_ATK2")
	check(SePlayer.active_count("VX_SOM_ATK1") == 0 and SePlayer.active_count("VX_SOM_ATK2") == 1, "VX_SOM_ATK2 replaces ATK1 (category Solo Player limit 1)")
	for i in 4:
		await process_frame
	await create_timer(0.1).timeout
	check(not is_instance_valid(first) or first.is_queued_for_deletion(), "the replaced voice faded out and was freed")
	_clear_host()
