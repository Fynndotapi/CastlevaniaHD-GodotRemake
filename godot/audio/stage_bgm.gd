# Stage -> BGM cue (default.xex stage table, docs/AUDIO.md "Stage BGM"): res://assets/stage_bgm.json {"00_00": {bgm, boss}}.
# Loop points: res://assets/audio/bgm.json {cue: {rate, loopStart}} (samples on the OGG timeline; the OGG ends at the loop end).
class_name StageBgm
extends RefCounted

static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

# cue name for a stage id like "00_00"; boss = the boss-fight cue. "" if unknown.
static func cue(stage_id: String, boss := false) -> String:
	var e: Dictionary = _json("res://assets/stage_bgm.json").get(stage_id, {})
	return String(e.get("boss" if boss else "bgm", ""))

# cue for a sound-manager slot sel (0x82599f08): -1 stage, 0 boss, 1 extra (stage record +0x78, 00_08 BGM_3_B3; "" -> the boss cue, AUDIO.md).
static func cue_slot(stage_id: String, sel: int) -> String:
	var e: Dictionary = _json("res://assets/stage_bgm.json").get(stage_id, {})
	if sel < 0:
		return String(e.get("bgm", ""))
	if sel == 1 and String(e.get("extra", "")) != "":
		return String(e["extra"])
	return String(e.get("boss", ""))

# boss-room marker point on the stage's 512 x 400 lobby map picture = stage record u32 words 2 / 3 (stages/00_00.md step 11); Vector2.INF when absent.
static func marker(stage_id: String) -> Vector2:
	var m = _json("res://assets/stage_bgm.json").get(stage_id, {}).get("marker", null)
	if m is Array and m.size() == 2:
		return Vector2(float(m[0]), float(m[1]))
	return Vector2.INF

# looping stream for a cue, or null when the audio asset is absent (--no-audio rebuild)
static func stream(cue_name: String) -> AudioStreamOggVorbis:
	var p := "res://assets/audio/%s.ogg" % cue_name
	if cue_name == "" or not ResourceLoader.exists(p):
		return null
	var ogg := load(p) as AudioStreamOggVorbis
	var lp: Dictionary = _json("res://assets/audio/bgm.json").get(cue_name, {})
	ogg.loop = true
	ogg.loop_offset = float(lp.get("loopStart", 0)) / float(lp.get("rate", 48000))
	return ogg

# final XACT gain of a music cue in dB (cue volume + Stage_BGM / Music category chain, docs/AUDIO.md); DLC cues without a manifest entry: the category only (-3)
static func gain_db(cue_name: String) -> float:
	return float(_json("res://assets/audio/bgm.json").get(cue_name, {}).get("db", -3.0))
