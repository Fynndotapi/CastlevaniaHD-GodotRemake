# Headless test: godot --headless --path godot --script res://tests/enemies/une_test.gd   (docs/enemies/sf_une.md, roadmap M4/01)
extends SceneTree
var th := TestHarness.new(self)

func _make(target: Node2D) -> EnemyUne:
	var u := EnemyUne.new()
	u.position = Vector2(400, 300)
	u.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	root.add_child(u)
	u.setup("res://assets/enemies/sf_une", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sf_une/enemy.json")), target)
	return u

func _fx_count() -> int:
	var n := 0
	for c in root.get_children():
		if c is FxBurst or c is FxBlob or c is FxSprite:
			n += 1
	return n

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(700, 300)
	root.add_child(target)
	var u := _make(target)
	for i in 30: await physics_frame
	th.check("player 300 px away: stays hidden as the bud (frame 0)", u.state == EnemyUne.S_HIDDEN and u.spr.animation == &"f000", "%d %s" % [u.state, u.spr.animation])
	th.check("the bud has a box", u.hurt_boxes().size() == 1)
	target.position = Vector2(400 + 120, 300 - 20)
	await physics_frame
	await physics_frame
	th.check("within 128 x 64: sprouts", u.state >= EnemyUne.S_SPROUT)
	var sprout_frames := 0
	for i in 120:
		await physics_frame
		if u.spr.animation == &"a000": sprout_frames += 1
		if u.state == EnemyUne.S_BITE: break
	th.check("sprout anim A_UNE0 once (20 ticks), then the bite loop A_UNE1", u.state == EnemyUne.S_BITE and u.spr.animation == &"a001" and sprout_frames >= 15 and sprout_frames <= 26, str(sprout_frames))
	for i in 60: await physics_frame
	th.check("keeps biting in place", u.state == EnemyUne.S_BITE and u.position == Vector2(400, 300))
	var w := Rect2(u.contact_boxes()[0].position, Vector2(4, 4))
	th.check("contact damage while biting", u.contact_damage(w, 0, 0, 100) > 0.0)
	# a hit wakes a hidden Une
	target.position = Vector2(2000, 300)
	var u2 := _make(target)
	u2.position = Vector2(800, 300)
	for i in 5: await physics_frame
	u2.max_hp = 50.0
	u2.hp = 50.0
	u2.receive_hit(1.0)
	await physics_frame
	await physics_frame
	th.check("a hit wakes it", u2.state >= EnemyUne.S_SPROUT)
	u.receive_hit(9999.0)
	th.check("death", u.state == EnemyUne.S_DEAD)
	th.check("death spawns the debris and puff emitters", _fx_count() >= 2, str(_fx_count()))
	for i in 20: await physics_frame
	th.check("fading", u.modulate.a < 1.0 and not u.removed, str(u.modulate.a))
	for i in 30: await physics_frame
	th.check("gone after 0.5 s", u.removed and not u.visible)
	u.queue_free()
	for i in 360: await physics_frame
	th.check("the effects free themselves after the Une is gone", _fx_count() == 0, str(_fx_count()))
	th.finish()
