# Damage() per docs/COMBAT.md (core function 0x82227b70). Pure static, no state.
#   CvDamage.damage(atk, def, m, flags, resist) -> float
class_name CvDamage
const ELEM_BITS := [0x20, 0x40, 0x80, 0x100, 0x200, 0x400, 0x800, 0x1000]   # elements 0..7
const MAGIC_MASK := 0x1f00        # elements 3..7 (INFERRED magic): reduced by M
const FLAG_PERCENT := 0x10000     # percent-of-max-HP attack

# resist: 11 ints (elements 0..7, then 3 ailment entries), 0 = neutral. m: defender MND (0 for enemies).
static func damage(atk: float, def: float, m: float, flags: int, resist: Array = []) -> float:
	if atk < 0.0:
		return 1.0
	var base := atk - def * 0.5
	var d := 1.0
	if base >= 1.0:
		d = base * (256.0 - def) / 256.0
	var sum := 0
	var cnt := 0
	for e in 8:
		if flags & ELEM_BITS[e]:
			sum += int(resist[e]) if e < resist.size() else 0
			cnt += 1
	var avg := 0 if cnt == 0 else int(sum / cnt)      # integer mean, truncating like C
	var mult := 1.0 - avg * 0.01
	if mult <= 0.0:
		return 1.0
	d *= mult
	if flags & MAGIC_MASK:
		d *= (256.0 - minf(m, 256.0)) / 256.0
	return maxf(d, 1.0)

# Ailment landing test 0x82227b70. r = resist[8..10] (value-100 form): r <= -100 always, r < 0 lands when rand % 100 <= -r (signed compare, AIL-2), else never.
static func ailment_lands(r: int, rng: RandomNumberGenerator) -> bool:
	if r < -99:
		return true
	if r < 0:
		return rng.randi() % 100 <= -r
	return false

static func percent_damage(power: float, max_hp: float) -> float:
	return power * max_hp * 0.01

# Player -> enemy (COMBAT.md "Player -> enemy"). dragon_helm / berserker = attacker stat[0x29] / [0x2b] per attacker player.
# M = 0 for enemies; petrified x2; mode F never (solo only).
static func player_hits_enemy(power: float, flags: int, enemy_def: float, enemy_max_hp: float, resist: Array, dragon_helm: Array = [], berserker: Array = [], petrified := false) -> float:
	var def := enemy_def
	for s in dragon_helm:
		if s > 0.0:
			def *= 1.0 - s * 0.01
	var d: float
	if flags & FLAG_PERCENT:
		d = percent_damage(power, enemy_max_hp)
	else:
		d = damage(power, def, 0.0, flags, resist)
	for s in berserker:
		if s > 0.0:
			d *= 1.0 + s * 0.01
	if petrified:
		d *= 2.0
	return d

# Enemy -> player (COMBAT.md "Enemy -> player"). cut = obj+0x2bc damage-cut fraction, feather = stat[0x1b] (negative = more damage).
static func enemy_hits_player(power: float, flags: int, pdef: float, player_mnd: float, player_max_hp: float, resist: Array, cut := 0.0, feather := 0.0) -> float:
	if flags & FLAG_PERCENT:
		return player_max_hp * power * 0.01
	var d := damage(power, pdef, player_mnd, flags, resist)
	d *= 1.0 - cut
	if feather < 0.0:
		d *= 1.0 + feather * 0.01
	return maxf(d, 1.0)

# Player DEF (0x82451aa8): equipDEF + 0.5*CON, x(1+fury%) while the fury timer runs.
static func player_def(equip_def: float, con: float, fury := 0.0, fury_active := false) -> float:
	var d := equip_def + 0.5 * con
	if fury_active and fury > 0.0:
		d *= 1.0 + fury * 0.01
	return d

# Enemy stat setup (0x82240538). Solo (n = 1): no scaling. f = set.dat floats [hp, atk, def] (default 1).
static func enemy_stats(rec_hp: int, rec_atk: int, rec_def: int, boss: bool, n_players := 1, f := [1.0, 1.0, 1.0], hard := false) -> Dictionary:
	if hard:
		rec_atk = maxi(rec_atk, 15)   # save byte 0xfc4 set: EnemyParam rec+12 is raised to at least 15 before the scaling (0x82240538, COMBAT.md; the field is INFERRED to be ATK)
	var scaling := n_players > 1
	var hp_scale := 1.0
	var s2 := 0.0
	if scaling:
		hp_scale = 1.0 + (n_players - 1) * (0.4 if boss else 0.15)
		s2 = minf(n_players * (0.15 if boss else 0.1), 0.6 if boss else 0.4)
	return {
		"max_hp": rec_hp * f[0] * hp_scale,
		"atk": minf(rec_atk * (1.0 + s2) * f[1], 1275.0),
		"def": minf(rec_def * f[2], 1275.0),
	}
