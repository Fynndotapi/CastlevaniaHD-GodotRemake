## Richter's weapon swing (X): the Belmont whip lash (BelmontWhip) with dllRichter's data (RICHTER.md 2): lash anims 0xbb stand / 0xbc crouch /
## 0xbd air (no air-falling variant, no recoveries), always the horizontal stroke (vt+0x414 returns 0), the canvas-origin wp74 whip sprite drawn at the feet.
class_name RichterAttack extends BelmontWhip

func _init() -> void:
	start_whip = 174
	stand_anim = 0xbb
	crouch_anim = 0xbc
	air_rise_anim = 0xbd
	air_fall_anim = 0xbd
	stand_recovery = -1
	crouch_recovery = -1
	crouch_offset_y = 16.0   # weapon at host position + 40 crouching, + 24 standing; the host position is 24 px above the feet
	diagonal = false
	weapon_pivot = true
