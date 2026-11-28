# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_subweapon_test.gd
# Roadmap M2/07 J3: Jonathan's subweapon throw on the B slots (docs/JONATHAN.md 4): MP from the subweapon row, stand / air throw anims, the Knife (600 px/s,
# spawn offsets, 1 / 2 / 3 knives by level from the use counter, real damage), the Axe (J4) and an unknown id that does nothing.
extends SceneTree
const FLOOR := 480
var fails := 0

class Dummy extends Node2D:
	var hp := 1000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -48), Vector2(16, 48))]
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
	p.def = load("res://characters/jonathan/jonathan.tres")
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
	var save := SaveData.new()
	save.init_character(3, ItemCatalog.START_EQUIPMENT["Jonathan"])
	var atk := JonathanAttack.new()
	p.add_child(atk)
	atk.setup_jonathan(p, null, p.def, save)
	p.attack = atk
	var sw := BelmontSubweapons.new()
	p.add_child(sw)
	sw.setup_belmont(p, world, p.def, atk, save)
	p.soul = sw
	await physics_frame
	# --- data: the start Knife in the B slot, MP 6 (title-update value), level 1
	_eq("start subweapon is the Knife in slot B", sw.subweapons, [1551, 0, 0, 0])
	_eq("Knife MP cost o10", BelmontSubweapons.cost_of(1551), 6.0)
	_eq("MP costs of the 12 subweapons (TU)", range(1551, 1563).map(func(i): return int(BelmontSubweapons.cost_of(i))), [6, 12, 15, 15, 12, 15, 10, 10, 10, 5, 12, 12])
	_eq("Knife level 1 from the use counter (counter 0, owned)", sw.level_of(1551), 1)
	# --- knife count per level (level byte = level - 1: 0..3 one, 4..7 two, 8 three)
	var counts := []
	for lv in range(1, 10):
		counts.append(BelmontKnife.count_for(lv))
	_eq("knife count per level 1..9", counts, [1, 1, 1, 1, 2, 2, 2, 2, 3])
	# --- spawn points (first knife = cast point + offset; extras = first + own offset; x mirrors with the facing)
	var c := Vector2(100, 200)
	_eq("1 knife offset", BelmontKnife.spawn_points(c, 1, 1), [Vector2(114, 190)])
	_eq("2 knives offsets", BelmontKnife.spawn_points(c, 1, 5), [Vector2(115, 188), Vector2(128, 180)])
	_eq("3 knives offsets", BelmontKnife.spawn_points(c, 1, 9), [Vector2(114, 190), Vector2(130, 176), Vector2(126, 184)])
	_eq("facing left mirrors x", BelmontKnife.spawn_points(c, -1, 5), [Vector2(85, 188), Vector2(72, 180)])
	# --- a throw on the ground: MP paid, anim 0xef, one knife at level 1
	p.mp = 100.0; p.max_mp = 100.0
	p.facing = 1
	_eq("ground throw accepted", sw.request(SW_B()), true)
	_eq("MP paid 6", p.mp, 94.0)
	_eq("cast anim 0xef", [sw.cast_opd, sw.casting, sw.cast_air], [p.def.opd_of(0xef), true, false])
	_eq("one knife at level 1", sw.shots.size(), 1)
	var k: BelmontKnife = sw.shots[0]
	_eq("knife starts at the cast point + (14, -10)", k.position, sw.cast_origin() + Vector2(14, -10))
	# --- flight speed 600 px/s
	var x0 := k.position.x
	for i in 6:
		k._physics_process(1.0 / 60.0)
	_near("knife flies 600 px/s (6 frames)", k.position.x - x0, 60.0, 0.01)
	_eq("knife flies straight", k.position.y, sw.cast_origin().y - 10.0)
	k.queue_free()
	sw.shots = []
	sw.cancel()
	# --- not enough MP: refused, nothing spent
	p.mp = 5.0
	_eq("5 MP: refused", sw.request(SW_B()), false)
	_eq("5 MP: nothing spent, no knife", [p.mp, sw.shots.size()], [5.0, 0])
	# --- levels from the use counter: 5 -> two knives, 9 -> three; the item nibble is only 'owned'
	for pair in [[4, 1], [5, 2], [8, 2], [9, 3]]:
		save.set_subweapon_counter(3, 1551, 0 if pair[0] == 1 else int(SaveData.LEVEL_THRESHOLDS[pair[0] - 2]))
		p.mp = 100.0
		sw.cancel()
		sw.shots = []
		sw.request(SW_B())
		_eq("level %d throws %d knife(s)" % [pair[0], pair[1]], sw.shots.size(), pair[1])
		_eq("level %d: MP paid once" % pair[0], p.mp, 94.0)
	for s in sw.shots:
		s.queue_free()
	sw.shots = []
	sw.cancel()
	# --- air throw: anim 0xf0, MP paid
	save.set_subweapon_counter(3, 1551, 0)
	p.on_ground = false
	p.air = Player.Air.FALL
	p.mp = 100.0
	_eq("air throw accepted", sw.request(SW_B()), true)
	_eq("air throw: anim 0xf0, overlay, MP 94", [sw.cast_opd, sw.cast_air, p.mp], [p.def.opd_of(0xf0), true, 94.0])
	for s in sw.shots:
		s.queue_free()
	sw.shots = []
	sw.cancel()
	p.on_ground = true
	p.air = Player.Air.NONE
	# --- a knife hurts a target and ends
	var d := Dummy.new()
	d.position = Vector2(400, FLOOR)
	world.add_child(d)
	sw.enemies = [d]
	p.mp = 100.0
	sw.request(SW_B())
	var kn: BelmontKnife = sw.shots[0]
	for i in 30:
		sw._physics_process(1.0 / 60.0)
		kn._physics_process(1.0 / 60.0)
		if kn.dead:
			break
	_eq("knife hit the dummy once", d.got.size(), 1)
	_eq("knife ended on the hit", kn.dead, true)
	_near("knife level 1 power 4 + (4/64 + 0.25) x INT 3 (Jonathan)", d.got[0] if d.got.size() > 0 else -1.0, 4.0 + (4.0 / 64.0 + 0.25) * 3.0, 0.0001)
	sw.cancel()
	sw.shots = []
	# --- the Axe (J4): MP 12, one axe object = the Axe Knight soul axe, cast point + (0, -10)
	save.set_equip(3, 8, 1552)
	sw.reload_slots()
	p.mp = 100.0
	_eq("Axe: accepted", sw.request(SW_B()), true)
	_eq("Axe: MP 12, stand cast, one axe", [p.mp, sw.casting, sw.shots.size()], [88.0, true, 1])
	_eq("Axe object is the soul axe at the cast point + (0, -10)", [sw.shots[0] is SomaSoulAxe, sw.shots[0].position], [true, sw.cast_origin() + Vector2(0, -10)])
	_near("Axe power = row 1 level 1 + INT", sw.shots[0].power, 8.0 + (8.0 / 64.0 + 0.25) * 3.0, 0.0001)
	# --- not a subweapon id: refused, remembered
	save.set_equip(3, 8, 77)
	sw.reload_slots()
	sw.cancel()
	p.mp = 100.0
	_eq("id 77: refused, no MP, remembered as open", [sw.request(SW_B()), p.mp, sw.last_open], [false, 100.0, 77])
	print("jonathan_subweapon_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func SW_B() -> int:
	return CharacterSpells.SLOT_B

func _near(name: String, got: float, want: float, tol: float) -> void:
	if absf(got - want) > tol:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
