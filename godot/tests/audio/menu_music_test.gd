# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot/godot --script res://tests/audio/menu_music_test.gd
# Menu music manager (docs/menus/shared-widgets.md section 9, MN-shared-12): select per page group, the same pair is not restarted, a new group fades the old cue out over
# 1.0 s then starts, stop(ms) fades out.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	th.check("BGM_002 / 003 / 004 / 007 are extracted with loop data", MenuMusic.CUES.all(func(c): return ResourceLoader.exists("res://assets/audio/%s.ogg" % c)))
	var m := MenuMusic.new()
	root.add_child(m)
	m.select(0)
	th.check_eq("main menu: BGM_002 plays", [m.playing_cue(), m.group], ["BGM_002", 0])
	var p: BgmPlayer = m._player
	m.select(0)
	th.check_eq("solo lobby: the same cue keeps playing, no restart", [m._player == p, m.playing_cue()], [true, "BGM_002"])
	m.select(1)
	th.check_eq("Online Play: BGM_002 is fading, BGM_003 waits", [m.playing_cue(), m.cue, m._pending], ["", "BGM_003", "BGM_003"])
	m.advance(0.5)
	th.check("half way through the 1.0 s fade the level is between", m._player.volume_db < -20.0 or m._player.volume_db > -80.0)
	m.advance(0.6)
	th.check_eq("after 1.0 s: BGM_003 plays on a new player", [m.playing_cue(), m._player != p], ["BGM_003", true])
	m.select(3)
	m.advance(1.1)
	th.check_eq("staff roll: BGM_007", m.playing_cue(), "BGM_007")
	m.stop(4000)
	th.check("stop: no cue is current, still fading", m.cue == "" and not m.silent())
	m.advance(2.0)
	th.check("2.0 s into the 4.0 s fade it is still sounding", not m.silent())
	m.advance(2.1)
	th.check("after 4.0 s silent", m.silent())
	MenuMusic.active = null
	MenuMusic.select_group(2)
	th.check("no manager: select does nothing", m.silent())
	m.queue_free()
	th.finish()
