# Headless: godot --headless --path godot --script res://tests/gimmicks/candle_rebirth_test.gd
# candleRebirth (docs/gimmicks/candleRebirth.md): the candle stands again 10 s after each break until it has been broken more than p2 times; then the drop roll
# (default item 7 at 500 per mille, or p3 / p4); no re-arm after the limit; an unlimited candle (p2 < 0) never rolls.
extends SceneTree
var th := TestHarness.new(self)


func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await th.setup()
	var pl := Player.new()
	pl.hit = StageHit.load_bin("res://assets/stage00_03/stage00_03_hit.bin")
	pl.position = Vector2(-1000, -1000)
	root.add_child(pl)
	var so := StageObjects.new()
	so.players = [pl]
	so.hit = StageHit.load_bin("res://assets/stage00_03/stage00_03_hit.bin")
	root.add_child(so)
	# group 2 (floor), variant 0, limit 1, item packed 13 << 16 | 55, chance 1000 (always)
	var g := so._add_candle_rebirth({"x": 100, "y": 100, "params": [2, 0, 1, (13 << 16) | 55, 1000]})
	var c = g.candle
	th.check("setItem packing: category 13 base 2321 + 55 = 2376", GimmickCandleRebirth.item_of((13 << 16) | 55) == 2376)
	th.check("break limit 1, chance 1000, item 2376", g.limit == 1 and g.chance == 1000 and g.item_id == 2376)
	th.check("break 1: broken, no roll yet, re-arm pending", c.take_hit(10.0, pl) and c.broken and g.count == 1 and g.rearm and g.state == 4)
	await _frames(300)
	th.check("still broken at 5 s", c.broken)
	await _frames(320)
	th.check("back after 10 s: standing, breakable again", not c.broken and c.visible and g.state == 1 and c.is_in_group("breakables"), str(g.clock))
	var got := []
	g.rolled.connect(func(d, id): got.append([d, id]))
	th.check("break 2 (count 2 > limit 1): roll fired, no re-arm", c.take_hit(10.0, pl) and g.count == 2 and not g.rearm and got == [[true, 2376]], str(got))
	await _frames(700)
	th.check("after the limit it stays broken (dead)", c.broken and g.dead)
	# default roll: no p3 / p4 -> 500 per mille and item 7
	var g2 := so._add_candle_rebirth({"x": 200, "y": 100, "params": [2, 0, 0]})
	th.check("short params: defaults 500 per mille, item 7", g2.chance == -1 and g2.item_id == -1)
	var tally := {"hits": 0, "id7": true}
	g2.rolled.connect(func(d, id):
		if d:
			tally.hits += 1
			tally.id7 = tally.id7 and id == 7)
	for i in 400:
		g2._roll()
	var hits: int = tally.hits
	th.check("default drop id 7", tally.id7)
	th.check("default chance about 50 %", hits > 140 and hits < 260, str(hits))
	# unlimited candle (p2 = -1): re-arms forever, never rolls
	var g3 := so._add_candle_rebirth({"x": 300, "y": 100, "params": [2, 0, 4294967295]})
	var c3 = g3.candle
	var rolls := []
	g3.rolled.connect(func(d, id): rolls.append(d))
	for k in 2:
		c3.take_hit(10.0, pl)
		await _frames(620)
	th.check("p2 = -1: re-arms every time, no roll", rolls.is_empty() and not c3.broken and g3.count == 2)
	# fix 2: failed roll = level-1 Grenade at the candle point, velocity unit(burst) x 0.5, side bits cleared
	var g4 := so._add_candle_rebirth({"x": 400, "y": 100, "params": [2, 0, 0, (13 << 16) | 55, 0]})
	var c4 = g4.candle
	var shots := []
	g4.failed_shot.connect(func(at, left, v): shots.append([at, left, v]))
	pl.position = c4.position - Vector2(30, 0)
	c4.breaker = pl
	g4._roll()
	var gr: BelmontGrenade = null
	for ch in so.get_children():
		if ch is BelmontGrenade:
			gr = ch
	th.check("failed roll: one failed_shot, facing right (burst x > 0)", shots.size() == 1 and shots[0][1] == false and g4.failed_shots == 1, str(shots))
	th.check("failed roll: a level-1 grenade at the candle point", gr != null and gr.b == 0 and gr.position == c4.position, str(gr))
	th.check("grenade velocity = unit(candle - attacker) x 0.5 = (0.5, 0)", gr != null and gr.vel.distance_to(Vector2(0.5, 0.0)) < 1e-4, str(gr.vel if gr else null))
	th.check("grenade hit-flag side bits cleared", gr != null and (int(gr.get_meta("hit_flags")) & 0xc0000000) == 0)
	# fix 3: the grenade's blast hurts players (strong hit, power 10) and never enemies
	var nb: GimmickCandleRebirth.NeutralBlast = null
	for b in so.bones:
		if b is GimmickCandleRebirth.NeutralBlast and b.grenade == gr:
			nb = b
	th.check("fix 3: the blast is listed as a neutral attacker (stage.bones), harmless until it explodes", nb != null and not nb.harmful and nb.hit_rects().is_empty())
	gr._explode()
	th.check("fix 3: exploding: harmful, blast box, power 10, flags without bits 30 / 31, strong", nb.harmful and nb.hit_rects().size() == 1 and nb.atk == 10.0 and (nb.flags & 0xc0000000) == 0 and (nb.flags & 0x20000) != 0 and nb.knock_strong)
	var hurt_box := Rect2(gr.blast_rect().get_center() - Vector2(2, 2), Vector2(4, 4))
	th.check("fix 3: a player body inside the blast box is hit (the shared player damage walk)", HitCheck.first(nb.hit_rects(), hurt_box) != null)
	th.check("fix 3: never an enemy: not a player-side shot (no take_player_hit, not on the enemy list)", not nb.has_method("take_player_hit") and not so.all_enemies().has(nb))
	gr.remove()
	await _frames(2)
	th.check("fix 3: the blast entry leaves stage.bones when the grenade is gone", not so.bones.has(nb))
	th.finish()
