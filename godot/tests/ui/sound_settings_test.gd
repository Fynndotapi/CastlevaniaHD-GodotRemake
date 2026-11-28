# Sound Settings page 0x15 (docs/menus/sound-settings.md): rows, volume steps and wrap, Play All SFX, Defaults, live bus level, Done / save.
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got == want:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  got ", got, " want ", want)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
	var s := SoundSettings.create(SaveData.current())
	root.add_child(s)
	await process_frame
	_eq("rows", s.list.rows.map(func(r): return r.text), ["Music", "SFX", "Voices", "Play All SFX", "Music Settings", "Defaults", "Done"])
	_eq("Music Settings not usable (jukebox not built): grey, skipped", s.list.is_enabled(4), false)
	_eq("defaults 100 / 100 / 100, Play All SFX off", [s.volume(0), s.volume(1), s.volume(2), s.play_all()], [100, 100, 100, false])
	var y4 := s.list.position.y + s.list.row_y(4) + s.list.row_h * 0.5 + 0.35 * 32
	var y6 := s.list.position.y + s.list.row_y(6) + s.list.row_h * 0.5 + 0.35 * 32
	_eq("row bottoms 507 / 1014 x 2/3", [snappedf(y4, 0.01), snappedf(y6, 0.01)], [338.0, 676.0])
	s.list.index = 0
	s.step(-1)
	_eq("left: Music 99, the bus follows (-0.087 dB)", [s.volume(0), roundi(SoundVolume.offset_db(0) * 1000.0)], [99, -87])
	s.step(1)
	s.step(1, false)
	_eq("held right at 100 stops", s.volume(0), 100)
	s.step(1, true)
	_eq("fresh right at 100 wraps to 0 (silent)", [s.volume(0), SoundVolume.offset_db(0)], [0, SoundVolume.SILENT_DB])
	s.step(-1, true)
	_eq("fresh left at 0 wraps to 100", s.volume(0), 100)
	s.list.index = 3
	s.step(1)
	_eq("Play All SFX flips on", s.play_all(), true)
	s.list.index = 2
	s.step(-1)
	s.defaults()
	_eq("Defaults: 100s, Play All SFX off", [s.volume(2), s.play_all()], [100, false])
	_eq("nothing changed after Defaults", s.changed(), false)
	s.list.index = 1
	s.step(-1)
	var got := []
	s.closed.connect(func(c): got.append(c))
	await s._leave()
	_eq("Done after a change: closed(true) (no save before boot)", got, [true])
	s.queue_free()
	await process_frame
	print("sound_settings_test: ", "OK" if fails == 0 else "%d FAIL(S)" % fails)
	quit(fails)
