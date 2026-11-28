# Soma's Axe Knight soul axe (dispatcher 0x82488ae8 case 8 -> 0x8248b820 -> axe class ctor 0x82498ea8, the enemy axe class).
# Player owner (ctor, CONFIRMED): the -2 type byte gives source category 0 / id 8 (damage = SomaSouls.soul_damage) and type 0,
# i.e. the lob: (70, -200) px/s, gravity 588 clamped at 600, 5 s then the fade (EnemyAxe). Spawn = cast pos + (0, -10)
# (y CONFIRMED 0x821f8a60, x 0 INFERRED). Frame by +0x9e = level - 1 (0x824990f0): < 4 -> 8, 4..7 -> 9, 8 -> 10;
# box 24x24 for frame 8, 28x28 for 9/10 (ENEMY_AI "Axe shot"). Enemy hit (CONFIRMED 2026-10-23):
# attacker side reaches only vt+0x2c 0x8249a050 (a player-skill callback, no state change) and vt+0x30 0x8249a140 returns for it, so the
# axe stays harmful and passes through; re-hit after o2e 25/59.94 = 0.417 s by the target re-hit list (soma_soul_attack.gd).
class_name SomaSoulAxe extends EnemyAxe
const SPAWN_OFFSET := Vector2(0, -10)

var power := 0.0
var frame := 8
var dtrail: SoulTrail = null   # SO-G9a: frame afterimage (life 0.5, scale0 1.0, interval 0.1, colour 0xffffff40), moved while flying, released at the first contact / fade, freed with the axe

static func frame_for(type: int) -> int:
	if type < 4:
		return 8
	return 9 if type < 8 else 10

func setup_soul(level: int, facing: int, dmg: float) -> void:
	frame = frame_for(level - 1)
	power = dmg
	atk = dmg
	enemy_owned = false
	launch(facing, 0)
	if frame != 8 and spr != null:
		spr.queue_free()
		spr = ShotSprite.make(SPR_DIR, frame)
		add_child(spr)
	vel.y -= 100.0   # SO-G9a: the player branch adds (0, -100) (0x821f8d10): the soul lob is (70 s, -300) px/s
	v0 = vel.x
	if spr != null:
		dtrail = SoulTrail.make(self, spr, 0.5, 1.0, 0.1)
		dtrail.move(spr)

func step(dt: float) -> void:
	super.step(dt)
	if dtrail != null and is_instance_valid(dtrail):
		if n == 0 and not dead:
			dtrail.move(spr)
		elif dtrail.shown:
			dtrail.stop()
		dtrail.tick(dt)

func hit_rects() -> Array:
	var h := 12.0 if frame == 8 else 14.0
	return [Rect2(position - Vector2(h, h), Vector2(2 * h, 2 * h))] if harmful and not dead else []

func remove() -> void:
	_vanish()
