# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/enemies/gergoth_hit_part_test.gd   (roadmap M7/02)
# Every damage source passes the first hurt box index it overlaps (HitCheck.first_hurt / mark_part), so Gergoth's leg rules (docs/enemies/gergoth.md "Leg hit")
# apply to weapon swings (CharacterAttack._apply_boxes: also thrown / cast / art / Alucard paths), shots (CharacterSpells: souls, subweapons), the Soma Guardian bats.
extends SceneTree
var fails := 0
const BODY := Rect2(0, 0, 40, 40)
const LEGA := Rect2(100, 0, 40, 40)   # pts8 #1
const LEGB := Rect2(200, 0, 40, 40)   # pts8 #5

# Seven boxes like the real one; the others sit far away so a probe only ever overlaps one.
class StubGergoth extends EnemyGergoth:
	func hurt_boxes() -> Array:
		return [BODY, LEGA, Rect2(1000, 0, 4, 4), Rect2(1100, 0, 4, 4), Rect2(1200, 0, 4, 4), LEGB, Rect2(1300, 0, 4, 4)]
	func contact_boxes() -> Array:
		return hurt_boxes()

class PlayerStub extends Node2D:
	var facing := 1

class Shot extends Node2D:
	var dead := false
	var power := 60.0
	var box := Rect2()
	func hit_rects() -> Array:
		return [box]

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _gergoth(world: Node) -> StubGergoth:
	var g := StubGergoth.new()
	g.max_hp = 1200.0
	g.hp = 1200.0
	g.broken = true   # no phase-rule clamp
	g._init_legs()
	world.add_child(g)
	return g

func _dmg(g: StubGergoth, f: Callable) -> float:
	var h := g.hp
	f.call()
	return h - g.hp

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var g := _gergoth(world)
	_check("helper: first overlapped box index", HitCheck.first_hurt([Rect2(110, 10, 4, 4)], g.hurt_boxes()) == 1 and HitCheck.first_hurt([Rect2(500, 0, 4, 4)], g.hurt_boxes()) == -1)
	_check("helper: first of several, in box order", HitCheck.first_hurt([Rect2(0, 0, 300, 10)], g.hurt_boxes()) == 0)
	# body reference
	var body := _dmg(g, func(): g.receive_hit(60.0))
	_check("body hit deals damage", body > 0.0, str(body))

	# --- shots (CharacterSpells: soul bullets, subweapons)
	var sp := CharacterSpells.new()
	var pl := PlayerStub.new()
	world.add_child(pl)
	world.add_child(sp)
	sp.setup(pl, world, [g], null)
	var shot_leg := func(box: Rect2) -> float:
		var s := Shot.new()
		s.box = box
		s.power = 60.0
		world.add_child(s)
		sp.rehit.clear()
		sp.shots = [s]
		return _dmg(g, func(): sp._physics_process(1.0 / 60.0))
	var d_body: float = shot_leg.call(Rect2(10, 10, 4, 4))
	_check("shot on the body: full damage", absf(d_body - body) <= 0.01, "%s vs %s" % [d_body, body])
	var armour0 := g.armour_a
	var d_leg: float = shot_leg.call(Rect2(110, 10, 4, 4))
	_check("shot on leg A: about half, off leg A's pool", d_leg > 0.0 and absf(d_leg - body * 0.5) <= 1.5 and g.armour_a == armour0 - d_leg and g.armour_b == armour0, "%s %s" % [d_leg, g.armour_a])
	var d_legb: float = shot_leg.call(Rect2(210, 10, 4, 4))
	_check("shot on leg B: about half, off leg B's pool", absf(d_legb - body * 0.5) <= 1.5 and g.armour_b == armour0 - d_legb)

	# --- weapon swing / thrown / cast / art all end in CharacterAttack._apply_boxes
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	var p := Player.new()
	p.def = load("res://characters/jonathan/jonathan.tres")
	p.hit = h
	p.use_script = true
	p.fx = 20.0; p.fy = 100.0
	world.add_child(p)
	var atk := JonathanAttack.new()
	p.add_child(atk)
	atk.setup_jonathan(p, null, p.def, SaveData.new())
	atk.enemies = [g]
	await physics_frame
	var swing := func(box: Rect2) -> float:
		atk.rehit.clear()
		return _dmg(g, func(): atk._apply_boxes([box], {}))
	var s_body: float = swing.call(Rect2(10, 10, 4, 4))
	var a1 := g.armour_a
	var s_leg: float = swing.call(Rect2(110, 10, 4, 4))
	_check("swing on leg A: about half of the body swing", s_body > 0.0 and absf(s_leg - s_body * 0.5) <= 1.5 and g.armour_a == a1 - s_leg, "%s vs %s" % [s_leg, s_body])
	# --- a swing that touches body and leg takes the first box (the body): no leg rule
	var both: float = swing.call(Rect2(0, 0, 300, 10))
	_check("swing over body and leg: first box (body) counts", absf(both - s_body) <= 0.01, "%s vs %s" % [both, s_body])

	# --- fixed-% hit on a leg is not halved
	var pct := _dmg(g, func():
		HitCheck.mark_part(g, EnemyGergoth.LEG_B)
		g.receive_hit(1.0, CvDamage.FLAG_PERCENT))
	var pct_body := _dmg(g, func(): g.receive_hit(1.0, CvDamage.FLAG_PERCENT))
	_check("fixed-% hit on a leg is not halved", absf(pct - pct_body) <= 0.01 and pct > 0.0, "%s vs %s" % [pct, pct_body])

	# --- legs broken: x4 for every source
	g._break_legs()
	var g_body := _dmg(g, func(): g.receive_hit(60.0))
	var k_leg: float = swing.call(Rect2(210, 10, 4, 4))
	_check("swing on a broken leg: about 2x body (half x4)", absf(k_leg - s_body * 2.0) <= 0.1, "%s vs %s" % [k_leg, s_body])
	var sh_leg: float = shot_leg.call(Rect2(110, 10, 4, 4))
	_check("shot on a broken leg: about 2x body", absf(sh_leg - g_body * 2.0) <= 3.0, "%s vs %s" % [sh_leg, g_body])

	# --- mark_part ignores enemies without hit_part and negative indices
	var plain := Node2D.new()
	HitCheck.mark_part(plain, 3)
	HitCheck.mark_part(g, -1)
	_check("mark_part: no property / -1 are no-ops", g.hit_part == -1)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
