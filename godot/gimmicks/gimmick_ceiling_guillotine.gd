# ceilingGuillotine: falling cleaver on a rope. Vtable 0x821e6de8, create 0x8239e368, Load 0x8239e4c8, Draw 0x8239e540. docs/gimmicks/ceilingGuillotine.md. Exe 0.0.2.4, CONFIRMED.
# Subclass of GimmickCeiling (gimmick_ceiling.gd): top offset 40 (0x8239ee30), flags 0x30021 (0x8239f110), box x +-9 / (ref - 24 .. ref + 4) (pose 0x8239ecd8),
# SE 0x106 fall start (0x8239ee38), 0x105 first and second landing (0x8239eed0 / 0x8239f078) at (x, floor), first-landing dust 2 puffs (x - 4 .. x + 4, floor - 4).
class_name GimmickCeilingGuillotine extends GimmickCeiling

const SE_FALL := 0x106           # SE_GM_GIROTIN_FALL
const SE_LAND := 0x105           # SE_GM_GIROTIN_CHAKUTI
var tex_rope: Texture2D = null   # houtyo00_00 (5 x 16)
var tex_cleaver: Texture2D = null   # houtyo00_01 (18 x 56)

static func add_to(so: Node, o: Dictionary) -> GimmickCeilingGuillotine:
	return GimmickCeiling._make(so, o, GimmickCeilingGuillotine.new())

func _top_offset() -> float:
	return 40.0

func _flags() -> int:
	return 0x30021

func _load() -> void:   # 0x8239e4c8
	tex_rope = GimmickCeiling.tex(DIR + "houtyo00/houtyo00_00.png")
	tex_cleaver = GimmickCeiling.tex(DIR + "houtyo00/houtyo00_01.png")

func _pose() -> void:   # 0x8239ecd8
	var r := ref_y()
	box = Rect2(x0 - 9.0, r - 24.0, 18.0, 28.0)

func _on_fall_start() -> void:   # 0x8239ee38
	se(SE_FALL)

func _on_land1() -> void:   # 0x8239eed0
	se(SE_LAND)
	dust(Vector2(x0 - 4.0, floor_y - 4.0), Vector2(x0 + 4.0, floor_y - 4.0), 2)

func _on_land2() -> void:   # 0x8239f078
	se(SE_LAND)

func _draw() -> void:   # 0x8239e540: layer 2, ropes first, the cleaver in front (depth + 32.768)
	var r := ref_y()
	var cy := ceiling_y - r   # local y of the ceiling
	# moving rope: x -2.5 .. 2.5, ceiling -> ref - 24, v from -drop / 16 to 1 (the texture rides with the cleaver)
	strip(-2.5, 2.5, cy, -24.0, -drop / 16.0, 1.0, tex_rope)
	# fixed guide: x 8 .. 13, ceiling -> floor, v = world offset / 16 (the texture stays put)
	strip(8.0, 13.0, cy, floor_y - r, 0.0, (floor_y - ceiling_y) / 16.0, tex_rope)
	if tex_cleaver != null:   # x -9 .. 9, ref - 48 .. ref + 8
		draw_texture_rect(tex_cleaver, Rect2(-9.0, -48.0, 18.0, 56.0), false)
