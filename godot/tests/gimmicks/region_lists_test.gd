# Headless test: godot --headless --path godot --script res://tests/gimmicks/region_lists_test.gd   (docs/COMBAT.md "Region lists", read 2026-11-15)
# Hit regions sit in three room lists by their flags' top bits (0x80000000 player side, 0x40000000 enemy side, else neutral); enemies query with mask 1 only (player-side
# attackers), so a neutral attacker (Rock, guillotine, shutter end boxes, ceilings, hammer head, rotate needle, fire pillar) hurts players only, and a neutral target
# (the SearchLight beam, flag 8) is never touched by player attacks or the dive kick. Godot: neutral attackers keep flags without bit 0x80000000, bit 0x40000000 and bit 8 (a bit-8
# region in stage.bones would be a contact target of CharacterAttack), and only the player-side gimmick regions (hammer strike, SearchLight circle) reach enemies.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _neutral_ok(flags: int) -> bool:
	return (flags & 0x80000000) == 0 and (flags & 0x40000000) == 0 and (flags & 0x8) == 0

func _init() -> void:
	var rows := {
		"Rock boulder 0x30001": RockBoulder.new().flags,
		"ceiling family 0x30081": GimmickCeiling.BASE_FLAGS,
		"guillotine 0x30021": GimmickGuillotine.new().flags,
		"fire pillar 0x30101": GimmickFirePillar.new().flags,
		"hammer head 0x30081": GimmickHammer.new().flags,
		"rotate needle 0x30081": GimmickRotateNeedle.new().flags,
		"shutterV end boxes 0x30081": GimmickShutter.FLAGS,
		"shutterH end boxes 0x30081": GimmickShutterH.FLAGS,
	}
	for k in rows:
		_check("neutral attacker %s: no player / enemy side bit, no bit 8 (players only, never a contact target)" % k, _neutral_ok(int(rows[k])), "0x%x" % int(rows[k]))
	_check("SearchLight crossing circle is player side (0x80080804): the one gimmick region that reaches enemies besides the hammer strike", (GimmickSearchLight.FLAGS & 0x80000000) != 0)
	# a neutral attacker must not offer the player-attack hooks (take_player_hit / struck): player attacks never hit neutral regions
	var b := RockBoulder.new()
	_check("Rock boulder: no take_player_hit / struck (not breakable, rule 9)", not b.has_method("take_player_hit") and not b.has_method("struck"))
	var sl := GimmickSearchLight.new()
	_check("SearchLight beam: not a stage.bones entry type (no harmful / hit_rects / struck): attacks and the kick never touch it", not ("harmful" in sl) and not sl.has_method("hit_rects") and not sl.has_method("struck"))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
