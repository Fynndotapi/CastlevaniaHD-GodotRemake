# gearobj (background gear animation, class 2, vtable 0x821e64c0), docs/gimmicks/gearobj.md. p0 type 0..26 (table 0x821d6958):
# 0..3 = p_gear00 anims 0..3, 4..25 = p_gear01 anims 0..21; p1 == 1 mirrored. No collider, sound or messages.
# Draw: layer 2 (BG band), depth runtime global [0x829225b4] (p_gear00) / [0x829225b0] (p_gear01): values read 2026-11-16: p_gear00 20131.072, p_gear01 20065.535 (DrawOrder.gear_z: in front of the fg tiles, behind the candles).
class_name GimmickGearDeco extends AnimatedSprite2D
const DIR := "res://assets/gimmicks/gearobj/"

static func add_to(so: Node, o: Dictionary) -> Node2D:
	var p: Array = o.params
	var typ := int(p[0]) if p.size() > 0 else 0
	if typ > 25:
		return null   # type 0x1b is never loaded; 26 has no anim in the two files (INFERRED)
	var file := "p_gear00" if typ < 4 else "p_gear01"
	var anim := typ if typ < 4 else typ - 4
	var dir := DIR + file
	var g := GimmickGearDeco.new()
	g.position = Vector2(int(o.x), int(o.y))
	so.add_child(g)
	if not FileAccess.file_exists(dir + "/object.json"):
		return g
	g.sprite_frames = OpdLoader.load_object(dir)
	g.material = OpdLoader.make_material(dir)
	g.centered = false
	g.z_index = DrawOrder.gear_z(20131.072 if typ < 4 else 20065.535)   # p_gear00 [0x829225b4] / p_gear01 [0x829225b0]
	var n := "a%03d" % anim
	if g.sprite_frames.has_animation(n):
		g.play(n)
		var flip := p.size() > 1 and int(p[1]) == 1
		g.flip_h = flip
		var off: Vector2 = g.sprite_frames.get_meta("offsets")[n][0]
		var tex := g.sprite_frames.get_frame_texture(n, 0)
		g.offset = Vector2(SpriteFlip.mirror_x(off.x, tex.get_width() if tex else 0, flip), off.y)   # offset, not position: the node sits at the deco point
	return g
