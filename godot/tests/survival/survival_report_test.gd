# Headless test: godot --headless --path godot --script res://tests/survival/survival_report_test.gd   (SURVIVAL.md "Hit report fields", roadmap M5/28)
# The attacker's side of the PvP hit report (player event 2, 0x824626f0): the hit spark at the reported point, then the damage number stacked 8 px per live popup;
# effect mode 2 shows only the spark. The contact point rides PVP_HIT through PvpTarget.last_hit_point.
extends SceneTree
var fails := 0

func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

class FakePlayer extends Node2D:
	var dead := false
	func body_rect() -> Rect2:
		return Rect2(position + Vector2(-10, -40), Vector2(20, 40))

func _count(parent: Node, cls) -> int:
	var n := 0
	for c in parent.get_children():
		if is_instance_of(c, cls):
			n += 1
	return n

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var victim := FakePlayer.new()
	victim.position = Vector2(300, 300)
	world.add_child(victim)
	await process_frame
	var n1 := Pvp.show_report(victim, Vector2(310, 280), 0x80000009, 0, 25)
	_ok("normal report: a spark and a damage number", n1 != null and _count(world, HitSpark) == 1 and _count(world, DamageNumber) == 1)
	var base_y := n1.position.y
	_ok("the number sits above the body centre", absf(n1.position.y - (victim.body_rect().get_center().y - 24.0)) < 0.01, str(n1.position))
	var n2 := Pvp.show_report(victim, Vector2(310, 280), 0x80000009, 0, 30)
	_ok("a second popup is stacked 8 px higher", n2 != null and absf((base_y - n2.position.y) - 8.0) < 0.01, str(n2.position))
	var n3 := Pvp.show_report(victim, null, 0, 0, 5)
	_ok("no hit point: number only, third popup 16 px up", n3 != null and absf((base_y - n3.position.y) - 16.0) < 0.01 and _count(world, HitSpark) == 2)
	var sparks := _count(world, HitSpark)
	var n4 := Pvp.show_report(victim, Vector2(310, 280), 0, 2, 40)
	_ok("mode 2: spark only, no number", n4 == null and _count(world, HitSpark) == sparks + 1 and _count(world, DamageNumber) == 3)
	_ok("a gone victim shows nothing", Pvp.show_report(null, Vector2.ZERO, 0, 0, 5) == null)
	# the contact point of the attack region goes into PVP_HIT
	var got: Array = []
	var pt := PvpTarget.create(victim, 1, func(slot: int, power: float, fl: int, sx: float) -> void: got.append([slot, power, fl, sx, PvpTarget.last_hit_point]))
	world.add_child(pt)
	pt.hit_from = Vector2(305, 270)
	pt.receive_hit(20.0, 0x80000009)
	_ok("PVP_HIT carries the attack region centre as the hit point", got.size() == 1 and got[0][4] == Vector2(305, 270), str(got))
	_ok("the static point is cleared after the send", PvpTarget.last_hit_point == Vector2.INF)
	print("survival_report_test: ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails else 0)
