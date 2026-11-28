## The enemy aim point the exe's homing player objects steer at (target field +0xf37c / +0xf380, written by the enemy base update 0x82240cb0):
## x = the enemy position x, y = position y + the middle of box 0 (y range) of its first part frame; a class with its own aim_point() (byte +0xf378, e.g. DLL_Ryukotsu) uses that.
## Users: Charlotte Energy Flow (0x82507da8, EF-T1), Alucard Summon Spirit / Soul Steal spirit (0x82547bd0, AL-T1).
class_name EnemyAimPoint extends RefCounted

## AL-T2 (0x82240cb0): box 0 of the FIRST part's current frame: an enemy with several parts exposes it as `aim_box()` (world Rect2; Region, PsBeel, Man-eating Plant have one, the rest roadmap M2/22), else
## the first `hurt_boxes()` rect (= part 0's box 0 for the single-part enemies). The value is not refreshed while the enemy is dead (+0x1d2): the last value is kept
## (cached on the enemy at every query while it lives; a homing object queries it every frame, the exe writes it every frame).
const LAST := "_aim_last"

static func of(e: Node2D) -> Vector2:
	if e.has_method("aim_point"):
		return e.aim_point()
	if "hp" in e and float(e.get("hp")) <= 0.0 and e.has_meta(LAST):
		return e.get_meta(LAST)
	var p: Vector2 = e.global_position
	if e.has_method("aim_box"):
		var ab: Rect2 = e.aim_box()
		p = Vector2(e.global_position.x, ab.get_center().y)
	elif e is EnemyBase and (e as EnemyBase).sf != null and (e as EnemyBase).sf.has_meta("frames"):
		# AIM-1: box 0 of OPD frame 0 of the main sprite (exe: part +0x108[0] frame 0), only its mid-y; no box -> the position
		var fr: Array = (e as EnemyBase).sf.get_meta("frames")
		if not fr.is_empty() and not fr[0].boxes.is_empty():
			var b = fr[0].boxes[0]
			p.y = e.global_position.y + (e as EnemyBase).origin_shift.y + float(b.y) + float(b.h) * 0.5
	elif e.has_method("hurt_boxes"):
		var hb: Array = e.hurt_boxes()
		if not hb.is_empty():
			p = Vector2(e.global_position.x, (hb[0] as Rect2).get_center().y)
	e.set_meta(LAST, p)
	return p
