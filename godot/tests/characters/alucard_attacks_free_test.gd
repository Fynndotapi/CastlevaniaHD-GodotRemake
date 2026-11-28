# Headless test: godot --headless --path godot --script res://tests/characters/alucard_attacks_free_test.gd [-- names]
# M2/22 Alucard step 12: every attack object built from the kit frees itself.
#  A) weapon cast rows (Laevatain, Rahab's Frost, Katana, Indra's Light, Holbein, Vorpal 4 variants, Heaven's Sword, sword sparkle, Blue Knuckles): the swing / cast ends by
#     itself, nothing of the attack is left in the world after 20 s (the player and its parts stay), and the cast made at least one node.
#  B) every attack (dark magic 1851..1855, Hellfire tap + hold, Mist, the weapon rows above): the player is removed mid-flight, nothing is left in the world after 70 s.
# suite-timeout: 1500
extends SceneTree
const FLOOR := 480
var fails := 0
const SPELLS := {"dark_meta": 1851, "summon_spirit": 1852, "hellfire_tap": 1853, "hellfire_hold": -1853, "tetra_spirit": 1854, "soul_steal": 1855, "mist": 0}
const ROWS := {"laevatain": 0x19, "rahab": 0x20, "katana6": 6, "katana7": 7, "katana10": 10, "katana8d": 0x8d, "katana8e": 0x8e, "indra": 0x1d, "holbein": 0x6e,
	"heaven": 0x78, "sparkle10": 0x10, "sparkle87": 0x87, "blue_knuckles": 0x39, "vorpal0": 0x22, "vorpal1": 0x122, "vorpal2": 0x222, "vorpal3": 0x322,
	"alucart_sword": 47, "bare_knuckles": 0x79, "fire_slash": 0x11}

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	func target_point() -> Vector2:
		return position + Vector2(0, -24)
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-10, -50), Vector2(20, 50))]
	func receive_hit(power: float, _flags := 0) -> float:
		return power

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	SePlayer.enabled = false
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = 16.0
	var only: Array = OS.get_cmdline_user_args()
	for k in SPELLS:
		if only.is_empty() or k in only:
			print("attack ", k)
			await _one(k, SPELLS[k], false, 1)
			await _one(k, SPELLS[k], true, -1)
	for k in ROWS:
		if only.is_empty() or k in only:
			print("attack ", k)
			await _one(k, ROWS[k], false, 1)   # A: ends by itself
			await _one(k, ROWS[k], true, -1)   # B: the player is removed mid-flight
	print("alucard_attacks_free_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _one(name: String, code: int, remove_owner: bool, facing: int) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	p.facing = facing
	world.add_child(p)
	var save := SaveData.new()
	CharacterRegistry.kit(2).build(p, null, save)
	await physics_frame
	await physics_frame
	await physics_frame   # BT-F1: the body trail node is made on the first frame after the sprite was placed
	var atk := p.attack as AlucardAttack
	var sp := p.soul as AlucardSpells
	sp.world = world
	var d := Dummy.new()
	d.position = Vector2(480.0 + 120.0 * facing, FLOOR)
	world.add_child(d)
	sp.enemies = [d]
	atk.enemies = [d]
	p.mp = 200.0
	p.max_mp = 200.0
	var base := _count(world)
	var tag := "%s %s" % [name, "removed" if remove_owner else "ends"]
	var ok := true
	if SPELLS.has(name):
		if name == "mist":
			sp.script_b = -1
			(p.skill.inner if p.skill is WeaponArts else p.skill).script_press = true
		else:
			var id: int = absi(code)
			save.set_count(id, 5)
			sp.spells = [id, 0, 0, 0]
			if name.begins_with("hellfire"):
				sp.script_b = 1 if code < 0 else 0
			ok = sp.request(CharacterSpells.SLOT_B)
	else:
		var row: int = code & 0xff
		atk.set_hands(ItemDef.of(51 + row), null)
		atk.accepted = code >> 8
		atk.cooldowns = [0.0, 0.0]
		ok = atk.request(0)
	_eq(tag + " accepted", ok, true)
	var made := 0
	var drawn := false   # the sword shaped objects show a frame (P_ARSW01 has no anim table: AlucardArPart holds frame n for anim n)
	for i in 90:
		await physics_frame
		made = maxi(made, _count(world) - base)
		for c in world.get_children():
			if (c is AlucardVorpalBlade or c is AlucardHeavensSword) and c.part.sprite != null and c.part.sprite.texture != null:
				drawn = true
	_eq(tag + " made nodes", made > 0 or name in ["bare_knuckles", "alucart_sword", "mist"], true)
	if name == "heaven" or name.begins_with("vorpal"):
		_eq(tag + " sprite drawn", drawn, true)
	sp.script_b = -1
	if remove_owner:
		p.queue_free()
		base = 2   # the world itself + the dummy
	var left := -1
	for i in (4200 if remove_owner else 8000):
		await physics_frame
		var rest := _count(world) - base
		if rest <= 0:
			left = i
			break
	if left < 0:
		fails += 1
		var ls := []
		_list(world, ls)
		print("FAIL ", tag, ": leftovers: ", ls)
	world.queue_free()
	await process_frame

func _list(n: Node, out: Array) -> void:
	for k in n.get_children():
		if k.get_script() != null:
			out.append(k.get_script().resource_path.get_file())
		_list(k, out)
