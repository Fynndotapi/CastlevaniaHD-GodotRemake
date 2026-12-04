# Headless test: godot --headless --path godot --script res://tests/gimmicks/iron_maiden_test.gd   (docs/gimmicks/ironMaiden.md)
# Exe rules of the iron maiden: a standing player in the 16 x 32 base rect is held, pulled to the maiden x in 0.27 s, hidden and immune, released
# at 0.35 x the open anim with direct damage max HP x 0.4 + 0.5 (Hard: max HP + 0.5); a crouching player is not taken; a sealed maiden traps
# nobody; the Puppet Master's request (0x211) takes the player from anywhere and answers 0x212; the player is freed when the maiden is removed.
extends SceneTree
var th := TestHarness.new(self)
const STUB := """extends Node2D
var held_by: Node = null
var in_maiden := false
var dead := false
var max_hp := 300.0
var hp := 300.0
var crouch := false
var damage = null
func low_posture() -> bool: return crouch
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -40), Vector2(8, 39))
"""
const DMG := """extends RefCounted
var p
var taken := 0.0
func drain(d: float) -> bool:
	taken += d
	p.hp -= d
	return false
"""


class Boss extends Node:
	var msgs: Array = []
	func maiden_message(c: int) -> void: msgs.append(c)

func _player(gs: GDScript, ds: GDScript, at: Vector2) -> Node2D:
	var p: Node2D = gs.new()
	p.position = at
	root.add_child(p)
	var d = ds.new()
	d.p = p
	p.damage = d
	return p

func _maiden(params: Array) -> GimmickIronMaiden:
	var holder := Node2D.new()
	holder.set_script(null)
	root.add_child(holder)
	var so := Node2D.new()
	root.add_child(so)
	var m := GimmickIronMaiden.new()
	m.param0 = int(params[0])
	m.boss_room = int(params[1]) != 0
	m.position = Vector2(300, 300)
	so.add_child(m)
	m._make_sprites()
	return m

func _run(m: GimmickIronMaiden, players: Array, secs: float, cond := Callable()) -> bool:
	for i in int(secs * 60.0):
		m.update(1.0 / 60.0, players)
		if cond.is_valid() and cond.call():
			return true
	return false

func _init() -> void:
	SePlayer.enabled = false
	var gs := GDScript.new(); gs.source_code = STUB; gs.reload()
	var ds := GDScript.new(); ds.source_code = DMG; ds.reload()
	# walk-in trap
	var m := _maiden([0, 0])
	var p := _player(gs, ds, Vector2(305, 300))
	_run(m, [p], 0.05)
	th.check("standing player in the base rect is held", p.held_by == m and m.state == 3, str(m.state))
	th.check("pulled to the maiden x and hidden after 0.27 s", _run(m, [p], 0.5, func(): return p.in_maiden) and is_equal_approx(p.position.x, 300.0) and not p.visible, str(p.position))
	th.check("door closed: state 4 then 5", _run(m, [p], 2.0, func(): return m.state == 5))
	var ln: float = m._anim_len(3)
	var frames := 0
	while p.held_by != null and frames < 600:
		m.update(1.0 / 60.0, [p])
		frames += 1
	th.check("fix 3: released at 0.35 x the open anim (RELEASE_K 0.35, length (ticks - 1) / 59.94)", GimmickIronMaiden.RELEASE_K == 0.35 and absf(float(frames) / 60.0 - 0.35 * ln) < 0.04, "%.3f vs %.3f" % [frames / 60.0, 0.35 * ln])
	var f2 := 0
	while m.state == 5 and f2 < 600:
		m.update(1.0 / 60.0, [p])
		f2 += 1
	th.check("fix 3: state 5 ends at the door anim end", absf(float(frames + f2) / 60.0 - ln) < 0.04, "%.3f vs %.3f" % [(frames + f2) / 60.0, ln])
	th.check("released with damage 300 x 0.4 + 0.5 = 120", p.held_by == null and p.damage.taken == 120.0 and not p.in_maiden and p.visible, str(p.damage.taken))
	th.check("back to idle (2)", _run(m, [p], 4.0, func(): return m.state == 2), str(m.state))
	# crouching player is not taken
	p.position = Vector2(500, 300)
	var c := _player(gs, ds, Vector2(300, 300))
	c.crouch = true
	_run(m, [c], 0.2)
	th.check("crouching player not taken", c.held_by == null and m.state == 2)
	c.crouch = false
	c.position = Vector2(600, 300)
	# Hard: max HP + 0.5
	var mh := _maiden([0, 0])
	mh.hard = true
	var ph := _player(gs, ds, Vector2(300, 300))
	_run(mh, [ph], 8.0, func(): return ph.damage.taken > 0.0)
	th.check("Hard: damage = max HP (300)", ph.damage.taken == 300.0, str(ph.damage.taken))
	# sealed by a box
	var ms := _maiden([0, 0])
	ms.box_on_top = func(_p) -> bool: return true
	var pss := _player(gs, ds, Vector2(300, 300))
	_run(ms, [pss], 0.3)
	th.check("a PushBox on top seals it", pss.held_by == null and ms.sealed)
	# fix 2: add_to wires box_on_top to the stage's PushBoxes (0x82395468: points x - 22 / x / x + 22 at y - 16)
	var sw := StageObjects.new()
	root.add_child(sw)
	var mw := GimmickIronMaiden.add_to(sw, {"x": 300, "y": 300, "params": [1, 0]})
	th.check("maiden wired to the stage: no crate -> not sealed", mw.box_on_top.is_valid() and not mw.box_on_top.call(mw.position))
	var crate := GimmickPushBox.add_to(sw, {"x": 300, "y": 300, "index": 1, "params": []})
	th.check("crate on the maiden -> sealed", mw.box_on_top.call(mw.position))
	crate.position = Vector2(300 + 22 + 16 + 4, 300)   # its left edge 342 > 322 + 0: just out of the x + 22 point
	th.check("crate beside the maiden (out of the three points) -> not sealed", not mw.box_on_top.call(mw.position), str(crate.rect()))
	crate.position = Vector2(300 + 22 + 16 - 1, 300)   # covers the x + 22 point
	th.check("crate covering only the x + 22 point -> sealed", mw.box_on_top.call(mw.position))
	crate.position = Vector2(300, 400)   # a floor lower: y - 16 = 284 is above the crate rect 368..400
	th.check("crate below the y - 16 line -> not sealed", not mw.box_on_top.call(mw.position))
	# boss request from anywhere
	var mb := _maiden([0, 1])
	var b := Boss.new()
	root.add_child(b)
	mb.boss = b
	var pb := _player(gs, ds, Vector2(900, 100))
	mb.boss_request(pb)
	th.check("boss request: player taken from anywhere, 0x212 answered, hidden where it stands (the Puppet Master's doll falls from that spot)", _run(mb, [], 2.0, func(): return b.msgs.has(1)) and pb.in_maiden and is_equal_approx(pb.position.x, 900.0), str(b.msgs, pb.position))
	_run(mb, [], 3.0, func(): return is_equal_approx(pb.position.x, 300.0))
	th.check("boss request: placed at the maiden when the door anim ends", is_equal_approx(pb.position.x, 300.0), str(pb.position))
	th.check("boss path releases with damage", _run(mb, [], 6.0, func(): return pb.damage.taken > 0.0), str(pb.damage.taken))
	# removed while holding: the player is freed
	var mr := _maiden([0, 0])
	var pr := _player(gs, ds, Vector2(300, 300))
	_run(mr, [pr], 0.6)
	mr.queue_free()
	await process_frame
	await process_frame
	th.check("maiden removed: the held player is freed and shown", pr.held_by == null and not pr.in_maiden and pr.visible)
	th.finish()
