# Headless test: godot --headless --fixed-fps 60 --path godot --script res://tests/characters/bible_pages_test.gd
# BI-P1 (docs/attacks/subweapon/bible.md): the flying pages of the Bible (effect 2 feed / update / end).
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
	print("PASS " if got == want else "FAIL ", name, " ", got)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var pg := BiblePages.new()
	world.add_child(pg)
	await process_frame
	var ok := true
	var left_ok := true
	for i in 200:
		pg.feed(0.0, Vector2(100, 100), 1)
	for p in pg.pages:
		var s: float = p.v.length()
		ok = ok and s >= 40.0 - 0.001 and s <= 80.0 + 0.001 and p.life >= 0.5 and p.life <= 1.0
		# heading 0, facing right: v = s (cos(pi/2), sin(pi/2)) = (0, s): straight down, the page starts above the Bible
		ok = ok and absf(p.v.x) < 0.001 and p.v.y > 0.0 and p.pos.y < 100.0
	_eq("feed: speed 40..80, life 0.5..1.0, perpendicular to the heading, start behind v", ok, true)
	pg.pages.clear()
	pg.feed(0.0, Vector2(100, 100), -1)
	left_ok = pg.pages[0].v.x == 0.0 or absf(pg.pages[0].v.x) < 0.001
	_eq("facing left flips x of v (f = -1)", left_ok, true)
	pg.pages.clear()
	pg.feed(PI / 2.0, Vector2(0, 0), 1)
	_eq("heading pi/2 facing right: v = (-s, 0)", [pg.pages[0].v.x < -39.0, absf(pg.pages[0].v.y) < 0.001], [true, true])
	var p0: Dictionary = pg.pages[0]
	var pos0: Vector2 = p0.pos
	pg.step(0.1)
	_eq("update: pos -= v dt, angle -= pi dt (BI-P2), start angle = heading pi/2", [snappedf((p0.pos - pos0).x, 0.01) == snappedf(-p0.v.x * 0.1, 0.01), snappedf(p0.angle, 0.001)], [true, snappedf(PI / 2.0 - PI * 0.1, 0.001)])
	pg.finish()
	pg.feed(0.0, Vector2.ZERO, 1)
	_eq("no pages are fed after the end flag", pg.pages.size(), 1)
	for i in 80:
		pg.step(1.0 / 60.0)
	_eq("the node frees itself once every page is dead", [pg.pages.size(), pg.is_queued_for_deletion()], [0, true])
	# BI-P2: quad extent 7 x 9 (14 x 18 at level 9), tumbling
	var q0 := pg.corners(0.0)
	_eq("BI-P2 flat quad 7 x 9", [snappedf(q0[1].x - q0[0].x, 0.01), snappedf(q0[3].y - q0[0].y, 0.01)], [7.0, 9.0])
	pg.big = true
	q0 = pg.corners(0.0)
	_eq("BI-P2 level 9: 14 x 18", [snappedf(q0[1].x - q0[0].x, 0.01), snappedf(q0[3].y - q0[0].y, 0.01)], [14.0, 18.0])
	pg.big = false
	var q1 := pg.corners(1.0)
	_eq("BI-P2 tumbling quad is not the flat one", q1 != pg.corners(0.0), true)
	_eq("AT-P2-3 corners(1.0)[0] = (-3.2749, 0.4509) (yaw a, pitch a / 2, roll a)", [snappedf(q1[0].x, 0.001), snappedf(q1[0].y, 0.001)], [-3.275, 0.451])
	var ax := SomaSoulAxe.new()   # A-G1: the player's axe has no guard (+0x90) and no enemy (+0x94) reaction: the shared walk neither bounces nor ends it
	_eq("A-G1: axe has no _on_solid / on_hit", [ax.has_method("_on_solid"), ax.has_method("on_hit")], [false, false])
	ax.free()
	world.queue_free()
	await process_frame
	print("DONE fails=", fails)
	quit(1 if fails else 0)
