class_name PlayerVacuum extends RefCounted
## Persephone's vacuum, player side (DLL state 0x1d; enemies/pros.md "Suction"), moved out of player.gd (M10 P4).
## The state fields (vacuum, vacuum_hold) and VACUUM_VOICE stay on Player; Player._vacuum_step forwards here.

var own: Player

func _init(o: Player) -> void:
	own = o

## Persephone's vacuum, player side (read 2026-11-15, enemies/pros.md "Suction"). Host 0x8244b018 every frame, after the body region: unless 0x82451df8
## (untouchable 0x82451e70, or any running entry in the victim re-hit list +0xb34), the target point (0x82448730) lies in an enemy suction point
## (0x823c3718, mask 0x40000000), the DLL is female (vt+0x248 = 1: Charlotte, Yoko, Maria, Shanoa = CharacterDef.slide_se2), 0x82455910 finds room to
## stand at the feet (the tile column between the rect top and the standing rect top, vt+0x290(.., 1); Godot can_stand) and the motion mode
## vt+0x28c (obj+0x134) is 0 or 1 (on the ground, crouch / slide included): DLL vt+0x214(0xd) = hit type 0xd, which the running state's hurt check
## (0x831caa40) turns into state 0x1d, and 0x8244d438 clears the two hand weapon objects (fields +0x70..+0x84; meaning not traced, Godot cancels the
## swing / cast). Enter 0x831c85b0: hurt voice 0x831c8018 (hit type 0xd -> variant vt+0x478: Charlotte 0x48 VX_CHA_ETC3, Yoko 0x4a VX_YOK_ETC5,
## Maria 0x46 VX_MAR_ETC1, Shanoa 0 = none), motion mode 0, anim 0xfd (OPD `tyaku`), speeds / accelerations 0. Update 0x831c8680: dead -> death;
## hit type 0 -> idle (vt+0x158(1)); 0xd -> cleared (stay); another hit type -> the normal hurt dispatch. No pull, no damage of its own: the player
## just stands still while the vacuum covers the target point, and Shanoa's Update also tries Magnes (Godot: the skill block runs first).
func _vacuum_step() -> bool:
	var caught := _vacuum_catch()
	if caught and not own.vacuum:
		_enter_vacuum()
	if not own.vacuum:
		return false
	if own.dead or own.hurt_t > 0.0 or own.knock or own.stone or own.held_by != null:   # another hit type / state took over
		own.vacuum = false
		return false
	if caught:
		own.vacuum_hold = true
	elif own.vacuum_hold:
		own.vacuum_hold = false   # the update clears the last 0xd ...
	else:
		own.vacuum = false        # ... and the next one returns to idle (state 1)
		return false
	own.vel = Vector2.ZERO
	own.air_mvx = 0.0
	own.air_ax = 0.0
	own._play_dll(0xfd)
	return true

func _vacuum_catch() -> bool:
	if own.dead or own.in_maiden or own.def == null or not own.def.slide_se2 or not own.on_ground:
		return false
	if own.ailments != null and own.ailments.untouchable():
		return false
	if own.damage != null and not own.damage.rehit_list.is_empty():
		return false
	return SuctionPoints.hit(false, own.target_point()) and own.can_stand()

func _enter_vacuum() -> void:
	own.vacuum = true
	own.vacuum_hold = true
	if own.attack != null:
		own.attack.cancel()
	if own.soul != null:
		own.soul.cancel()
	own.slide_t = -1.0; own.dash_t = -1.0; own.land = 0
	own.crouching = false
	if own.damage != null:
		own.damage.hit_type = 0
	SePlayer.voice(int(Player.VACUUM_VOICE.get(own.def.key, 0)), own.position, own)
