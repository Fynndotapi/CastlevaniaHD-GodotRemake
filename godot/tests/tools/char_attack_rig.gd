## Shared rig of the step-12 render tools and free tests of Maria / Yoko (M2/22): a floor, a hit-point dummy at x 480, one character built through its kit with
## every attack reachable by a call. Used by maria_yoko_attacks_render.gd and maria_yoko_attacks_free_test.gd (preload, no class_name).
extends RefCounted

const FLOOR := 480
const DUMMY_X := 480.0

class Dummy extends Node2D:
	var hp := 1000000.0
	var removed := false
	var hits := 0
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -48), Vector2(16, 48))]
	func receive_hit(power: float, _flags := 0) -> float:
		hits += 1
		return power
	func target_point() -> Vector2:
		return position + Vector2(0, -24)

## char_id 9 Maria / 8 Yoko. Returns {world, p, save, dummy}; the player is already in the tree and settled one frame is the caller's job.
static func make(tree_root: Node, char_id: int, facing: int, with_dummy := true) -> Dictionary:
	var world := Node2D.new()
	tree_root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var kit := CharacterRegistry.kit(char_id)
	var p := Player.new()
	p.def = kit.player_def()
	p.hit = h
	p.use_script = true
	var x := 300.0 if facing > 0 else 660.0
	p.fx = x; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(x, FLOOR)
	p.facing = facing
	world.add_child(p)
	var save := SaveData.new()
	var so := StageObjects.new()   # the stage hit grid reaches the shots (tile / floor probes) through the spell host
	so.hit = h
	kit.build(p, so, save)
	p.mp = 200.0; p.max_mp = 200.0
	var d: Dummy = null
	if with_dummy:
		d = Dummy.new()
		d.position = Vector2(DUMMY_X, FLOOR)
		var m := ColorRect.new()
		m.color = Color(1, 0, 0, 0.35)
		m.position = Vector2(-8, -48)
		m.size = Vector2(16, 48)
		d.add_child(m)
		world.add_child(d)
		if p.attack != null:
			p.attack.enemies = [d]
		var sp = p.soul
		if sp != null:
			sp.enemies = [d]
	if p.soul != null:
		p.soul.world = world
	return {"world": world, "p": p, "save": save, "dummy": d}

## The attack list of a character: [label, kind, id] (kind: "x" the X hand, "b" a B-slot spell of id, "rb" the RB skill).
static func attacks(char_id: int) -> Array:
	if char_id == 7:   # Charlotte's book swing (tome, weapon type 16): the id of an "x" entry is the stance 0 stand / 1 crouch / 2 air
		return [["tome_stand", "x", 0], ["tome_crouch", "x", 1], ["tome_air", "x", 2]]
	if char_id == 6:   # Shanoa's X hand (Confodere, weapon states 0x17 / 0x18 / 0x19 of the glyph group)
		return [["glyph_stand", "x", 0], ["glyph_crouch", "x", 1], ["glyph_air", "x", 2]]
	if char_id == 9:
		return [["doves", "x", 0], ["qing_long", "b", 2211], ["zhu_que", "b", 2212], ["bai_hu", "b", 2213], ["hymn", "b", 2215], ["xuan_wu", "rb", 0]]
	return [["staff", "x", 0], ["holy_flames", "b", 2161], ["blue_splash", "b", 2162], ["holy_lightning", "b", 2163]]

## Start one attack at level lvl; returns whether it was accepted.
static func cast(rig: Dictionary, kind: String, id: int, lvl: int) -> bool:
	var p: Player = rig.p
	var save: SaveData = rig.save
	match kind:
		"x":
			return p.attack.request(0)
		"rb":
			var rb = p.skill
			rb.script_press = true
			rb.script_held = true
			return true
		_:
			var sp = p.soul
			save.set_count(id, lvl)
			sp.spells = [id, 0, 0, 0]
			return sp.request(CharacterSpells.SLOT_B)

## Put the caster in the stance of an "x" entry (0 stand, 1 crouch: hold down, 2 air): call it twice, `last` false while the settle frames still run, true on the frame before the cast.
static func stance(rig: Dictionary, st: int, last: bool) -> void:
	var p: Player = rig.p
	if st == 1 and not last:
		p.script_in = Vector3(0, 0, 1)
	if st == 2 and last:
		p.on_ground = false
		p.fy = FLOOR - 40.0
		p.position.y = p.fy
