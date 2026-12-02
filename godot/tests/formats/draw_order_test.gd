# Headless test: godot --headless --path godot --script res://tests/formats/draw_order_test.gd
# Draw order (docs/STAGES.md "Draw order", formats/draw_order.gd): Soma above candles, enemies above the tile layers.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	# layer order of the original: BG2 < BG (bg, tiles, candles) < ORTHO2D (enemies, Soma, weapon, shots) < FRONT
	var bands := [DrawOrder.BG2, DrawOrder.STAGE_BG, DrawOrder.STAGE_FG, DrawOrder.BG_OBJECT, DrawOrder.GIMMICK,
		DrawOrder.ENEMY, DrawOrder.PLAYER, DrawOrder.PLAYER + DrawOrder.WEAPON, DrawOrder.SHOT, DrawOrder.FRONT, DrawOrder.EFFECT]
	var sorted := bands.duplicate()
	sorted.sort()
	th.check("bands strictly ascending in layer/depth order", sorted == bands and bands.size() == _uniq(bands).size(), str(bands))
	# real nodes as main.gd builds them
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var world := Node2D.new()
	root.add_child(world)
	var fg := Sprite2D.new(); fg.z_index = DrawOrder.STAGE_FG; world.add_child(fg)
	var player := Player.new(); player.z_index = DrawOrder.PLAYER; player.hit = hit
	world.add_child(player)
	var so := StageObjects.new()
	world.add_child(so)
	so.setup(hit, "00_00", [player])
	var atk := SomaAttack.new()
	player.add_child(atk)
	atk.setup_default(player, so)
	var pz := DrawOrder.effective_z(player)
	var fz := DrawOrder.effective_z(fg)
	th.check("candles exist", so.candles.size() > 0)
	var cmax := -99999
	var cmin := 99999
	for c in so.candles:   # breakables list: real candles plus break walls / attack switches (gimmicks)
		if c is StageObjects.Candle:
			cmax = maxi(cmax, DrawOrder.effective_z(c.spr))
			cmin = mini(cmin, DrawOrder.effective_z(c.spr))
			for g in c.glows:
				cmin = mini(cmin, DrawOrder.effective_z(g))
	th.check("Soma above every candle sprite", pz > cmax, "player %d candle %d" % [pz, cmax])
	th.check("candles and glows above the tile atlas", cmin > fz, "candle %d fg %d" % [cmin, fz])
	var emin := 99999
	var emax := -99999
	var all: Array = so.all_enemies()
	for e in all:
		emin = mini(emin, DrawOrder.effective_z(e.spr))
		emax = maxi(emax, DrawOrder.effective_z(e.spr))
	th.check("enemies exist", all.size() > 0, str(all.size()))
	th.check("every enemy sprite above the tile atlas", emin > fz, "enemy min %d fg %d" % [emin, fz])
	th.check("enemies behind Soma (depth 10000 < 15000)", emax < pz, "enemy max %d player %d" % [emax, pz])
	th.check("Soma above the tile atlas", pz > fz)
	th.check("weapon in front of Soma (depth + 0.1)", DrawOrder.effective_z(atk.spr) > pz, str(DrawOrder.effective_z(atk.spr)))
	var bad := []
	for c in so.get_children():
		if c is CanvasItem and not c is EnemyBase and not c is Pickup and not c is StageObjects.Candle and DrawOrder.effective_z(c) >= pz and DrawOrder.effective_z(c) != DrawOrder.FRONT and DrawOrder.effective_z(c) != DrawOrder.layer_depth(3, 20000.0):   # layer-5 (FRONT) gimmicks (shutterV types 0..2, the lever base) draw in front of the players by the exe layer; layer 3 / depth 20000 gimmicks (bell, fafniFloor, sluice parts, furiko bob; 4acf5953, 14efd0fd) draw in front of the players by their runtime depth
			bad.append(c.name)
	th.check("gimmicks behind Soma", bad.is_empty(), str(bad))
	var pk := Pickup.new()
	so.add_child(pk)
	th.check("pickups above Soma (FRONT)", DrawOrder.effective_z(pk) > pz)
	th.finish()

func _uniq(a: Array) -> Dictionary:
	var d := {}
	for v in a: d[v] = true
	return d
