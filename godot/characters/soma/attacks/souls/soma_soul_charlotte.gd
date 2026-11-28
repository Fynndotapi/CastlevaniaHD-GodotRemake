## Soma's souls that reuse Charlotte's / Alucard's spell objects (build items SO-S0..S14, docs/characters/soma.md "Sonnet fix list (souls, 2026-11-21)").
## The dispatcher 0x82488ae8 builds the same category-8 object as the learning-spell factory, with Soma's own cast-point offset: each Charlotte maker adds its
## own offset to the cast point, so the soul cast hands it `at + (soul offset - class offset)` (x mirrored by the facing sign) and the object lands at at + soul offset.
## Damage is `SomaSouls.soul_damage` (Soma's mastery) except the Nova Skeleton beam (glyph row 3, no mastery). Flags / knock are the soul rows' (0x82533088 category 0).
class_name SomaSoulCharlotte extends RefCounted

const FIRE_DEMON := 0x27
const FROZEN_SHADE := 0x28
const SEA_DEMON := 7
const MAN_EATING_PLANT := 0x16
const MOLDY_CORPSE := 0x30
const THUNDER_DEMON := 0x15
const GLASYA := 0x10
const ASTARTE := 0
const HARPY := 0x20
const DRACULA := 3
const MALACHI := 0xf
const DULLAHAN := 0x33
const WITCH := 0x32
const NOVA := 0x19
const SPECTER := 0x1a     # SO-E2: the thrown Specter lantern + its fire (SpecterLantern.make_soul)
const MUMMY := 0x2c       # SO-E3: the Mummy ribbon in player mode (MumRibbon.make_soul)
const CAVE_TROLL := 0x1c   # SO-E4: the enemy tongue class in player mode (EnemyCaveTrollTongue.make_soul), max length = slot kind
const YORICK := 0x14       # SO-E1: the enemy skull class in player mode (EnemyYorickSkull.make_soul)
const LERAJIE := 0x31      # SO-E5: the Ricochet Rock class with the soul rows (BelmontRicochet.make_soul)
const R_AXE_MAN := 0x3d     # SO-D1 / SO-D2: DLC soul DLL shots (player modes in enemies/dll_common), the same host
const KUNG_FUGU := 0x50
const LOCALS := [FIRE_DEMON, FROZEN_SHADE, SEA_DEMON, MAN_EATING_PLANT, MOLDY_CORPSE, THUNDER_DEMON, GLASYA, ASTARTE, HARPY, DRACULA, MALACHI, DULLAHAN, WITCH, NOVA, SPECTER, MUMMY, CAVE_TROLL, YORICK, LERAJIE, R_AXE_MAN, KUNG_FUGU]

## local -> [soul offset (x times the facing sign), hit flags, knock]; the soul rows' element bits (docs/attacks/soul/*.md "Soul-specific values").
const ROWS := {
	FIRE_DEMON: [Vector2(17, -14), 0x80020102, 300.0],
	FROZEN_SHADE: [Vector2(22, -5), 0x80000282, 200.0],
	SEA_DEMON: [Vector2(0, 0), 0x80020222, 200.0],
	MAN_EATING_PLANT: [Vector2(17, -14), 0x80000042, 50.0],
	MOLDY_CORPSE: [Vector2(0, 0), 0x80004002, 100.0],
	THUNDER_DEMON: [Vector2(40, -15), 0x80000402, 200.0],
	GLASYA: [Vector2(30, -5), 0x80004042, 150.0],
	ASTARTE: [Vector2(17, -14), 0x80000402, 300.0],
	HARPY: [Vector2(20, -17), 0x80000082, 100.0],
	DRACULA: [Vector2(25, 0), 0x80021102, 200.0],
	MALACHI: [Vector2(32, 0), 0x80021102, 200.0],
	DULLAHAN: [Vector2(20, -10), 0x80023002, 300.0],
	WITCH: [Vector2(0, 0), 0x80000802, 200.0],
	NOVA: [Vector2(33, -15), 0x80000902, 150.0],
	SPECTER: [Vector2(16, -16), 0x80000102, 200.0],
	MUMMY: [Vector2(3, -13), 0x80000042, 200.0],
	CAVE_TROLL: [Vector2(0, 0), 0x80000082, 150.0],
	YORICK: [Vector2(0, 0), 0x80000042, 300.0],
	LERAJIE: [Vector2(16, -16), 0x80000082, 150.0],
	R_AXE_MAN: [Vector2(0, 0), 0x80020022, 300.0],
	KUNG_FUGU: [Vector2(0, 0), 0x80000042, 100.0],
}

static func handles(li: int) -> bool:
	return ROWS.has(li)

static func tag(n: Node, li: int) -> void:
	var r: Array = ROWS[li]
	n.set_meta("hit_flags", r[1])
	n.set_meta("knock_speed", r[2])

## The point the object is created at (x mirrored by facing), for tests and renders.
static func spawn_point(li: int, facing: int, cast_point: Vector2) -> Vector2:
	var o: Vector2 = ROWS[li][0]
	return cast_point + Vector2(o.x * (-1.0 if facing < 0 else 1.0), o.y)

# cast point handed to a maker that adds `class_off` itself so the object ends at the soul offset
static func _adj(li: int, facing: int, cast_point: Vector2, class_off: Vector2) -> Vector2:
	var o: Vector2 = ROWS[li][0]
	var d := -1.0 if facing < 0 else 1.0
	return cast_point + Vector2((o.x - class_off.x) * d, o.y - class_off.y)

## Nova Skeleton beam damage: glyph row 3 (8 + 5 type), INT term, no mastery (0x8250c350).
static func nova_damage(type: int, intel: float) -> float:
	var bd := CharlottePiercingBeam.base_damage(type)
	return bd + (bd / 64.0 + 0.25) * intel

## Builds the nodes of one cast. `follow` = Soma's body centre, `on_shot` = hands later shots to the host (already tagged by the caller's wrapper).
static func make(li: int, facing: int, dmg: float, at: Vector2, level: int, follow: Callable, on_shot: Callable, targets: Callable, player: Node = null, slot_kind := 2) -> Array:
	var type := level - 1
	var out: Array = []
	match li:
		FIRE_DEMON:
			out = [CharlotteFlameShot.make(facing, dmg, _adj(li, facing, at, CharlotteFlameShot.OFFSET))]
		FROZEN_SHADE:
			var s := CharlotteIceNeedle.make_spawner(facing, dmg, at, follow, on_shot)
			s.offset = ROWS[li][0]
			out = [s]
		SEA_DEMON:
			out = [CharlotteIceFang.make(facing, dmg, _adj(li, facing, at, CharlotteIceFang.OFFSET), type)]
		MAN_EATING_PLANT:
			out = CharlotteDemonseed.make_cast(facing, dmg, _adj(li, facing, at, CharlotteDemonseed.OFFSET), type)
		MOLDY_CORPSE:
			out = CharlottePoisonSpores.make_burst(facing, dmg, _adj(li, facing, at, CharlottePoisonSpores.OFFSET), type)
		THUNDER_DEMON:
			out = [CharlotteThunderbolt.make(facing, dmg, _adj(li, facing, at, CharlotteThunderbolt.OFFSET), type)]
		GLASYA:
			out = [CharlotteAcidBubbles.make_emitter(facing, dmg, at, type, follow, on_shot)]   # the emitter's own (30 d, -5)
		ASTARTE:
			out = CharlotteDeltaSpark.make_cast(facing, dmg, _adj(li, facing, at, CharlotteDeltaSpark.OFFSET), type)
		HARPY:
			out = CharlotteFeatherblades.make_cast(facing, dmg, _adj(li, facing, at, CharlotteFeatherblades.OFFSET), type)
		DRACULA:
			var di := AlucardDarkInferno.new()
			di.setup_spell(facing, dmg, at)   # + (25 d, 0)
			out = [di]
		MALACHI:
			out = [CharlotteNightmare.make(facing, dmg, at)]   # the class adds (32 d, 0)
		DULLAHAN:
			out = [CharlotteGhostChaser.make(facing, dmg, _adj(li, facing, at, CharlotteGhostChaser.OFFSET), targets)]
		WITCH:
			out = [CharlotteEnergyFlow.make(facing, dmg, at, targets)]
		NOVA:
			var b := ShanoaGlyphShot.new()
			b.origin_offset = ROWS[li][0]
			b.setup_glyph(ShanoaGlyphShot.NITESCO, facing, dmg, at, 1, 0, type)   # variant 1: no glyph points (the Soma object never counts uses)
			b.follow = follow
			if player != null:
				b.bind_feet(player)
			out = [b]
		SPECTER:
			var sl := SpecterLantern.make_soul(facing, dmg, at)
			sl.on_fire = on_shot
			out = [sl]
		MUMMY:
			var mr := MumRibbon.make_soul(facing, type, dmg, at)
			mr.follow = follow
			out = [mr]
		CAVE_TROLL:
			var tg := EnemyCaveTrollTongue.make_soul(facing, dmg, at, slot_kind)
			tg.follow = follow
			out = [tg]
		YORICK:
			out = [EnemyYorickSkull.make_soul(facing, dmg, at)]
		LERAJIE:
			out = [BelmontRicochet.make_soul(facing, level, dmg, at)]
		R_AXE_MAN:
			out = [DllShotAxe.make_player(at, facing, dmg, 0)]
			for c in DllShotAxe.extra_axes(level):   # SO-B2-D1b: levels 5..8 +1, level 9 +2 (children 1 / 2)
				out.append(DllShotAxe.make_player(at, facing, dmg, c + 1))
		KUNG_FUGU:
			out = [DllShotFumaFugubara.make_player(at, facing, dmg, level)]   # life 3 + 0.25 (level - 1) s (SO-B2-D1b)
	for n in out:
		tag(n, li)
	return out
