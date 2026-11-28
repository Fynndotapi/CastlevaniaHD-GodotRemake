# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_sounds_test.gd
# Roadmap M2/07 J7: Jonathan's sounds (docs/JONATHAN.md 5, AUDIO.md "Jonathan sounds"): the SE ids of the arts map to cues, the voice cues exist in the
# exported VX_JONATHAN bank, the art Enter plays its SE id, the hurt voice uses the DLL table's VX_JON_DAM cues.
extends SceneTree
const FLOOR := 480
var fails := 0

func _init() -> void:
	if not FileAccess.file_exists("res://assets/audio/se.json"):
		print("skip (audio not built)")
		quit(0)
		return
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	_eq("art SE ids: Danger Knee 1, Uppercut 2, Forward Roll 5, Sonic Strike 0x20 -> cues", [SePlayer.cue(1), SePlayer.cue(2), SePlayer.cue(5), SePlayer.cue(0x20)],
		["SE_PL_JUMP2", "SE_PL_JUMP_KICK", "SE_PL_SLIDE2", "SE_PL_MARIA_RECALL"])
	var who := Player.new()
	who.def = load("res://characters/jonathan/jonathan.tres")
	_eq("attack voices VX_JON_ATK1..4 exist", [1, 2, 3, 4].map(func(v): return SePlayer.stream(SePlayer.voice_cue(v, who)) != null), [true, true, true, true])
	_eq("attack variant 1 -> VX_JON_ATK1", SePlayer.voice_cue(1, who), "VX_JON_ATK1")
	# the DLL cue-name table (vt+0x450, 0x83122b68) names VX_JON_DAM1..4 for 7..10; the cue plays the wave file VX_JON2_DAM1.ogg
	_eq("hurt variants use VX_JON_DAM (DLL cue table)", [SePlayer.voice_cue(7, who), SePlayer.voice_cue(10, who)], ["VX_JON_DAM1", "VX_JON_DAM4"])
	_eq("hurt voices exist", [7, 8, 9, 10].map(func(v): return SePlayer.stream(SePlayer.voice_cue(v, who)) != null), [true, true, true, true])
	_eq("death variants 0xb / 0xc = VX_JON_OUT1 / 2", SePlayer.death_cue(who).begins_with("VX_JON_OUT"), true)
	_eq("death voices exist", [SePlayer.stream("VX_JON_OUT1") != null, SePlayer.stream("VX_JON_OUT2") != null], [true, true])
	_eq("Soma and Alucard unchanged", [SePlayer.voice_cue(7, null), SePlayer.voice_cue(1, null)], ["VX_SOM_DAM1", "VX_SOM_ATK1"])
	# --- the art Enter plays its SE id (no voice)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := who
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	root.add_child(p)
	var save := SaveData.new()
	save.acquire(BelmontArts.ITEM_BASE + 8, 1)
	var guard := BelmontGuard.new()
	p.add_child(guard)
	guard.setup(p, p.def)
	var arts := BelmontArts.new()
	p.add_child(arts)
	arts.setup_arts(p, JonathanArts.table(), save, guard)
	await physics_frame
	await physics_frame
	SePlayer.played.clear()
	for w in [2, 2 | 8, 8, 8 | 1, 1, 2, 2 | 0x40]:
		arts.script_keys = w
		await physics_frame
	_eq("Forward Roll Enter plays SE_PL_SLIDE2 and no WAZA voice (placeholder map removed)", [arts.running >= 0, "SE_PL_SLIDE2" in SePlayer.played, "VX_JON_WAZA09" in SePlayer.played], [true, true, false])
	print("jonathan_sounds_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("ok   ", name)
