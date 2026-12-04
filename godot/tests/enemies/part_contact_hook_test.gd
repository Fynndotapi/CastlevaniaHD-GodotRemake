# Headless test: godot --headless --path godot --script res://tests/enemies/part_contact_hook_test.gd
# PH-1..PH-5 (docs/ENEMY_AI.md "Part integrator and the part-contact hook vt+0xa4"): EnemyParts.step (shared resolver + contact flag), White Dragon head pieces
# (SE 0x72 + the +0xfcf8 counter on contacts, death ends at 2), Zombie (parts other than 3 / 5 / 6 vanish at the first contact), Bone Pillar (skull piece stops).
extends SceneTree
var t := TestHarness.new(self)
const DT := 1.0 / 60.0

func _grid(floor_row: int, ceil_row := -1) -> StageHit:
	var h := StageHit.new()
	h.w = 120
	h.h = 40
	h.data.resize(120 * 40 * 2)
	for x in 120:
		for y in 40:
			h.data[(y * 120 + x) * 2] = 0
			var solid := y >= floor_row or (ceil_row >= 0 and y <= ceil_row)
			h.data[(y * 120 + x) * 2 + 1] = 3 if solid else 0
	return h

func _load(dir: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s/enemy.json" % dir))

func _init() -> void:
	SePlayer.enabled = false
	# shared resolver: falls under gravity with no contact, bounces x restitution on the floor, flags the contact, rests below 1 px/s
	var h := _grid(13)   # floor top y 208
	var r := EnemyParts.step(h, Vector2(500, 100), Vector2(0, 100), 1.0, 0.5, 400.0, DT)
	t.check("EnemyParts: free fall, no contact", not r.contact and r.vel.y > 100.0)
	r = EnemyParts.step(h, Vector2(500, 207.5), Vector2(0, 100), 1.0, 0.5, 400.0, DT)
	t.check("EnemyParts: floor contact reflects x restitution and flags it", r.contact and absf(r.vel.y + 50.0) < 0.001 and absf(r.spin - 0.5) < 0.001, str(r))
	r = EnemyParts.step(h, Vector2(500, 207.99), Vector2(0, 1.0), 1.0, 0.5, 400.0, DT)
	t.check("EnemyParts: restitution x |v| < 1 stops it (v = 0, spin = 0), still a contact", r.contact and r.vel == Vector2.ZERO and r.spin == 0.0)
	# White Dragon: head flung into a 64 px high room ends after ceiling + floor (2 contacts), not by the 3 s guard
	var tgt := Node2D.new()
	tgt.position = Vector2(1500, 300)
	root.add_child(tgt)
	var d := EnemyWhiteDragon.new()
	d.position = Vector2(800, 300)
	d.facing = 1
	root.add_child(d)
	d.setup("res://assets/enemies/wdrag", _load("wdrag"), tgt)
	await physics_frame
	await physics_frame
	d.kill()
	await physics_frame
	var c: Vector2 = d._head_c
	var fr := int(c.y / 16.0) + 2
	d.hit = _grid(fr, fr - 5)   # free rows fr-4 .. fr-1 = 64 px around the head
	d.hits = 0
	var n := 0
	while n < 150 and not d.removed:
		await physics_frame
		n += 1
	t.check("White Dragon: the head piece's contacts count (+0xfcf8 >= 2)", d.hits >= 2, "hits %d" % d.hits)
	t.check("White Dragon: death ends after the two contacts, well before the 3 s guard", d.removed and n < 150, "frames %d" % n)
	var d2 := EnemyWhiteDragon.new()
	d2.position = Vector2(800, 300)
	root.add_child(d2)
	d2.setup("res://assets/enemies/wdrag", _load("wdrag"), tgt)
	await physics_frame
	await physics_frame
	d2.hit = null
	d2.receive_hit(1.0)
	t.check("White Dragon: a hit no longer counts (+0xfcf8 stays 0)", d2.hits == 0 and d2.hp > 0.0)
	# Zombie: parts other than 3 / 5 / 6 vanish at the first contact
	var z := EnemyZombie.new()
	z.position = Vector2(500, 200)
	z.hit = _grid(13)
	z.is_solid = z.hit.point
	root.add_child(z)
	z.setup("res://assets/enemies/zombi", _load("zombi"), tgt)
	await physics_frame
	z.kill()
	for i in 60:
		await physics_frame
	var ok := z.parts.size() == 7
	var vanished := 0
	var kept := 0
	for i in z.parts.size():
		var p: Array = z.parts[i]
		if int(p[6]) > 0 and i != 3 and i != 5 and i != 6:
			if int(p[3]) == 0 and (p[0] as Sprite2D).modulate.a == 0.0:
				vanished += 1
		if (i == 3 or i == 5 or i == 6) and int(p[3]) > 0:
			kept += 1
	t.check("Zombie: parts 0 1 2 4 that touched the floor vanished at once", ok and vanished >= 1, "vanished %d" % vanished)
	t.check("Zombie: parts 3 5 6 are untouched by the hook", kept >= 1 or z.removed)
	# Bone Pillar: the skull piece stops at its first contact
	var b := EnemyBonePillar.new()
	b.position = Vector2(700, 150)
	b.hit = _grid(13)
	b.is_solid = b.hit.point
	root.add_child(b)
	b.setup("res://assets/enemies/honeb", _load("honeb"), tgt)
	await physics_frame
	b.kill()
	var stopped := false
	for i in 120:
		await physics_frame
		for p in b.parts:
			if int(p[4]) > 0 and p[1] == Vector2.ZERO:
				stopped = true
	t.check("Bone Pillar: a piece stops at its first contact (no bounce)", stopped)
	t.finish()
