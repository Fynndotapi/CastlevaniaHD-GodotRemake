# Stage music with the boss switch (docs/AUDIO.md "Boss BGM switch").
# Sound manager 0x8291d9d0: stage load 0x82599e00 stores cue slots +0x28 stage, +0x2c boss, +0x30 extra (= boss if unset).
# 0x82599f08(sel) switches to slot sel (-1 stage, 0 boss, 1 extra) when music is playing; same cue = no restart; else the
# current cue is stopped (message 0xd = an INSTANT cut: one 16 ms audio tick, duration 1 / 16 = 0, docs/AUDIO.md "Stop message 0xd", CONFIRMED 2026-11-16) and the new one started (CONFIRMED).
# The boss calls it itself once at its fight start (Gergoth 0x8229ce08, flag +0x101c8: when woken by a hit, vt+0x84,
# or by its wake path); enemies signal that with `boss_fight_started` (connect via watch()).
class_name BgmPlayer extends AudioStreamPlayer
var stage_id := ""
var slot := -2            # -2 none, -1 stage, 0 boss
var cue_name := ""
static var muted := false   # debug menu (F4, M): music off; survives stage reloads

static func create(p_stage_id: String) -> BgmPlayer:
	var b := BgmPlayer.new()
	b.name = "Bgm"
	b.stage_id = p_stage_id
	b.add_to_group("bgm")
	# Stream playback, never the web default "Sample": Godot's web sample player ignores loop_offset (its "ended" handler starts the
	# buffer again at 0), so every loop replayed the intro (docs/AUDIO.md "Web playback"). Desktop already plays as a stream.
	b.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	b.volume_db = b._level()
	return b

static func set_muted(tree: SceneTree, v: bool) -> void:
	muted = v
	for b in tree.get_nodes_in_group("bgm"):
		b.volume_db = b._level()

func play_slot(sel: int) -> void:
	var c := StageBgm.cue_slot(stage_id, sel)
	slot = sel
	if c == cue_name and (playing or c == ""):
		return
	cue_name = c
	stop()
	stream = StageBgm.stream(c)   # null after a --no-audio rebuild: silent
	volume_db = _level()
	autoplay = stream != null
	if stream != null and is_inside_tree():
		play()

# a cue by name outside a stage (title scene BGM_001, looped)
func play_named(c: String) -> void:
	slot = -2
	cue_name = c
	stop()
	stream = StageBgm.stream(c)
	volume_db = _level()
	autoplay = stream != null
	if stream != null and is_inside_tree():
		play()

func play_stage() -> void:
	play_slot(-1)

func extra_start() -> void:   # 0x82599f08(1): the stage record's third cue (Dracula form 2 morph, 00_08 BGM_3_B3)
	play_slot(1)

func boss_start() -> void:
	play_slot(0)

# Boss death (sound manager [0x8291d9d0]+0x24 = 1, set by Menace 0x822a6320 / the Puppet Master): the music update 0x82599468 state 5 sends the
# current cue stop message 0xd = an instant cut (CONFIRMED 2026-11-16, no fade) and stays silent. Bosses signal it with boss_music_stop.
func stop_music() -> void:
	slot = -2
	cue_name = ""
	stop()
	volume_db = _level()

# connect every node with a `boss_fight_started` signal (boss classes) to the switch
func watch(nodes: Array) -> void:
	for n in nodes:
		if is_instance_valid(n) and n.has_signal("boss_fight_started") and not n.is_connected("boss_fight_started", boss_start):
			n.connect("boss_fight_started", boss_start)
		if is_instance_valid(n) and n.has_signal("boss_music_extra") and not n.is_connected("boss_music_extra", extra_start):
			n.connect("boss_music_extra", extra_start)
		if is_instance_valid(n) and n.has_signal("boss_music_stop") and not n.is_connected("boss_music_stop", stop_music):
			n.connect("boss_music_stop", stop_music)

# the cue's XACT gain (cue volume + category chain, StageBgm.gain_db); -80 while muted
func _level() -> float:
	return -80.0 if muted else StageBgm.gain_db(cue_name) + SoundVolume.offset_db(SoundVolume.Group.MUSIC)   # + Sound Settings Music
