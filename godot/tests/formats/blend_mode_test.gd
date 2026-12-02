# Headless test: godot --headless --path godot --script res://tests/formats/blend_mode_test.gd
# Exe blend modes (docs/EFFECTS.md "Blend modes"): sprite +0x8c 0 normal / 1 additive / 2 subtractive -> OpdLoader materials, and the users
# read from the exe: Thunder Demon arc and Fire Demon puff (sprite +0x8c = 1), Specter lantern glow (packet +0x170 = 0x82931b60).
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	var dir := "res://assets/fx/common/com00"
	var n := OpdLoader.make_material(dir)
	th.check("mode 0 = normal palette shader", n != null and n.shader == OpdLoader.SHADER)
	var a := OpdLoader.make_material(dir, OpdLoader.BLEND_ADD)
	th.check("mode 1 = additive palette shader", a != null and a.shader.resource_path.ends_with("palette_sprite_add.gdshader"))
	th.check("additive shader has blend_add + shift_all", a != null and "blend_add" in a.shader.code and a.shader.get_shader_uniform_list().any(func(u): return u.name == "shift_all"))
	var s := OpdLoader.make_material(dir, OpdLoader.BLEND_SUB)
	th.check("mode 2 = subtractive palette shader", s != null and "blend_sub" in s.shader.code)
	th.check("plain material add", OpdLoader.blend_material(OpdLoader.BLEND_ADD).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD)
	th.check("plain material sub", OpdLoader.blend_material(OpdLoader.BLEND_SUB).blend_mode == CanvasItemMaterial.BLEND_MODE_SUB)
	th.check("plain material normal = null", OpdLoader.blend_material(OpdLoader.BLEND_NORMAL) == null)
	var arc := ThunderDemonArc.make(Vector2.ZERO, Vector2(100, 0))
	th.check("thunder demon arc additive", arc.material is ShaderMaterial and "blend_add" in (arc.material as ShaderMaterial).shader.code)
	arc.free()
	var glow := SpecterGlow.new()
	th.check("specter glow additive", glow.material is CanvasItemMaterial and glow.material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD)
	glow.free()
	var holder := Node2D.new()   # outside the tree: only the puff spawner runs, no physics
	var fd := EnemyFireDemon.new()
	holder.add_child(fd)
	fd._puff()
	var puff: Node = null
	for c in holder.get_children():
		if c is FxSprite: puff = c
	th.check("fire demon puff additive", puff != null and puff.material is ShaderMaterial and "blend_add" in (puff.material as ShaderMaterial).shader.code)
	holder.free()
	th.finish()
