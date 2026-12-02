# Headless test: godot --headless --path godot --script res://tests/characters/alucard_test.gd
# Roadmap M2/06: Alucard's sword (sword class anims 0x79 / 0x7d, weapon OPD ar/arsw00), Mist form (states 0x25 / 0x26) and Summon Spirit
# (dark magic 1, ctor 0x82547580). Values: CHARACTER_PHYSICS.md "Alucard", CHARACTERS.md "Alucard spells". Prints PASS/FAIL per check.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 480

class Dummy extends Node2D:
	var hp := 1000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -40), Vector2(16, 40))]
	func receive_hit(power: float, _flags := 0) -> float:
		got.append(power)
		return power

func _player(world: Node2D) -> Player:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	return p

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var world := Node2D.new()
	root.add_child(world)
	var p := _player(world)
	var d := Dummy.new()
	d.position = Vector2(350, FLOOR)
	world.add_child(d)
	var atk := AlucardAttack.new()
	p.add_child(atk)
	atk.setup_alucard(p, null, p.def)
	atk.enemies = [d]
	p.attack = atk
	var sp := AlucardSpells.new()
	p.add_child(sp)
	sp.setup_alucard(p, world, p.def, atk, null)
	sp.enemies = [d]
	p.soul = sp
	var mist := AlucardMist.new()
	p.add_child(mist)
	mist.setup(p, p.def)
	await physics_frame
	# --- sword: Alucart Sword (row 47, type 4) -> body OPD 47 SSWORD_TACHI_H0, weapon ar/arsw00 SS00_TACHI, ATK 3, STR 6
	th.check_near("weapon dir ar/arsw00", 1.0 if atk.weapon_dir.ends_with("ar/arsw00") else 0.0, 1.0, 0)
	th.check_near("sword class body ids 47 / 51 / 54", atk.body_ids[0] * 10000 + atk.body_ids[1] * 100 + atk.body_ids[2], 475154, 0)
	th.check_near("sword recovery OPD 48", atk.recovery_ids[0], 48, 0)
	th.check_near("swing accepted", 1.0 if atk.request(0) else 0.0, 1.0, 0)
	await physics_frame
	th.check_near("body plays OPD 47 raw", 1.0 if p.spr.animation == "a047" else 0.0, 1.0, 0)
	th.check_near("weapon anim SS00_TACHI", 1.0 if p.spr.sprite_frames != null and atk.anim == atk.sf.get_animation_names()[0] else 0.0, 1.0, 0)
	th.check_near("power = 3 + (3/64 + 0.25) * 6", atk.power(), 3.0 + (3.0 / 64.0 + 0.25) * 6.0, 0.001)
	for i in 40: await physics_frame
	th.check_near("sword hit the dummy", d.got.size(), 1, 0)
	for i in 60: await physics_frame
	# --- Mist: RB costs 15 MP (obj+0x2fc = 15, host init 0x82445d78), 0.3 s in + 0.1 s float + 0.3 s out, fog anim OPD 78, not hittable
	p.mp = 100.0
	mist.script_press = true
	await physics_frame
	th.check_near("mist entered", 1.0 if mist.busy() else 0.0, 1.0, 0)
	th.check_near("mist costs 15 MP", p.mp, 85.0, 0.05)
	th.check_near("fog anim OPD 78", 1.0 if p.spr.animation == "a078" else 0.0, 1.0, 0)
	th.check_near("mist not hittable", 1.0 if mist.invulnerable() else 0.0, 1.0, 0)
	var frames := 1
	while mist.busy() and frames < 120:
		await physics_frame; frames += 1
	th.check_near("mist lasts 0.7 s (in 0.3 + float 0.1 + out 0.3)", frames / 60.0, 0.7, 0.04)
	th.check_near("back on the floor", 1.0 if p.on_ground else 0.0, 1.0, 0)
	# mist in the air: ends falling with the air jump spent
	for i in 30: await physics_frame
	p.script_in = Vector3(0, 1, 0)
	for i in 8: await physics_frame
	mist.script_press = true
	await physics_frame
	p.script_in = Vector3.ZERO
	var y0 := p.fy
	for i in 20: await physics_frame
	th.check_near("no gravity while in mist", p.fy, y0, 0.01)
	mist.script_dir = Vector2(1, 0)
	while mist.phase != AlucardMist.Phase.FLOAT:
		await physics_frame
	var x0 := p.fx
	await physics_frame
	th.check_near("float 0.2 x walk = 18 px/s", (p.fx - x0) * 60.0, 18.0, 0.5)
	mist.script_dir = Vector2.ZERO
	while mist.busy():
		await physics_frame
	th.check_near("air exit: falling, air jump used", 1.0 if not p.on_ground and p.air_jump_used else 0.0, 1.0, 0)
	while not p.on_ground:
		await physics_frame
	for i in 30: await physics_frame
	# --- Summon Spirit on B: 10 MP, pushed at the cast Enter, 60 px above the cast point, 120 px/s, homes onto the dummy, damage 5 + (5/64+0.25)*5
	p.mp = 100.0
	d.got.clear()
	d.position = Vector2(420, FLOOR - 40)
	th.check_near("spell accepted", 1.0 if sp.request(SomaSouls.SLOT_B) else 0.0, 1.0, 0)
	th.check_near("spell paid 10 MP", p.mp, 90.0, 0.01)
	th.check_near("cast anim id 8 -> OPD 23", sp.cast_opd, 23, 0)
	th.check_near("one spirit", sp.shots.size(), 1, 0)
	var s: AlucardSpirit = sp.shots[0]
	th.check_near("spirit spawns 60 px above the cast point", s.position.y, p.target_point().y - 60.0, 0.01)
	th.check_near("spirit speed 120", s.vel.length(), 120.0, 0.01)
	th.check_near("spirit life 2.0 s at level 1", s.life, 2.0, 0.001)
	for i in 120:
		await physics_frame
		if not d.got.is_empty(): break
	th.check_near("spirit homed onto the dummy and hit it", d.got.size(), 1, 0)
	th.check_near("spirit damage", d.got[0] if not d.got.is_empty() else 0.0, 5.0 + (5.0 / 64.0 + 0.25) * 5.0, 0.001)
	# --- character checklist (docs/characters/alucard.md): base record 0x158, DLL rect vt+0x290 from the feet, sprite origin, death anim
	var def: CharacterDef = p.def
	th.check_near("record: char id 2, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 2300100.0, 0)
	th.check_near("record: STR 6 INT 5 CON 5 MND 5 LCK 4", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 65554.0, 0)
	th.check_near("slot bits 0x4fff, Mist cost 15", def.slot_bits + def.personal_skill_cost, 0x4fff + 15, 0)
	th.check_near("body box -4,-19,4,24 at origin = feet -44..-1", 1.0 if def.body_box == Rect2(-4, -44, 8, 43) else 0.0, 1.0, 0)
	th.check_near("low box -4,9,4,24 at origin = feet -16..-1", 1.0 if def.low_box == Rect2(-4, -16, 8, 15) else 0.0, 1.0, 0)
	# the body sprite hangs off the same point as the box (0x82448dc8 / 0x823d5008): idle frame lowest row (pivot + 24) on the box bottom
	var idle := "a%03d" % def.opd_of(1)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var it := p.spr.sprite_frames.get_frame_texture(idle, 0)
	th.check_near("sprite origin -25: idle frame bottom at feet - 1", io.y + it.get_height() - 1, -1.0, 0)
	th.check_near("death anim 0x46 -> OPD 46 DAMAGE_ROLL", def.opd_of(0x46), 46, 0)
	th.check_near("slide anim 0x17 -> OPD 61 WOLF_SLY", def.opd_of(0x17), 61, 0)
	p.die(1)
	await physics_frame
	th.check_near("die(): death anim a046 plays", 1.0 if p.dead and p.spr.animation == "a046" else 0.0, 1.0, 0)
	th.finish()

