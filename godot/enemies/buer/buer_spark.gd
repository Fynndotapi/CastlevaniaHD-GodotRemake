# Buer spark: the ribbon particle of the emitter 0x822cba88 (class 0x82236468, vtable 0x821e0f78; motion / draw in combat/ribbon_spark.gd, read 2026-11-09).
# Exe parameter block: cone 0.349 rad (0x821dfcb4), speed 500 +- 50 (0x821cbb08 / 0x821c4524), life 0.1 +- 0.05 (0x821037d8 / 0x821bfa40), 2 strips per emission,
# 2 emissions per second, at most 4, 5 segments, sample step 1/60, colours 0xffff80ff -> 0xc54000ff, no tile collision. The emitter object is freed once no strip
# is left (update 0x82236be8 returns "strips remain"), so the 0.5 s gap before a second emission never happens: one burst of two strips per emitter call (INFERRED
# host rule; the second burst would be 0.5 s later).
class_name BuerSpark extends RibbonSpark

const SPREAD := 0.3490658700466156
const SPEED := 500.0
const SPEED_VAR := 50.0
const LIFE := 0.1
const LIFE_VAR := 0.05

# One strip (the enemy calls it twice per emitter call).
static func spawn(parent: Node, at: Vector2, d: Vector2, r: RandomNumberGenerator) -> BuerSpark:
	return RibbonSpark.spawn_strip(parent, at, d, SPREAD, SPEED, SPEED_VAR, LIFE, LIFE_VAR, r, BuerSpark) as BuerSpark
