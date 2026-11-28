# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_candle_contact_test.gd
# BS-I-1 (docs/characters/jonathan.md): a candle sends the shot message 2 (0x823c5098), so the shot's flag-8 slot runs as on an enemy: Knife / Kunai /
# R. Dagger end on the candle, Paper Airplane drops, the piercing classes break both candles and fly on; no use-counter points.
extends SceneTree
const FLOOR := 480
const WALL_X := 640          # a wall column from x 640 (tile 40)
const DT := 1.0 / 60.0
var fails := 0
var p: Player
var sw: BelmontSubweapons
var save: SaveData
var world: Node2D
var hit: StageHit
var hold_b := true

class Dummy extends Node2D:
	var hp := 1000000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -48), Vector2(16, 48))]
	func receive_hit(power: float, flags := 0) -> float:
		got.append([power, flags])
		return power

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	world = Node2D.new()
	root.add_child(world)
	hit = StageHit.new()
	hit.w = 60; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 3
	for ty in range(10, FLOOR >> 4):
		hit.data[(ty * hit.w + (WALL_X >> 4)) * 2 + 1] = 3
	p = Player.new()
	p.def = load("res://characters/jonathan/jonathan.tres")
	p.hit = hit
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	save = SaveData.new()
	save.init_character(3, ItemCatalog.START_EQUIPMENT["Jonathan"])
	var atk := JonathanAttack.new()
	p.add_child(atk)
	atk.setup_jonathan(p, null, p.def, save)
	p.attack = atk
	sw = BelmontSubweapons.new()
	p.add_child(sw)
	sw.setup_belmont(p, world, p.def, atk, save)
	var so := StageObjects.new()
	so.hit = hit
	sw.stage = so
	p.soul = sw
	await physics_frame
	p.facing = 1
	p.facing = 1
	for id in [BelmontSubweapons.KNIFE, BelmontSubweapons.KUNAI, BelmontSubweapons.RETRO_DAGGER]:
		_case(id, "ends")
	_case(BelmontSubweapons.PAPER_AIRPLANE, "drops")
	_case(BelmontSubweapons.SHURIKEN, "enemy")
	for id in [BelmontSubweapons.CROSS, BelmontSubweapons.WRECKING_BALL, BelmontSubweapons.GRENADE, BelmontSubweapons.HOLY_WATER, BelmontSubweapons.RETRO_AXE, BelmontSubweapons.RETRO_BOOMERANG, BelmontSubweapons.JAVELIN]:
		_case(id, "flies")
	print("subweapon_candle_contact_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _candle(x: float, y: float) -> StageObjects.Candle:
	var c := StageObjects.Candle.new()
	c.entry = [0, 0xff, 0, 0, 0, 0, 0, 0]
	c.position = Vector2(x, y)
	world.add_child(c)
	c.build()
	return c

func _case(id: int, want: String) -> void:
	var name: String = str(ItemCatalog.row(id).get("name", id))
	_clear()
	var s := _throw(id)
	if s.is_empty():
		_eq(name + " thrown", false, true)
		return
	var shot: Node2D = s[0]
	for o in s.slice(1):   # one object at a time: the multi-object classes would break the second candle with their other objects
		if is_instance_valid(o):
			o.queue_free()
			sw.shots.erase(o)
	var n := 0
	while shot.hit_rects().is_empty() and n < 120:   # Grenade blast / Holy Water flame appear after the arc
		var live := sw.shots.filter(func(x): return is_instance_valid(x) and not x.dead and not x.hit_rects().is_empty())
		if not live.is_empty():
			shot = live[0]
			break
		_run(1)
		n += 1
	_eq(name + " has a hit box", shot.hit_rects().is_empty(), false)
	var cnt0: int = save.subweapon_counter(3, id)
	var rc: Rect2 = shot.hit_rects()[0]
	var a := _candle(rc.get_center().x - 8, rc.get_center().y)
	var b := _candle(rc.end.x + 40 if want != "flies" else rc.get_center().x + 8, rc.get_center().y)
	sw.stage.candles = [a, b]
	_run(40 if want != "flies" else 1)
	_eq(name + " breaks the first candle", a.broken, true)
	_eq(name + " use counter unchanged", save.subweapon_counter(3, id), cnt0)
	match want:
		"ends":
			_eq(name + " ends on the candle (second unbroken)", b.broken, false)
		"drops":
			_eq(name + " second candle unbroken", b.broken, false)
			_eq(name + " drops (hit off)", shot.harmful, false)
		"enemy":
			_eq(name + " takes its enemy reaction (stuck, hit off)", shot.harmful, false)
		"flies":
			_eq(name + " breaks the second candle too", b.broken, true)
			_eq(name + " flies on (still harmful)", is_instance_valid(shot) and not shot.dead and shot.harmful, true)
	sw.stage.candles = []
	a.queue_free()
	b.queue_free()

func _clear() -> void:
	sw.cancel()
	for s in sw.shots:
		if is_instance_valid(s):
			s.queue_free()
	sw.shots = []
	sw.rehit.clear()
	sw.enemies = []

func _run(frames: int) -> void:
	for i in frames:
		sw._physics_process(DT)
		for s in sw.shots.duplicate():
			if is_instance_valid(s) and not s.dead:
				if s is BelmontShot:
					s.step(DT)
				else:
					s._physics_process(DT)

func _live(cls) -> Array:
	return sw.shots.filter(func(s): return is_instance_valid(s) and not s.dead and is_instance_of(s, cls))

func _dummy(x: float) -> Dummy:
	var d := Dummy.new()
	d.position = Vector2(x, FLOOR)
	world.add_child(d)
	sw.enemies = [d]
	return d

# ---------------------------------------------------------------- data
func _near(name: String, got: float, want: float, tol: float) -> void:
	if absf(got - want) > tol:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
func _throw(id: int, level := 1) -> Array:
	_clear()
	save.set_equip(3, 8, id)
	save.set_subweapon_counter(3, id, 0 if level == 1 else int(SaveData.LEVEL_THRESHOLDS[level - 2]))
	if save.subweapon_level(3, id) == 0:
		save.set_count(id, 1)
	sw.reload_slots()
	p.mp = 200.0; p.max_mp = 200.0
	p.position = Vector2(320, FLOOR); p.fx = 320.0; p.fy = FLOOR
	p.on_ground = true; p.air = Player.Air.NONE
	sw.request(CharacterSpells.SLOT_B)
	return sw.shots.duplicate()

