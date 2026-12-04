# Headless test: godot --headless --path godot --script res://tests/stage/far_backdrop_test.gd
# The far backdrop (docs/STAGES.md "Far backdrop", fix list F1-F2): half-texel inset region, full-rect stretch, layer behind the world, no scroll.
extends SceneTree
var th := TestHarness.new(self)

const SPECS := [{"char": 0, "color": 0}]

func _far_layers(host: Node) -> Array:
	return host.get_children().filter(func(n): return n is CanvasLayer and n.get_child_count() > 0 and n.get_child(0) is TextureRect)

func _build(stage: String) -> Node2D:
	var host := Node2D.new()
	th.build_stage(stage, SPECS, 0, false, host)
	return host

func _init() -> void:
	await th.setup()
	for stage in ["00_00", "00_10"]:
		var host := _build(stage)
		var layers := _far_layers(host)
		th.check(stage + ": one far CanvasLayer", layers.size() == 1)
		if layers.size() != 1:
			continue
		var layer: CanvasLayer = layers[0]
		th.check(stage + ": layer behind the world canvas", layer.layer < 0)
		var far: TextureRect = layer.get_child(0)
		var at := far.texture as AtlasTexture
		th.check(stage + ": texture is an AtlasTexture", at != null)
		if at == null:
			continue
		var w := float(at.atlas.get_width())
		var h := float(at.atlas.get_height())
		th.check(stage + ": half-texel inset region", at.region == Rect2(0.5, 0.5, w - 1.0, h - 1.0), str(at.region))
		th.check(stage + ": full-rect anchors", far.anchor_left == 0.0 and far.anchor_top == 0.0 and far.anchor_right == 1.0 and far.anchor_bottom == 1.0)
		th.check(stage + ": stretched, size ignored", far.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and far.stretch_mode == TextureRect.STRETCH_SCALE)
		await th.wait_until(func(): return far.size.x > 0.0)
		var vp := root.get_visible_rect().size
		th.check(stage + ": fills the viewport", far.size == vp and far.position == Vector2.ZERO, "%s vs %s" % [far.size, vp])
		var cams := host.find_children("*", "Camera2D", true, false)
		for c in cams:
			c.position += Vector2(900, 300)
			c.zoom = Vector2(0.5, 0.5)
		await process_frame
		th.check(stage + ": no scroll / zoom", far.position == Vector2.ZERO and far.size == vp and layer.offset == Vector2.ZERO and layer.scale == Vector2.ONE)
		if stage == "00_10":
			th.check("00_10: 16 x 16 stub", at.atlas.get_width() == 16 and at.atlas.get_height() == 16)
		host.queue_free()
	var h2 := _build("00_02")
	th.check("00_02: no far layer", _far_layers(h2).is_empty())
	th.finish()
