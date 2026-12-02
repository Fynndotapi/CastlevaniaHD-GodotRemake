# Headless test: godot --headless --path godot --script res://tests/characters/soma_char_test.gd
# Soma character checklist (docs/characters/soma.md "Routines table" .. "Body ..."): base record (player_default.def 0x04), DLL rect vt+0x290 -4,-40,4,-1
# (low -4,-16,4,-1) from the feet, his anim table 0x830922e0 (double jump 0x20 = OPD 10, back-dash 0x2a = OPD 21, slide 0x17 = OPD 22 with SE 4, dive kick
# 0x2d / 0x2e = OPD 40 / 39 and its voice vt+0x47c = 3), look up 0x21 (anim 6 = OPD 25, PROVOC), hurt 0x1a / 0x1b (hit types 3 / 4 in motion mode 1:
# anim 0x37 = OPD 31, low box), death 0x46 = OPD 35, voices from the DLL cue table 0x83092b48, bullet soul cast voice vt+0x45c(3, soul) and no SE.
# Movement values: landing_test / air_states_test; souls: soma_souls_test, soul_fire_ch1_test. Prints PASS/FAIL per check.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 480
var p: Player

func _init() -> void:
	GameInput.setup()
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 80; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	var kit := CharacterRegistry.kit(1)
	var def: CharacterDef = kit.player_def()
	p = Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	await physics_frame
	await physics_frame
	# --- step 2: player_default.def record 0x04
	th.check_near("record: char id 1, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 1300100.0, 0)
	th.check_near("record: STR INT CON MND LCK 5 each", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 55555.0, 0)
	th.check_near("slot bits 0x7fff (all 15)", def.slot_bits, 0x7fff, 0)
	var gear: Dictionary = ItemCatalog.START_EQUIPMENT["Soma"]
	th.check_near("start gear Axe 56 x2 / Tailcoat 753 / Skeleton 1674, RB empty", 1.0 if gear == {0: 56, 1: 56, 3: 753, 8: 1674} else 0.0, 1.0, 0)
	# --- steps 3 / 8: DLL rect from the feet
	th.check_near("body box -4,-40,4,-1", 1.0 if def.body_box == Rect2(-4, -40, 8, 39) else 0.0, 1.0, 0)
	th.check_near("low box -4,-16,4,-1", 1.0 if def.low_box == Rect2(-4, -16, 8, 15) else 0.0, 1.0, 0)
	th.check_near("sprite origin at the feet (vt+0x25c writes 1.0)", def.sprite_origin.y, 0.0, 0)
	var idle := String(p.spr.animation)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var img := p.spr.sprite_frames.get_frame_texture(idle, 0).get_image()
	var low := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				low = y
	print("idle ", idle, " offset ", io, " lowest opaque row ", low)
	th.check_near("idle frame's lowest opaque row at the box bottom (feet - 1)", io.y + low, -1.0, 1)
	th.check_near("standing: body box", 1.0 if p._posture_box() == def.body_box else 0.0, 1.0, 0)
	# --- anim table 0x830922e0
	th.check_near("idle 2 -> OPD 0, walk 0xc -> OPD 1, turn 0x11 -> OPD 3", def.opd_of(2) * 10000 + def.opd_of(0xc) * 100 + def.opd_of(0x11), 103.0, 0)
	th.check_near("walk start 9 / stop 0xd / landing walk 0xb -> OPD 2 / 4 / 98", def.opd_of(9) * 10000 + def.opd_of(0xd) * 1000 + def.opd_of(0xb), 24098.0, 0)
	th.check_near("crouch 0x14 / 0x15 / 0x16 -> OPD 6 / 5 / 7", def.opd_of(0x14) * 100 + def.opd_of(0x15) * 10 + def.opd_of(0x16), 657.0, 0)
	th.check_near("slide 0x17 / 0x18 -> OPD 22 / 23", def.opd_of(0x17) * 100 + def.opd_of(0x18), 2223.0, 0)
	th.check_near("RB hold 0xe9 / 0xea -> OPD 85 / 86, co-op 0xec / 0xed / 0xee -> 101 / 102 / 103", 1.0 if [def.opd_of(0xe9), def.opd_of(0xea), def.opd_of(0xec), def.opd_of(0xed), def.opd_of(0xee)] == [85, 86, 101, 102, 103] else 0.0, 1.0, 0)
	# --- step 4: dive kick allowed, its voice
	th.check_near("dive kick allowed (vt+0x258 = 1)", 1.0 if def.dive_kick else 0.0, 1.0, 0)
	th.check_near("dive kick anims 0x2d / 0x2e -> OPD 40 / 39", def.opd_of(0x2d) * 100 + def.opd_of(0x2e), 4039, 0)
	th.check_near("dive kick Enter voice vt+0x47c = 3", def.dive_kick_voice, 3, 0)
	th.check_near("slide SE 4 (vt+0x248 = 0)", 0.0 if def.slide_se2 else 1.0, 1.0, 0)
	# --- steps 3 / 4: shared movement
	p.script_in = Vector3(0, 1, 0); await physics_frame
	for i in 10: await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame
	th.check_near("double jump anim 0x20 -> OPD 10", 1.0 if p.air_jump_used and p.spr.animation == "a%03d" % def.opd_of(0x20) and def.opd_of(0x20) == 10 else 0.0, 1.0, 0)
	th.check_near("double jump vy -203 (held)", p.vel.y, -203.0 + 580.0 / 60.0, 0.5)
	var f := 0
	while not p.on_ground and f < 300:
		await physics_frame; f += 1
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	SePlayer.played.clear()
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	th.check_near("slide entry 270 px/s", p.slide_vx, 270.0 * p.facing, 0.01)
	th.check_near("slide SE_PL_SLIDE1", 1.0 if "SE_PL_SLIDE1" in SePlayer.played and not "SE_PL_SLIDE2" in SePlayer.played else 0.0, 1.0, 0)
	var slid := true
	for i in 30:
		slid = slid and (p.slide_t < 0.0 or p.spr.animation == "a022")
		await physics_frame
	th.check_near("slide plays OPD 22 `sura` on the flat (0x18 = OPD 23 on a steep down slope: not built)", 1.0 if slid else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	p.script_dash = true; await physics_frame
	th.check_near("back-dash anim 0x2a -> OPD 21", 1.0 if p.spr.animation == "a021" else 0.0, 1.0, 0)
	p.script_dash = false
	for i in 40: await physics_frame
	# --- look up 0x21: anim 6 = OPD 25 `ue`, PROVOC at 1.5 s
	SePlayer.played.clear()
	p.script_up = true
	var looked := false
	for i in 120:
		await physics_frame
		looked = looked or p.spr.animation == "a025"
	var heard := SePlayer.played.duplicate()
	p.script_up = false
	await physics_frame
	th.check_near("look up: anim 6 -> OPD 25 plays", 1.0 if looked and def.opd_of(6) == 25 else 0.0, 1.0, 0)
	th.check_near("look up: VX_SOM_PROVOC past 1.5 s", 1.0 if "VX_SOM_PROVOC" in heard else 0.0, 1.0, 0)
	for i in 10: await physics_frame
	# --- step 5: hit types (resolver 0x8244c6f8) and the hurt states
	var dmg := PlayerDamage.new()   # as main.gd, with an empty object list
	p.add_child(dmg)
	dmg.setup(p, StageObjects.new())
	p.damage = dmg
	th.check_near("standing hit from the front = type 1", dmg.resolve_hit_type(p.position.x + 50.0 * p.facing), 1, 0)
	p.script_in = Vector3(0, 0, 1)
	for i in 3: await physics_frame
	th.check_near("crouching (motion mode 1) hit from the front = type 3", dmg.resolve_hit_type(p.position.x + 50.0 * p.facing), 3, 0)
	th.check_near("crouching hit from behind = type 4", dmg.resolve_hit_type(p.position.x - 50.0 * p.facing), 4, 0)
	th.check_near("crouching strong hit = type 5 (any ground mode)", dmg.resolve_hit_type(p.position.x + 50.0 * p.facing, true), 5, 0)
	SePlayer.played.clear()
	th.check_near("crouching hit lands", 1.0 if dmg.take_hit(5.0, p.position.x + 50.0 * p.facing, false, 0x40000009, false) else 0.0, 1.0, 0)
	th.check_near("hit type 3 -> state 0x1b (low flinch)", 1.0 if dmg.hit_type == 3 and p.hurt_low and p.hurt_t > 0.0 else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	await physics_frame
	th.check_near("0x1b: anim 0x37 -> OPD 31", 1.0 if p.spr.animation == "a031" and def.opd_of(0x37) == 31 else 0.0, 1.0, 0)
	th.check_near("0x1b: low body box (motion mode 1) while down is released", 1.0 if p._posture_box() == def.low_box else 0.0, 1.0, 0)
	th.check_near("0x1b: hurt voice 7..9 (types 1..4)", 1.0 if SePlayer.played.any(func(c): return c in ["VX_SOM_DAM1", "VX_SOM_DAM2", "VX_SOM_DAM3"]) else 0.0, 1.0, 0)
	for i in 30: await physics_frame
	th.check_near("after the flinch: standing box again (down released)", 1.0 if p.hurt_t <= 0.0 and p._posture_box() == def.body_box else 0.0, 1.0, 0)
	th.check_near("standing flinch 0x1a: anim 0x36 -> OPD 32, 0x32 (type 1) -> OPD 30", def.opd_of(0x36) * 100 + def.opd_of(0x32), 3230, 0)
	th.check_near("knockback hop 0x38 -> OPD 33, held 0xfc -> OPD 32", def.opd_of(0x38) * 100 + def.opd_of(0xfc), 3332, 0)
	th.check_near("petrify 0x41 / 0x40 -> OPD 93 / 92 (not built)", def.opd_of(0x41) * 100 + def.opd_of(0x40), 9392, 0)
	for i in 120: await physics_frame
	# --- step 9: voices
	th.check_near("attack variants 1..6 = VX_SOM_ATK1..6", 1.0 if [1, 2, 3, 4, 5, 6].all(func(v): return SePlayer.voice_cue(v, p) == "VX_SOM_ATK%d" % v) else 0.0, 1.0, 0)
	th.check_near("hurt variants 7..10 = VX_SOM_DAM1..4", 1.0 if [7, 8, 9, 10].all(func(v): return SePlayer.voice_cue(v, p) == "VX_SOM_DAM%d" % (v - 6)) else 0.0, 1.0, 0)
	th.check_near("RECOVER / PROVOC / CONDITION cues", 1.0 if SePlayer.voice_cue(0xd, p) == "VX_SOM_RECOVER" and SePlayer.voice_cue(0xe, p) == "VX_SOM_PROVOC" and SePlayer.voice_cue(0xf, p) == "VX_SOM_CONDITION" else 0.0, 1.0, 0)
	var deaths := {}
	for i in 40: deaths[SePlayer.death_cue(p)] = true
	th.check_near("death voice: 0xb / 0xc = VX_SOM_OUT1 / OUT2", 1.0 if deaths.keys().all(func(c): return c == "VX_SOM_OUT1" or c == "VX_SOM_OUT2") and deaths.size() == 2 else 0.0, 1.0, 0)
	th.check_near("bullet soul cast voices (vt+0x45c(3, n)): Axe Knight 8 -> WAZA13, Gergoth 1 -> WAZA14, Fleaman 0x1f -> WAZA15, Skeleton 0x17 silent",
		1.0 if SePlayer.voice_cue(SomaSoulAttack.CAST_VOICE[8], p) == "VX_SOM_WAZA13" and SePlayer.voice_cue(SomaSoulAttack.CAST_VOICE[1], p) == "VX_SOM_WAZA14" and SePlayer.voice_cue(SomaSoulAttack.CAST_VOICE[0x1f], p) == "VX_SOM_WAZA15" and not SomaSoulAttack.CAST_VOICE.has(0x17) else 0.0, 1.0, 0)
	th.check_near("cast voice waves load", 1.0 if SePlayer.stream("VX_SOM_WAZA13") != null and SePlayer.stream("VX_SOM_WAZA15") != null else 0.0, 1.0, 0)
	# the cast itself: Axe Knight soul (id 23 + 8 = local 8) on B -> its voice, no SE 0x186
	var sa := p.soul as SomaSoulAttack
	if sa != null:
		var axe_id := int(SomaSouls.table()[8].id)   # local index 8 = Axe Knight
		sa.souls.bullet = [axe_id, 0, 0, 0]
		sa.souls.absorbed[axe_id] = 1
		p.mp = 100.0
		SePlayer.played.clear()
		var ok := sa.request(SomaSouls.SLOT_B)
		th.check_near("Axe Knight cast: voice VX_SOM_WAZA13, no SE_PL_WAZA_ATK", 1.0 if ok and "VX_SOM_WAZA13" in SePlayer.played and not "SE_PL_WAZA_ATK" in SePlayer.played else 0.0, 1.0, 0)
		print("cast played ", SePlayer.played)
		sa.cast_pending = {}   # no stage here: drop the shot push, let the cast pose run out
		for i in 90: await physics_frame
	else:
		th.check_near("Soma has SomaSoulAttack", 0.0, 1.0, 0)
	# --- step 6: death
	p.die(1)
	await physics_frame
	th.check_near("die(): death anim 0x46 -> OPD 35 plays", 1.0 if p.dead and p.spr.animation == "a035" and def.opd_of(0x46) == 35 else 0.0, 1.0, 0)
	th.finish()

