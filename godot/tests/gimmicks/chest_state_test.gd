# Headless test: godot --headless --path godot --script res://tests/gimmicks/chest_state_test.gd
# treasureBox state machine (docs/gimmicks/treasureBox.md, Opus checklist run 1 fix list 1-8): boss chest hidden / fade 2 s / fall 200 cap 400,
# body-box prompt, SE 0x24 on every open, delivery after the open anim, chest item SE table, display pickup, glint, open_end.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _stub(body: Rect2) -> Node2D:   # player stand-in with a body box (Player.body_rect) and the fields Pickup.apply reads
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar body := Rect2()\nvar gold := 0\nvar mp := 0.0\nvar max_mp := 100.0\nvar mp_recovery := 0.0\nvar inventory := []\nvar dead := false\nfunc body_rect() -> Rect2:\n\treturn Rect2(position + body.position, body.size)\n"
	s.reload()
	var n: Node2D = s.new()
	n.body = body
	return n

func _chest(so: Node, type: int, x := 200, y := 100, pairs := []) -> GimmickChest:
	var o := {"x": x, "y": y, "mode": 0, "fields": {"type": type, "p1": 0, "p2": -1, "p3": -1, "pairs": pairs}}
	return GimmickChest.add_to(so, o)

func _init() -> void:
	GameInput.setup()
	var so := StageObjects.new()
	root.add_child(so)
	so.players = []
	await physics_frame   # inside _init the tree is not running yet (is_inside_tree is false)

	# --- boss chest (type 4): placed y kept, hidden, fall target = the given floor
	var b := _chest(so, GimmickChest.BOSS, 200, 100)
	b.fall_target = 132.0
	_check("type 4: position stays as placed (in the air), hidden", b.position == Vector2(200, 100) and b.state == GimmickChest.S_HIDDEN and not b.visible)
	var p := _stub(Rect2(-4, -44, 8, 43))
	root.add_child(p)
	p.position = Vector2(200, 131)
	_check("hidden: not openable, no press target", not b.try_open(p))
	b.appear()
	_check("appear: state 3, visible, alpha 0", b.state == GimmickChest.S_FADE and b.visible and b.modulate.a == 0.0)
	b.step(1.0)
	_check("fade: alpha = int(127.5 t) / 255 at 1.0 s", absf(b.modulate.a - 127.0 / 255.0) < 0.002, str(b.modulate.a))
	_check("fade: still in the air, not openable", b.position.y == 100.0 and not b.try_open(p) and b.falling())
	b.step(0.99)
	_check("fade: 1.99 s still state 3", b.state == GimmickChest.S_FADE)
	b.step(0.02)
	_check("fade: 2.0 s alpha 255, state 4 (fall)", b.state == GimmickChest.S_FALL and b.modulate.a == 1.0)
	var t := 0.0
	while b.state == GimmickChest.S_FALL and t < 5.0:
		b.step(1.0 / 600.0)
		t += 1.0 / 600.0
	_check("fall 200 px/s^2: 32 px take sqrt(32 / 100) s", absf(t - sqrt(32.0 / 100.0)) < 0.02, str(t))
	_check("landed on the target, closed, openable state", b.position.y == 132.0 and b.state == GimmickChest.S_CLOSED and not b.dormant)
	var far := _chest(so, GimmickChest.BOSS, 400, 0)
	far.fall_target = 1500.0
	far.appear()
	far.step(2.0)
	var vmax := 0.0
	for i in 3000:
		var y0 := far.position.y
		far.step(0.01)
		vmax = maxf(vmax, (far.position.y - y0) / 0.01)
		if far.state != GimmickChest.S_FALL:
			break
	_check("fall speed capped at 400", vmax <= 400.5 and vmax > 399.0, str(vmax))

	# --- body-box prompt (not the feet point)
	var c := _chest(so, 0, 600, 200)
	c.players = [p]
	p.position = Vector2(600 + 29, 200)   # feet 3 px outside x + 26, body box (-4..4) still overlaps
	_check("body box overlapping the area reaches the chest (feet point does not)", c.reaches(p) and not c.in_area(p.position))
	p.position = Vector2(600 + 40, 200)
	_check("body box clear of the area: no reach", not c.reaches(p))
	p.position = Vector2(600, 200)
	p.dead = true
	_check("a dead player does not reach it", not c.reaches(p))
	p.dead = false

	# --- open: SE 0x24, delivery after the open anim, then open_end 3 s, then done
	var open_len := c._anim_len(1)
	_check("open anim has a length (OPD loaded)", open_len > 1.0, str(open_len))
	SePlayer.played.clear()
	p.position = Vector2(600, 199)
	_check("open", c.try_open(p))
	_check("SE 0x24 on the open", SePlayer.cue(0x24) in SePlayer.played and c.state == GimmickChest.S_OPENING)
	var item := c.item
	var got := func() -> bool: return p.gold > 0 or p.inventory.size() > 0 or p.mp > 0.0
	_check("item not delivered before the open anim has ended", not got.call())
	c.step(open_len - 0.05)
	_check("still opening 0.05 s before the end", c.state == GimmickChest.S_OPENING and not got.call())
	var pickups_before := so.get_children().filter(func(n): return n is Pickup).size()
	SePlayer.played.clear()
	c.step(0.1)
	_check("delivered when the anim has ended", got.call() or item == 0, str(item))
	_check("state 7 (open_end)", c.state == GimmickChest.S_OPEN_END)
	_check("chest item SE (table, not the pickup table)", SePlayer.cue(GimmickChest.chest_se(item)) in SePlayer.played, str(GimmickChest.chest_se(item)))
	var pks := so.get_children().filter(func(n): return n is Pickup)
	_check("display pickup from (x, y - 16), flag 8", pks.size() == pickups_before + 1 and pks[-1].flags == 8 and pks[-1].position == Vector2(600, 184), str(pks[-1].position if not pks.is_empty() else null))
	c.step(2.9)
	_check("open_end 2.9 s: still state 7", c.state == GimmickChest.S_OPEN_END)
	c.step(0.2)
	_check("after 3.0 s: state 9", c.state == GimmickChest.S_DONE)

	# --- item SE table
	var ids := {4: 0x124, 52: 0x27, 552: 0x27, 1552: 0x29, 1652: 0x29, 2222: 0x29, 2322: 0x26, 0x29: 0x26, 7322: 0x26}
	var ok := true
	for id in ids:
		ok = ok and GimmickChest.chest_se(id) == ids[id]
	_check("chest SE: money 0x124, cat 3-4 0x27, 5-12 0x29, else 0x26", ok)

	# --- display pickup: rises 30 px, flickers, fades, freed at 2.5 s, never collected
	var gold0: int = p.gold
	var d := Pickup.new()
	d.id = 4
	d.flags = 8
	d.position = Vector2(50, 50)
	d.players = [p]
	root.add_child(d)
	p.position = Vector2(50, 60)
	for i in 30:
		d._physics_process(1.0 / 60.0)
	_check("display pickup rose toward 30 px and is not collected", d.position.y < 50.0 and d.position.y > 20.0 and not d.done and p.gold == gold0, str(d.position.y))
	var alphas := {}
	for i in 20:
		d._physics_process(1.0 / 60.0)
		alphas[snappedf(d.modulate.a, 0.01)] = true
	_check("alpha flickers 1 / 0.5", alphas.has(1.0) and alphas.has(0.5))
	for i in 130:
		d._physics_process(1.0 / 60.0)
	_check("freed at 2.5 s", d.done)

	# --- glint: 3.0 s wait, 0.05 s toggles for 0.2 s, back to the first palette
	var g := _chest(so, 2, 800, 300)
	_check("glint palette pair per type", GimmickChest.PALETTE_GLINT == [6, 5, 5, 5, 5, 5, 6])
	g.step(2.99)
	_check("no glint before 3.0 s", not g.glint_palette)
	g.step(0.02)
	_check("3.0 s: glint palette", g.glint_palette)
	g.step(0.05)
	_check("0.05 s later: first palette again", not g.glint_palette)
	g.step(0.05)
	_check("0.1 s: glint palette", g.glint_palette)
	g.step(0.1)
	_check("0.2 s: back to the first palette, wait restarts", not g.glint_palette)
	g.step(3.05)
	_check("second glint after another 3.0 s", g.glint_palette)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
