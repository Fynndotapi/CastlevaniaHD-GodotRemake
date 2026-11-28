# Debug render (not headless): godot --path godot --script res://tests/tools/alucard_attacks_render.gd -- <out prefix> [names...]
# Alucard's attacks built from the kit (AlucardKit): every dark magic (B slot spells, Hellfire tap + hold = Dark Inferno), the RB Mist, every weapon cast row
# (Laevatain, Rahab's Frost, Katana, Indra's Light, Holbein, Vorpal 4 variants, Heaven's Sword, sword sparkle, Blue Knuckles), the Alucart Sword, Bare Knuckles and the
# shield guard. Both facings, snapshots at fixed times after the press, then the leftover-node count 6 s after the last snapshot (must be 0 apart from the player /
# dummy). Images: <prefix>_<name>_<r|l>_<n>.png. Names: spell_<id>, hellfire_tap, hellfire_hold, mist, row_<n>, vorpal_<0..3>, shield.
extends SceneTree
const FLOOR := 480

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	var got := 0
	func target_point() -> Vector2:
		return position + Vector2(0, -24)
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-10, -50), Vector2(20, 50))]
	func receive_hit(power: float, _flags := 0) -> float:
		got += 1
		return power

var pre := "user://alucard_attacks"
var entries: Array = []   # [name, kind, arg]
const SPELLS := {"spell_1851": 1851, "spell_1852": 1852, "spell_1855": 1855, "spell_1854": 1854}
const ROWS := {"row_25": 0x19, "row_32": 0x20, "row_6": 6, "row_7": 7, "row_10": 10, "row_141": 0x8d, "row_142": 0x8e, "row_29": 0x1d, "row_110": 0x6e,
	"row_120": 0x78, "row_16": 0x10, "row_135": 0x87, "row_57": 0x39, "row_47": 47, "row_121": 0x79, "row_17": 0x11, "row_139": 0x8b}

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	var all: Array = []
	for k in SPELLS:
		all.append([k, "spell", SPELLS[k]])
	all.append(["hellfire_tap", "hell", 0])
	all.append(["hellfire_hold", "hell", 1])
	all.append(["mist", "mist", 0])
	for k in ROWS:
		all.append([k, "row", ROWS[k]])
	for v in 4:
		all.append(["vorpal_%d" % v, "vorpal", v])
	all.append(["shield", "shield", 0])
	for e in all:
		if a.size() <= 1 or e[0] in a.slice(1):
			entries.append(e)
	_run.call_deferred()

func _run() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.3, 0.38)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-1000, -1000)
	bg.z_index = -4000
	root.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(400, FLOOR - 60)
	cam.zoom = Vector2(2, 2)
	root.add_child(cam)
	for e in entries:
		for facing in [1, -1]:
			await _one(e, facing)
	quit(0)

func _one(e: Array, facing: int) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.25, 0.25)
	floor_r.size = Vector2(960, 40)
	floor_r.position = Vector2(0, FLOOR)
	floor_r.z_index = -3999
	world.add_child(floor_r)
	var hit := StageHit.new()
	hit.w = 60; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	p.hit = hit
	p.use_script = true
	p.fx = 400.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(400, FLOOR)
	p.facing = facing
	world.add_child(p)
	var save := SaveData.new()
	CharacterRegistry.kit(2).build(p, null, save)
	await physics_frame
	await physics_frame
	var atk := p.attack as AlucardAttack
	var sp := p.soul as AlucardSpells
	sp.world = world
	var d := Dummy.new()
	d.position = Vector2(400.0 + 150.0 * facing, FLOOR)
	world.add_child(d)
	sp.enemies = [d]
	atk.enemies = [d]
	p.mp = 200.0
	p.max_mp = 200.0
	var base := _count(world)
	var marks: Array = [0.1, 0.25, 0.4, 0.6, 0.8, 1.1]
	var kind: String = e[1]
	match kind:
		"spell", "hell":
			marks = [0.1, 0.4, 0.8, 1.5, 2.5]
			var id: int = e[2] if kind == "spell" else AlucardSpells.HELLFIRE
			save.set_count(id, 5)
			sp.spells = [id, 0, 0, 0]
			if kind == "hell":
				sp.script_b = int(e[2])
			_check(sp.request(CharacterSpells.SLOT_B), e, "cast accepted")
		"mist":
			marks = [0.1, 0.4, 0.8, 1.5]
			(p.skill.inner if p.skill is WeaponArts else p.skill).script_press = true
		"row", "vorpal":
			if kind == "vorpal":
				marks = [0.04, 0.08, 0.12, 0.16, 0.2, 0.3]   # the blade lives 0.1 s
			var row: int = e[2] if kind == "row" else 0x22
			atk.set_hands(ItemDef.of(51 + row), null)
			if kind == "vorpal":
				atk.accepted = e[2]
			atk.cooldowns = [0.0, 0.0]
			_check(atk.request(0), e, "swing accepted")
		"shield":
			marks = [0.1, 0.4, 0.8]
			for id in range(40, 400):
				var it := ItemDef.of(id)
				if it != null and it.kind == ItemDef.KIND_WEAPON and it.weapon_type() == WeaponTypes.SHIELD:
					atk.set_hands(it, null)
					break
			for c in p.get_children():
				if c is AlucardShield:
					c.script_hold = 0
	var t := 1.0 / 60.0
	var n := 0
	var peak := 0
	var born := -1   # the tick the first cast node appeared: extra snapshots 3 and 10 ticks later (short-lived objects fall between the fixed marks)
	var tick := 0
	var pngp := "%s_%s_%s" % [pre.replace("user://", OS.get_user_data_dir() + "/"), e[0], "r" if facing > 0 else "l"]
	for mark in marks:
		while t < mark:
			await physics_frame
			t += 1.0 / 60.0
			tick += 1
			var cnt := _count(world)
			peak = maxi(peak, cnt)
			if born < 0 and cnt > base and kind in ["row", "vorpal"]:
				born = tick
			if born >= 0 and (tick == born + 3 or tick == born + 10):
				await _save("%s_cast%d.png" % [pngp, 0 if tick == born + 3 else 1])
		await _save("%s_%s_%s_%d.png" % [pre.replace("user://", OS.get_user_data_dir() + "/"), e[0], "r" if facing > 0 else "l", n])
		n += 1
	for c in p.get_children():   # release the guard / hellfire hold
		if c is AlucardShield:
			c.script_hold = -1
	sp.script_b = -1
	for i in 360:
		await physics_frame
		peak = maxi(peak, _count(world))
	var left := _count(world) - base
	print(e[0], " facing ", facing, ": peak nodes ", peak - base, ", leftover after 6 s: ", left, ", dummy hits ", d.got)
	if left > 0:
		_list(world, p, d)
	world.queue_free()
	await physics_frame

func _check(ok: bool, e: Array, what: String) -> void:
	if not ok:
		print("WARN ", e[0], ": ", what, " refused")

func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c

func _list(n: Node, p: Node, d: Node) -> void:
	for k in n.get_children():
		if k.get_script() != null and k != d and not (k is Player):
			print("   left: ", k.get_path(), " ", k.get_script().resource_path.get_file())
		_list(k, p, d)

func _save(path: String) -> void:   # wait for the draw of the current tick, so a 0.1 s object is in the picture
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
