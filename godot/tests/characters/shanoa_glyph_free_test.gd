# suite-timeout: 200
# Headless test: godot --headless --path godot --script res://tests/characters/shanoa_glyph_free_test.gd
# Shanoa glyph checklist step 12 (SH-R1, 2026-11-20; docs/attacks/glyph/{ignis,grando,fulgur,nitesco,lapiste,pneuma,magnes}.md): every glyph / weapon cast at level 1 and 9, the owner removed
# 0.15 s into the cast, and every node the cast made (shots, sparks, crystals, tip chunks, shards, bursts, wisps, flashes, streaks, tip sparkles, Magnes ring / link) is gone within the
# exe life named below (and none is left after 11 s).
extends SceneTree
const FLOOR_ROW := 15
var fails := 0
var checks := 0

func _eq(n: String, a, b) -> void:
	checks += 1
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

## Stand-in owner: the casts read its body centre while it exists (`follow`); freeing it is "Shanoa removed".
class OwnerStub extends Node2D:
	func centre() -> Vector2:
		return position

class FuDummy extends Node2D:
	var removed := false
	var hp := 100.0
	var aim := Vector2.ZERO
	func hurt_boxes() -> Array:
		return [Rect2(aim - Vector2(14, 20), Vector2(28, 40))]
	func aim_point() -> Vector2:
		return aim

class FakeCtrl extends ShanoaMagnes:
	func centre() -> Vector2:
		return get_parent().position
	func ring_state() -> int:
		return 1

func _stage(wall_col := -1) -> StageHit:
	var h := StageHit.new()
	h.w = 60; h.h = 20
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[(FLOOR_ROW * h.w + tx) * 2 + 1] = 3
	if wall_col >= 0:
		for ty in h.h:
			h.data[(ty * h.w + wall_col) * 2 + 1] = 3
	return h

## Runs one case: `make` builds the cast under `world` for `owner`; the owner is freed after 9 physics frames; returns the seconds until `world` holds only its baseline children.
func _run(world: Node2D, owner: Node, make: Callable, baseline: int, limit_s: float) -> float:
	make.call(world, owner)
	for i in 9:
		await physics_frame
	owner.free()
	var frames := 9
	var max_frames := int(11.0 * 60.0)
	while world.get_child_count() > baseline and frames < max_frames:
		await physics_frame
		frames += 1
	return float(frames) / 60.0

func _init() -> void:
	var cases := [
		# [name, limit seconds, builder(world, owner, level)]
		["Ignis", 2.2, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			for i in 3:
				var g := ShanoaGlyphShot.new()
				g.setup_glyph(ShanoaGlyphShot.IGNIS, 1, 8.0, o.position, 3, i, lv - 1)
				g.is_solid = h.point
				g.follow = o.centre
				w.add_child(g)],
		["Grando", 10.8, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.GRANDO, 1, 8.0, o.position, 1, 0, lv - 1)
			g.is_solid = h.point
			w.add_child(g)],
		["Grando shattered on a wall", 4.5, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.GRANDO, 1, 8.0, o.position, 1, 0, lv - 1)
			g.is_solid = h.point
			w.add_child(g)],
		["Fulgur (no target)", 2.6, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.FULGUR, 1, 8.0, o.position, 1, 0, lv - 1)
			g.is_solid = h.point
			g.targets_fn = func() -> Array: return []
			w.add_child(g)],
		["Fulgur (target)", 2.6, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			var e := FuDummy.new()
			e.aim = o.position + Vector2(120, -25)
			e.position = e.aim
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.FULGUR, 1, 8.0, o.position, 1, 0, lv - 1)
			g.is_solid = h.point
			g.targets_fn = func() -> Array: return [e]
			w.add_child(g)
			e.queue_free()],
		["Nitesco (open)", 1.8, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.NITESCO, 1, 8.0, o.position, 1, 0, lv - 1)
			g.is_solid = h.point
			g.follow = o.centre
			w.add_child(g)],
		["Nitesco (wall ahead)", 1.8, func(w: Node2D, o: OwnerStub, lv: int, h: StageHit) -> void:
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.NITESCO, 1, 8.0, o.position, 1, 0, lv - 1)
			g.is_solid = h.point
			g.follow = o.centre
			w.add_child(g)],
		["Lapiste (X)", 1.2, func(w: Node2D, o: OwnerStub, _lv: int, h: StageHit) -> void:
			var g := ShanoaWeaponShot.new()
			g.setup_shot(ShanoaWeaponShot.LAPISTE, 1, 0, 8.0, o.position)
			g.follow = o.centre
			g.is_solid = h.point
			w.add_child(g)],
		["Lapiste (Y)", 1.2, func(w: Node2D, o: OwnerStub, _lv: int, h: StageHit) -> void:
			var g := ShanoaWeaponShot.new()
			g.setup_shot(ShanoaWeaponShot.LAPISTE, -1, 1, 8.0, o.position)
			g.follow = o.centre
			g.is_solid = h.point
			w.add_child(g)],
		["Pneuma (ground)", 2.7, func(w: Node2D, o: OwnerStub, _lv: int, h: StageHit) -> void:
			var g := ShanoaWeaponShot.new()
			g.setup_shot(ShanoaWeaponShot.PNEUMA, 1, 0, 8.0, o.position)
			g.set_feet(o.position + Vector2(0, 18.5))
			g.is_solid = h.point
			w.add_child(g)],
		["Pneuma (air)", 2.7, func(w: Node2D, o: OwnerStub, _lv: int, h: StageHit) -> void:
			var g := ShanoaWeaponShot.new()
			g.setup_shot(ShanoaWeaponShot.PNEUMA, -1, 1, 8.0, o.position + Vector2(0, -80))
			g.set_feet(o.position + Vector2(0, -100))
			g.is_solid = h.point
			w.add_child(g)],
	]
	for c in cases:
		for lv in [1, 9]:
			var wc := 9 if c[0] == "Nitesco (wall ahead)" else (20 if c[0] == "Grando shattered on a wall" else -1)
			var h := _stage(wc)
			var world := Node2D.new()
			root.add_child(world)
			var owner := OwnerStub.new()
			owner.position = Vector2(100, FLOOR_ROW * 16 - 22)
			world.add_child(owner)
			var make: Callable = c[2]
			var took := await _run(world, owner, func(w, o): make.call(w, o, lv, h), 0, float(c[1]))
			_eq("%s level %d: every node of the cast is gone within %.1f s of the cast (took %.2f s)" % [c[0], lv, float(c[1]), took], [world.get_child_count(), took <= float(c[1])], [0, true])
			world.queue_free()
			await physics_frame
	# Magnes: the search ring and the link field are children of the skill, which goes with Shanoa
	for variant in ["ring", "link"]:
		var world := Node2D.new()
		root.add_child(world)
		var owner := OwnerStub.new()
		owner.position = Vector2(100, 200)
		world.add_child(owner)
		var ctrl := FakeCtrl.new()
		owner.add_child(ctrl)
		var node: Node2D
		if variant == "ring":
			node = ShanoaMagnes.MagnesRing.new()
			node.ctrl = ctrl
		else:
			ctrl.mag = owner.position + Vector2(40, 0)
			node = ShanoaMagnes.MagnesLink.new()
			node.ctrl = ctrl
		ctrl.add_child(node)
		for i in 9:
			await physics_frame
		_eq("Magnes %s exists before the owner goes" % variant, is_instance_valid(node), true)
		owner.free()
		await physics_frame
		await physics_frame
		_eq("Magnes %s is freed with Shanoa" % variant, is_instance_valid(node), false)
		world.queue_free()
		await physics_frame
	print("shanoa_glyph_free_test: ", "OK" if fails == 0 else "%d FAILED" % fails, " (", checks, " checks)")
	quit(fails)
