# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soul_fire_test.gd
# Equipped bullet soul -> B fires that soul's effect with its MP cost (roadmap M1/13): Skeleton bone, Axe Knight axe, Merman water;
# unbuilt souls refused without MP; soul damage formula (0x82533878 cat 0); bone tiers (0x8249dd88); F4 menu slot rules and refusals.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class PlayerStub extends Node2D:
	var mp := 100.0
	var facing := 1
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c

class Dummy extends Node2D:
	var hp := 1000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -40), Vector2(16, 40))]
	func receive_hit(power: float, _flags := 0) -> float:
		got.append(power)
		return power

func _fire(id: int, dummy_at: Vector2, frames: int) -> Dictionary:
	var world := Node2D.new()
	root.add_child(world)
	var pl := PlayerStub.new()
	pl.position = Vector2(100, 200)
	world.add_child(pl)
	var d := Dummy.new()
	d.position = dummy_at
	world.add_child(d)
	var atk := SomaSoulAttack.new()
	world.add_child(atk)
	atk.setup(pl, world, [d], null)
	atk.souls.bullet = [id, 0, 0, 0]
	var ok := atk.request(SomaSouls.SLOT_B)
	var kinds := atk.shots.map(func(s): return str(s.get_script().get_global_name()))   # Merman: pushed at Enter
	for f in frames:
		if f == 12 and kinds.is_empty():   # other souls: pushed on the cast's 12th update (state time >= 0.1835 s)
			kinds = atk.shots.map(func(s): return str(s.get_script().get_global_name()))
		for s in atk.shots.duplicate():
			if is_instance_valid(s) and not s.dead:
				s._physics_process(1.0 / 60.0)
		atk._physics_process(1.0 / 60.0)
	var out := {"ok": ok, "mp": pl.mp, "kinds": kinds, "hits": d.got, "shots": atk.shots.size(), "open": atk.last_open}
	world.queue_free()
	return out

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	# Damage formula: d = o22 + (o24 - o22) * 0.125 * (L - 1) * mastery; d + (d/64 + 0.25) * INT
	var s := SomaSouls.new()
	_check("Soma soul list = 50 souls (player_default)", SomaSouls.soma_soul_list().size() == 50, str(SomaSouls.soma_soul_list().size()))
	s.absorbed[22] = 9
	var m := s.mastery()
	_check("mastery: one soul at 9 = 9/450", absf(m - 9.0 / 450.0) < 1e-6, str(m))
	var d := 8.0 + 56.0 * 0.125 * 8.0 * m
	_check("Axe Knight L9 damage", absf(s.soul_damage(22, 5.0) - (d + (d / 64.0 + 0.25) * 5.0)) < 1e-4, str(s.soul_damage(22, 5.0)))
	_check("level 0 fires as level 1", s.fire_level(38) == 1)
	# Bone tiers (0x8249dd88): type 0..4 -> 0, 5..7 -> 1, 8 -> 2; velocity by tier
	_check("bone tier by level", SomaSoulShot.tier_for(4) == 0 and SomaSoulShot.tier_for(5) == 1 and SomaSoulShot.tier_for(8) == 2)
	_check("bone tier 2 launch = (70, -259.6)", SomaSoulShot.launch_vel(1, 2).is_equal_approx(Vector2(70.0, -259.6)), str(SomaSoulShot.launch_vel(1, 2)))
	_check("axe frame by level", SomaSoulAxe.frame_for(3) == 8 and SomaSoulAxe.frame_for(4) == 9 and SomaSoulAxe.frame_for(8) == 10)
	# Slot class (0x8246ec70): Bat (cls 5) -> RB, Minotaur (cls 3) -> enchant, Axe Knight (cls 1) -> bullet
	_check("slot kinds", SomaSouls.slot_kind(48) == SomaSouls.SLOT_KIND_RB and SomaSouls.slot_kind(60) == SomaSouls.SLOT_KIND_ENCHANT and SomaSouls.slot_kind(22) == SomaSouls.SLOT_KIND_BULLET)
	_check("guardian refused in a bullet slot", SomaSouls.refuse_reason(48, SomaSouls.SLOT_KIND_BULLET).contains("guardian"), SomaSouls.refuse_reason(48, SomaSouls.SLOT_KIND_BULLET))
	var g := SomaSouls.new()
	_check("equip_guardian: Bat ok, Skeleton refused", g.equip_guardian(48) and not g.equip_guardian(38) and g.guardian == 48)

	# Firing: equipped soul -> its own effect and MP cost
	var bone := _fire(38, Vector2(160, 180), 120)
	_check("Skeleton: bone, 12 MP", bone.ok and bone.mp == 88.0 and bone.kinds == ["SomaSoulShot"], str(bone))
	var axe := _fire(22, Vector2(150, 200), 80)
	_check("Axe Knight: axe, 12 MP", axe.ok and axe.mp == 88.0 and axe.kinds == ["SomaSoulAxe"], str(axe))
	_check("axe hits the dummy (passes through, re-hit list)", axe.hits.size() >= 1, str(axe.hits))
	var water := _fire(49, Vector2(160, 200), 80)
	_check("Merman: water holder, 15 MP", water.ok and water.mp == 85.0 and water.kinds == ["SomaSoulMerman"], str(water))
	_check("Merman: water hits", water.hits.size() >= 4, str(water.hits.size()))
	var beam := _fire(14, Vector2(300, 200), 20)   # Gergoth: beam object (soma_soul_gergoth.gd), 50 MP
	_check("Gergoth: beam object, 50 MP", beam.ok and beam.mp == 50.0 and beam.kinds == ["SomaSoulGergoth"], str(beam))
	var yid := 0   # the first bullet soul whose effect is not built yet (batch 2 of the Soma souls)
	for li in ItemCatalog.base_count(ItemDef.KIND_SOUL):
		var rid := int(SomaSouls.table()[li].id)
		if SomaSouls.slot_kind(rid) == SomaSouls.SLOT_KIND_BULLET and not SomaSoulAttack.is_built(rid) and SomaSouls.refuse_reason(rid, SomaSouls.SLOT_KIND_BULLET) == "":
			yid = rid
			break
	if yid == 0:
		_check("every bullet soul is built (no unbuilt soul left to refuse)", true, "")   # all Soma soul fix lists built 2026-11-21
	else:
		var open := _fire(yid, Vector2(160, 200), 1)
		_check("an unbuilt bullet soul (id %d) is refused, no MP" % yid, not open.ok and open.mp == 100.0 and open.open == yid, str(open))

	# F4 model: Enter puts a bullet soul on B (replacing Skeleton); a guardian goes to RB; slot 2 refuses a guardian
	var mdl := DebugInventoryModel.for_soma()
	var axe_item := SomaSouls.item_id(22)
	var bat_item := SomaSouls.item_id(48)
	mdl.add(axe_item)
	mdl.add(bat_item)
	_check("menu: Axe Knight -> B", mdl.equip(axe_item) and mdl.bullet[0] == axe_item)
	_check("menu: Bat into a bullet slot refused with reason", not mdl.equip(bat_item, 2) and mdl.refusal.contains("guardian"), mdl.refusal)
	_check("menu: Bat -> RB", mdl.equip(bat_item) and mdl.guardian == bat_item)
	var live := SomaSouls.new()
	mdl.apply_to(live)
	_check("apply_to: B = Axe Knight, RB = Bat", live.bullet[0] == 22 and live.guardian == 48, str(live.bullet))

	print("RESULT ", "OK" if fails == 0 else "FAILED (%d)" % fails)
	quit(1 if fails else 0)
