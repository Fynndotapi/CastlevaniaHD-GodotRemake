# ceilingEgypt: falling stone ceiling block on two ropes (foot-switch trap). Vtable 0x821e6cb0, create 0x8239d6d0, Load 0x8239d838, Draw 0x8239d8b8.
# docs/gimmicks/ceilingEgypt.md. Exe 0.0.2.4, CONFIRMED. Subclass of GimmickCeiling: top offset 32 (0x8239e078), flags = base 0x30081,
# box x +-48 / (ref - 24 .. ref + 4) (pose 0x8239df68), SE 0x113 fall start (0x8239e080), 0x112 first and second landing (0x8239e118 / 0x8239e2c0),
# first-landing dust 8 puffs (x - 40 .. x + 40, floor - 4). set.dat: p0 = 0 (message mode), child of a footSwitch (0x20a byte 1 = trigger, byte 0 ignored).
class_name GimmickCeilingEgypt extends GimmickCeiling

const SE_FALL := 0x113           # SE_GM_TENJO_FALL
const SE_LAND := 0x112           # SE_GM_TENJO_CHAKUTI
var tex_rope: Texture2D = null   # tenjyo00_00 (3 x 16)
var tex_block: Texture2D = null  # tenjyo00_01 (110 x 48)

static func add_to(so: Node, o: Dictionary) -> GimmickCeilingEgypt:
	return GimmickCeiling._make(so, o, GimmickCeilingEgypt.new())

func _top_offset() -> float:
	return 32.0

func _load() -> void:   # 0x8239d838
	tex_rope = GimmickCeiling.tex(DIR + "tenjo/tenjyo00_00.png")
	tex_block = GimmickCeiling.tex(DIR + "tenjo/tenjyo00_01.png")

func _pose() -> void:   # 0x8239df68
	var r := ref_y()
	box = Rect2(x0 - 48.0, r - 24.0, 96.0, 28.0)

func _on_fall_start() -> void:   # 0x8239e080
	se(SE_FALL)

func _on_land1() -> void:   # 0x8239e118
	se(SE_LAND)
	dust(Vector2(x0 - 40.0, floor_y - 4.0), Vector2(x0 + 40.0, floor_y - 4.0), 8)

func _on_land2() -> void:   # 0x8239e2c0
	se(SE_LAND)

func _draw() -> void:   # 0x8239d8b8: two ropes, then the block in front (depth + 32.768)
	var r := ref_y()
	var cy := ceiling_y - r
	# ropes at x -26 .. -23 and 25.5 .. 28.5, ceiling -> ref - 21 (0x82922c94 = 37 - 16), v from -drop / 16 to 1
	strip(-26.0, -23.0, cy, -21.0, -drop / 16.0, 1.0, tex_rope)
	strip(25.5, 28.5, cy, -21.0, -drop / 16.0, 1.0, tex_rope)
	if tex_block != null:   # x -55 .. 55, ref - 40 .. ref + 8
		draw_texture_rect(tex_block, Rect2(-55.0, -40.0, 110.0, 48.0), false)
