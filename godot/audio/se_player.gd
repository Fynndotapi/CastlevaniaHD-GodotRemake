# Sound effects by game sound id (docs/AUDIO.md "Sound effects in Godot").
# Data: res://assets/audio/se.json {ids: {"<id>": cue}, cues: {cue: {files, db}}} + res://assets/audio/se/*.ogg (tools/se2godot.mjs).
# The game plays sounds by id through 0x82250ad8(id, x, y) / 0x82599310(id, pos) -> name slot -> XACT cue; a cue with several
# waves picks one at random (XSB variation, AUDIO.md). Missing assets (--no-audio rebuild) = silent, no error.
class_name SePlayer
extends RefCounted

# Enemy hit handler 0x82246df0 -> effect table 0x821de560 {element mask, effect type, sound id}, first match wins (ENEMY_AI.md).
const HIT_TABLE := [[0x1000, "SE_HIT_DARK"], [0x800, "SE_HIT_LIGHT"], [0x400, "SE_HIT_ELECT"], [0x200, "SE_HIT_ICE"],
	[0x100, "SE_HIT_FLAME"], [0x20, "SE_HIT_SLASH"], [0x80, "SE_HIT_SPEAR"], [0x40, "SE_HIT_NN"]]
const HIT_DEFAULT := "SE_HIT_NL"   # id 0x2a, no element bit
const MAX_VOICES := 16

# Soma voice variants: the DLL writes a variant number into the host (obj+0x320, Function_830AC380 / 830AC3D8) and the host plays the voice.
# Variant -> cue by the bank's cue names (1..6 attack ATK1..6, 7..10 hurt DAM1..4, 0xb / 0xc OUT1/2): CONFIRMED by each DLL's cue-name table (vt+0x450:
# dllSoma 0x83092b48, dllJonathan 0x83122b68; 2026-11-01, docs/characters/jonathan.md routines table).
# 0xd..0xf RECOVER / PROVOC / CONDITION (same tables); 0x1e..0x29 WAZA11..22 = Soma's bullet soul cast voices (vt+0x45c(3, soul), SomaSoulAttack.CAST_VOICE).
const VOICE_SOMA := {1: "VX_SOM_ATK1", 2: "VX_SOM_ATK2", 3: "VX_SOM_ATK3", 4: "VX_SOM_ATK4", 5: "VX_SOM_ATK5", 6: "VX_SOM_ATK6",
	7: "VX_SOM_DAM1", 8: "VX_SOM_DAM2", 9: "VX_SOM_DAM3", 10: "VX_SOM_DAM4"}
const VOICE_DEATH := ["VX_SOM_OUT1", "VX_SOM_OUT2"]
# Voice cue prefix per character key (CharacterDef.key). Alucard's DLL runs the same voice routines as Soma's (dllAlucard 0x8301d9e8 / 0x8301da40 =
# Soma 0x830ac380 / 0x830ac3d8; hurt 0x8301df78 = 0x830a8938: 7/8/9, 10, CONFIRMED), his bank VX_ALUCARD names the default costume cues VX_ALC_* (INFERRED: the
# colour banks VX_ALC1_..6_ are the costume variants).
# Jonathan: the DLL's cue-name table (vt+0x450, dllJonathan 0x83122b68, CONFIRMED) names VX_JON_ATK1..4 (5 / 6 empty), DAM1..4, OUT1/2 for variants 1..0xc.
# Charlotte: bank \data\sound\VX_CHARLOTTE (vt+0x448 0x831c1498), cue-name table vt+0x450 0x831b2bf0 (0x72 entries, CONFIRMED 2026-11-01): VX_CHA_ATK1..4 (5 / 6
# empty), DAM1..4, OUT1/2, RECOVER, PROVOC, CONDITION (characters/charlotte.md 9).
# Maria: bank \data\sound\VX_MARIA (DLC pack 12, vt+0x448 0x83491480), cue-name table vt+0x450 0x83482a08 (CONFIRMED 2026-11-01): VX_MAR_ATK1..4, DAM1..4,
# OUT1/2, RECOVER, PROVOC, CONDITION (characters/maria.md 9).
# Richter: bank \data\sound\VX_RICHTER (DLC pack 13, vt+0x448 0x83371660), cue-name table vt+0x450 0x83362ae0 (CONFIRMED 2026-11-01): VX_RIC_ATK1..4 (5 / 6 empty),
# DAM1..4, OUT1/2, RECOVER, PROVOC, CONDITION, FINISH1/2, WAZA01..14 (characters/richter.md 9).
# Julius: bank \data\sound\VX_JULIUS (DLC pack 11 = dlcpk/06, vt+0x448 0x832e1688), cue-name table vt+0x450 0x832d2b58 (CONFIRMED 2026-11-02): the Richter pattern with
# VX_JUL_ prefix plus ETC1..3 (0x46..0x48); his Omnia Vanitas Enter writes 0x48 = VX_JUL_ETC3 (characters/julius.md 9).
const VOICE_PREFIX := {"Soma": "VX_SOM_", "Alucard": "VX_ALC_", "Jonathan": "VX_JON_", "Charlotte": "VX_CHA_", "Yoko": "VX_YOK_", "Maria": "VX_MAR_", "Shanoa": "VX_SHA_", "Richter": "VX_RIC_", "Julius": "VX_JUL_"}
## Characters without a voice bank: the DLL's bank path vt+0x448 returns 0 and its cue-name table vt+0x450 is all 0 (dllFuma
## `0x83649da8` / table `0x836325f0`, 0x72 null entries; package 16 ships no VX file; characters/fuma.md 9). Every voice is silent.
const NO_VOICE := ["Fuma"]
## Characters whose DLL cue-name table is not the ATK / DAM / OUT pattern: variant -> cue, every other variant silent.
## Simon: bank \data\sound\VX_CIMON (DLC pack 15, vt+0x448 0x835b1358), table vt+0x450 0x835a2650 (0x72 entries, CONFIRMED 2026-11-01): only
## variants 6..0xb name a cue, all VX_CIM_DAM (the bank's VX_CIM_ATK is never named); 0xc (second death voice) is empty (characters/simon.md 9).
const VOICE_TABLE := {"Simon": {6: "VX_CIM_DAM", 7: "VX_CIM_DAM", 8: "VX_CIM_DAM", 9: "VX_CIM_DAM", 10: "VX_CIM_DAM", 0xb: "VX_CIM_DAM"}}
const VOICE_SUFFIX := {1: "ATK1", 2: "ATK2", 3: "ATK3", 4: "ATK4", 5: "ATK5", 6: "ATK6", 7: "DAM1", 8: "DAM2", 9: "DAM3", 10: "DAM4",
	0xd: "RECOVER", 0xe: "PROVOC", 0xf: "CONDITION", 0x10: "FINISH1", 0x11: "FINISH2", 0x1e: "WAZA11", 0x1f: "WAZA12", 0x20: "WAZA13", 0x21: "WAZA14", 0x22: "WAZA15",
	0x23: "WAZA16", 0x24: "WAZA17", 0x25: "WAZA18", 0x26: "WAZA19", 0x27: "WAZA20", 0x28: "WAZA21", 0x29: "WAZA22", 0x2a: "WAZA23", 0x2b: "WAZA24", 0x2c: "WAZA25", 0x2d: "WAZA26", 0x2e: "WAZA27", 0x2f: "WAZA28", 0x30: "WAZA29", 0x31: "WAZA30", 0x32: "WAZA31", 0x33: "WAZA32", 0x34: "WAZA33", 0x3c: "WAZA41", 0x46: "ETC1", 0x47: "ETC2", 0x48: "ETC3", 0x49: "ETC4", 0x4a: "ETC5", 0x4b: "ETC6", 0x50: "WARP1", 0x51: "WARP2"}

static var _data: Dictionary = {}
static var _host: Node = null
static var played: Array = []      # last cues started (tests / debug), newest last
static var enabled := true
static var _loops: Array = []   # looping players handed out by play_loop_cue (stop_loops cuts the ones still alive)

static func _load() -> Dictionary:
	if _data.is_empty():
		var p := "res://assets/audio/se.json"
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary:
				_data = d
		if _data.is_empty():
			_data = {"ids": {}, "cues": {}}
	return _data

static func cue(id: int) -> String:
	return String(_load()["ids"].get(str(id), ""))

static func hit_cue(flags: int) -> String:
	for e in HIT_TABLE:
		if flags & int(e[0]):
			return e[1]
	return HIT_DEFAULT

# Hurt voice variant (0x830a8938): hit type 1..4 -> random 7/8/9, 5..10 -> 10, others none (0).
static func hurt_variant(hit_type: int) -> int:
	if hit_type >= 1 and hit_type <= 4:
		return 7 + randi() % 3
	return 10 if hit_type >= 5 and hit_type <= 10 else 0

# Plays a voice by variant number (VOICE_SUFFIX under the character's prefix) or by cue name; 0 / unmapped = silent.
# who: the Player (its def.key picks the bank; null = Soma).
static func voice(variant, pos = null, who = null) -> void:
	var c: String = variant if variant is String else voice_cue(int(variant), who)
	play_cue(c, pos)

## CharacterDef.key of a def (test stubs may pass a Dictionary).
static func _key(d) -> String:
	return String(d.get("key", "Soma")) if d is Dictionary else String(d.key)

static func voice_prefix(who) -> String:
	var d = who.get("def") if who != null else null
	return VOICE_PREFIX.get(_key(d) if d != null else "Soma", "VX_SOM_")

static func voice_cue(variant: int, who = null) -> String:
	var d = who.get("def") if who != null else null
	if d != null and VOICE_TABLE.has(_key(d)):
		return VOICE_TABLE[_key(d)].get(variant, "")
	if not VOICE_SUFFIX.has(variant):
		return ""
	if d != null and _key(d) in NO_VOICE:
		return ""
	return voice_prefix(who) + VOICE_SUFFIX[variant]

# Art voices: the DLL art Enters write a variant from their own slot vt+0x45c (Richter Tackle 0x1e, Jonathan Uppercut 0x23 / Danger Knee 0x24 / Guard 0x25, Julius 0x48); VOICE_SUFFIX maps the variant (docs/attacks/art/*.md).
static func death_cue(who = null) -> String:
	var d = who.get("def") if who != null else null
	if d != null and _key(d) in NO_VOICE:
		return ""
	var v := 1 + randi() % 2
	if d != null and VOICE_TABLE.has(_key(d)):
		return VOICE_TABLE[_key(d)].get(0xa + v, "")
	return voice_prefix(who) + "OUT" + str(v)

# one random variation of a cue (null when absent)
static func stream(cue_name: String) -> AudioStream:
	var c: Dictionary = _load()["cues"].get(cue_name, {})
	var files: Array = c.get("files", [])
	if files.is_empty():
		return null
	var p := "res://assets/audio/se/%s" % files[randi() % files.size()]
	return load(p) as AudioStream if ResourceLoader.exists(p) else null

static func play(id: int, pos = null) -> void:
	play_cue(cue(id), pos)

# pos: Vector2 world position (positional 2D player) or null (non-positional)
static func play_cue(cue_name: String, pos = null) -> void:
	if cue_name == "":
		return
	played.append(cue_name)
	if played.size() > 64:
		played.pop_front()
	if not enabled:
		return
	var s := stream(cue_name)
	var host := _get_host()
	if s == null or host == null or host.get_child_count() >= MAX_VOICES:
		return
	var c: Dictionary = _load()["cues"][cue_name]
	var db := float(c.get("db", 0.0)) + SoundVolume.offset_db(SoundVolume.Group.VOICE if c.get("voice", false) else SoundVolume.Group.SFX)   # Sound Settings
	var pl: Node
	if pos is Vector2:
		var p2 := AudioStreamPlayer2D.new()
		p2.position = pos
		p2.max_distance = 4000.0
		p2.stream = s
		p2.volume_db = db
		pl = p2
	else:
		var p1 := AudioStreamPlayer.new()
		p1.stream = s
		p1.volume_db = db
		pl = p1
	host.add_child(pl)
	pl.finished.connect(pl.queue_free)
	pl.play()

# Looping play (x1dr00.md fix list pass 7 item 1: SE_GM_HIBASIRA_FIRE, SE_SW_BIBLE, the other looping cues): returns the player (the handle) or null.
# The wave's loop point comes from se.json cue.loops [[rate, oggLoopStart]] per wave (tools/se2godot.mjs): ogg.loop = true, loop_offset = oggLoopStart / rate.
# A cue without a loop point still plays through once (the handle is returned, no loop).
static func play_loop(id: int, pos = null) -> AudioStreamPlayer2D:
	return play_loop_cue(cue(id), pos)

static func play_loop_cue(cue_name: String, pos = null) -> AudioStreamPlayer2D:
	if cue_name == "":
		return null
	played.append(cue_name)
	if played.size() > 64:
		played.pop_front()
	var c: Dictionary = _load()["cues"].get(cue_name, {})
	var files: Array = c.get("files", [])
	if not enabled or files.is_empty():
		return null
	var host := _get_host()
	if host == null or host.get_child_count() >= MAX_VOICES:
		return null
	var i := randi() % files.size()
	var p := "res://assets/audio/se/%s" % files[i]
	var s := load(p) as AudioStream if ResourceLoader.exists(p) else null
	if s == null:
		return null
	var loops: Array = c.get("loops", [])
	if i < loops.size() and s is AudioStreamOggVorbis:
		s = (s as AudioStreamOggVorbis).duplicate()
		s.loop = true
		s.loop_offset = float(loops[i][1]) / float(loops[i][0])
	var p2 := AudioStreamPlayer2D.new()
	p2.position = pos if pos is Vector2 else Vector2.ZERO
	p2.max_distance = 4000.0
	p2.stream = s
	if s is AudioStreamOggVorbis and (s as AudioStreamOggVorbis).loop:
		p2.playback_type = AudioServer.PLAYBACK_TYPE_STREAM   # web "Sample" playback ignores loop_offset (BgmPlayer.create)
	p2.volume_db = float(c.get("db", 0.0)) + SoundVolume.offset_db(SoundVolume.Group.VOICE if c.get("voice", false) else SoundVolume.Group.SFX)
	host.add_child(p2)
	p2.play()
	_loops = _loops.filter(func(h) -> bool: return is_instance_valid(h))
	_loops.append(p2)
	return p2

## Stage teardown (main.gd): cut every looping SE still playing. The players live under the root host, so an owner freed with its stage
## (Bible, Gergoth beam, boulder: no _exit_tree stop) would leave its loop playing on the title and holding one of the MAX_VOICES slots.
static func stop_loops() -> void:
	for h in _loops:
		stop(h)
	_loops.clear()

static func stop(handle) -> void:
	if handle != null and is_instance_valid(handle):
		handle.stop()
		handle.queue_free()

static func _get_host() -> Node:
	if is_instance_valid(_host):
		return _host if _host.is_inside_tree() else null   # deferred add pending (first frame)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_host = Node2D.new()
	_host.name = "SePlayer"
	tree.root.add_child.call_deferred(_host)
	return null
