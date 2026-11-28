# Headless test: godot --headless --path godot --script res://tests/characters/soma_sounds_test.gd   (roadmap M1/21 + Soma sounds)
# Recording stub = SePlayer.played. Soma triggers -> cues (docs/AUDIO.md "Soma sounds").
extends SceneTree
const FLOOR := 480
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _init() -> void:
	SePlayer.enabled = false
	create_timer(60.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog"); quit(2))
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	var a := SomaAttack.new()
	p.add_child(a)
	a.setup_default(p, null)
	p.attack = a
	a.voice_chance = 1.0
	await _frames(3)
	SePlayer.played.clear()
	_check("attack accepted", a.request())
	_check("swing plays the weapon sound (Axe rec+0x2e = 31 SE_PL_ATK_AXE)", SePlayer.played.has("SE_PL_ATK_AXE"), str(SePlayer.played))
	var voiced := false
	for c in SePlayer.played:
		if str(c).begins_with("VX_SOM_ATK"): voiced = true
	_check("attack voice VX_SOM_ATK<n> with the roll forced to 100 %", voiced, str(SePlayer.played))
	await _frames(100)

	SePlayer.played.clear()
	p.script_in = Vector3(0, 1, 0)
	await _frames(2)
	p.script_in = Vector3.ZERO
	_check("jump: SE_PL_JUMP1", SePlayer.played.has("SE_PL_JUMP1"), str(SePlayer.played))
	await _frames(15)
	SePlayer.played.clear()
	p.script_in = Vector3.ZERO
	await _frames(1)
	p.script_in = Vector3(0, 1, 0)
	await _frames(2)
	p.script_in = Vector3.ZERO
	_check("double jump: SE_PL_JUMP2", SePlayer.played.has("SE_PL_JUMP2"), str(SePlayer.played))
	for i in 200:
		await physics_frame
		if p.on_ground: break
	_check("landing: SE_PL_LANDING", SePlayer.played.has("SE_PL_LANDING"), str(SePlayer.played))
	await _frames(60)

	# hurt: hit sound + voice DAM1..4
	var d := PlayerDamage.new()
	root.add_child(d)
	d.setup(p, null)
	SePlayer.played.clear()
	_check("hit taken", d.take_hit(10.0, p.position.x + 50.0, false, 0x20, true))
	var dam := false
	for c in SePlayer.played:
		if str(c).begins_with("VX_SOM_DAM"): dam = true
	_check("hurt: SE_HIT_SLASH + VX_SOM_DAM<n>", SePlayer.played.has("SE_HIT_SLASH") and dam, str(SePlayer.played))
	_check("hurt variants: type 1 -> 7..9, type 5 -> 10, type 0 -> none", SePlayer.hurt_variant(1) >= 7 and SePlayer.hurt_variant(1) <= 9 and SePlayer.hurt_variant(5) == 10 and SePlayer.hurt_variant(0) == 0)
	_check("voice cues exist in se.json", SePlayer.stream("VX_SOM_ATK1") != null and SePlayer.stream("VX_SOM_DAM4") != null and SePlayer.stream("VX_SOM_OUT1") != null)
	# Alucard voice bank (AUDIO.md "Alucard sounds"): same variants, VX_ALC_ prefix
	var ad := CharacterDef.new()
	ad.key = "Alucard"
	var who := {"def": ad}
	_check("Alucard voice cues: variant 3 -> VX_ALC_ATK3, 8 -> VX_ALC_DAM2, Soma default unchanged", SePlayer.voice_cue(3, who) == "VX_ALC_ATK3" and SePlayer.voice_cue(8, who) == "VX_ALC_DAM2" and SePlayer.voice_cue(3) == "VX_SOM_ATK3" and SePlayer.voice_cue(0, who) == "")
	_check("Alucard voice assets exist", SePlayer.stream("VX_ALC_ATK1") != null and SePlayer.stream("VX_ALC_DAM4") != null and SePlayer.stream("VX_ALC_OUT2") != null and SePlayer.death_cue(who).begins_with("VX_ALC_OUT"))
	_check("Mist sound id 7 = SE_PL_CHANGE", SePlayer.cue(7) == "SE_PL_CHANGE")
	print("DONE fails=", fails)
	quit(1 if fails else 0)
