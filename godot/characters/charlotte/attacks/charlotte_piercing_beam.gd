## Charlotte's Piercing Beam (learningset local 6, global 1867) = the Nitesco object (PB-1, piercing-beam.md "Exe read" 2026-11-18): learning factory case 6 calls the same
## wrapper 0x8250c098 / ctor 0x8250c130 as Shanoa's Nitesco with variant 2 (no glyph use counter) and the offset (30 d, -5). The beam itself (length 60 + 7.5 type, wall scan,
## reach / height ramps, box while h >= 0.2, 1 s hold then fade 800 / s, re-hit 30 f, pierces, origin ease PB-2, blocking cut PB-3, streaks / tip sparkle PB-4) lives in
## ShanoaGlyphShot (kind 3). Damage / knock / flags are glyph row 3's (CharlotteSpells.spell_damage: 8 + 5 x type, + INT term, no mastery; knock 150, 0x80000902).
class_name CharlottePiercingBeam extends RefCounted

const OFFSET := Vector2(30.0, -5.0)
const GLYPH_O1C := 8.0     # glyph row 3 (Nitesco)
const GLYPH_O1E := 48.0

## Glyph row 3 base damage at spell type `type` (the setup 0x8250c350 hard-codes 0x82533878(3, 3, owner, type); no mastery factor).
static func base_damage(type: int) -> float:
	return GLYPH_O1C + (GLYPH_O1E - GLYPH_O1C) * 0.125 * float(type)

static func make(facing: int, dmg: float, cast_point: Vector2, type: int, follow_cb: Callable) -> ShanoaGlyphShot:
	var b := ShanoaGlyphShot.new()
	b.origin_offset = OFFSET
	b.setup_glyph(ShanoaGlyphShot.NITESCO, facing, dmg, cast_point, 1, 0, type)
	b.follow = follow_cb
	return b
