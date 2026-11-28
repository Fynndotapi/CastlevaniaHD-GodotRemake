## What each character's DLL overrides in the generic player-attack systems (PlayerSystems): one data record per character, like the DLL getters.
## Per-type and per-row tables that only Soma and Alucard have live next to them (SomaWeaponTable, AlucardWeaponTable). Source: PLAYER_SYSTEMS.md 5c.
##   rehit_byte   which byte of the record's re-hit pair the character uses (0 for all but Alucard, who uses byte 1 unless it is 0xff)
##   swing_mode   0 normal; 1 weapon drawn behind the body during the swing, busy by the fire flag, no landing conversion (Alucard);
##                2 host hold path (Shanoa)
##   sound        true = the host plays the weapon sound of the record at the weapon hit object, false = never (Yoko, Maria: their own objects do)
##   sound_rows   weapon rows excluded from that sound (cast rows play it from their own object)
##   opd_count    weapon OPD numbers a record lists for the character
##   voice_listed the weapon types that keep the plain voice roll; any other type, the cestus and two-handers roll a variant (Soma's swing Enters; Alucard
##                INFERRED the same). Empty = the character only rolls the shared voice
class_name PlayerOverrides extends RefCounted

const SOMA := 1
const ALUCARD := 2
const JONATHAN := 3
const JULIUS := 4
const RICHTER := 5
const SHANOA := 6
const CHARLOTTE := 7
const YOKO := 8
const MARIA := 9
const SIMON := 10
const FUMA := 11

const VOICE_LISTED := [WeaponTypes.DAGGER, WeaponTypes.SWORD, WeaponTypes.GREATSWORD, WeaponTypes.RAPIER, WeaponTypes.SNAKE_SWORD, WeaponTypes.KATANA,
		WeaponTypes.AXE, WeaponTypes.CUDGEL, WeaponTypes.FIREARM, WeaponTypes.WHIP, WeaponTypes.LANCE]

const RECORDS := {
	SOMA: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [0x11, 0x43, 0x45, 0x47, 0x48, 0x4c, 0x8b], "opd_count": 1, "voice_listed": VOICE_LISTED},
	ALUCARD: {"rehit_byte": 1, "swing_mode": 1, "sound": true, "sound_rows": [7, 0x11, 0x22, 0x39, 0x6e, 0x78, 0x79, 0x8b, 0x8d], "opd_count": 1, "voice_listed": VOICE_LISTED},
	JONATHAN: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [], "opd_count": 1, "voice_listed": []},
	JULIUS: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [], "opd_count": 1, "voice_listed": []},
	RICHTER: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [], "opd_count": 1, "voice_listed": []},
	SHANOA: {"rehit_byte": 0, "swing_mode": 2, "sound": true, "sound_rows": [0x79, 0x85, 0x86, 0x89, 0x8a], "opd_count": 1, "voice_listed": []},
	CHARLOTTE: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [], "opd_count": 3, "voice_listed": []},
	YOKO: {"rehit_byte": 0, "swing_mode": 0, "sound": false, "sound_rows": [], "opd_count": 1, "voice_listed": []},
	MARIA: {"rehit_byte": 0, "swing_mode": 0, "sound": false, "sound_rows": [], "opd_count": 1, "voice_listed": []},
	SIMON: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [], "opd_count": 3, "voice_listed": []},
	FUMA: {"rehit_byte": 0, "swing_mode": 0, "sound": true, "sound_rows": [], "opd_count": 3, "voice_listed": []},
}

## The record of a character id (Soma's when unknown).
static func of(char_id: int) -> Dictionary:
	return RECORDS.get(char_id, RECORDS[SOMA])
