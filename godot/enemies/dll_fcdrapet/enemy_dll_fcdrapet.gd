# DLL_FcDraPet (Extra Stage "Origins", an invisible trigger object in the Dracula room), docs/enemies/DLL_FcDraPet.md. DLL `Origins/dll/enemy/DLL_FcDraPet.dll` (base 0x88c00000,
# PE _scratch/dllpe/DLL_FcDraPet.pe, annotated _scratch/dllann/FcDraPet.c): factory 0x88c113f0 (name "DLL_FcDraPet"), vtable 0x88c01d00: Load 0x88c11520 (vt+0x8), pre-think 0x88c11558
# (vt+0x18); Init / set.dat param / Update / damaged / death / Reset are the stub 0x88c11540. The class has NO part record (Load makes none), so nothing is drawn and the host registers
# no box; it only watches the player's room and raises its byte +0x3e (vt+0x34). Placed once by 00_10 at (1100, 550). Stats row: HP 9999, ATK 0, every resist 100.
class_name EnemyDllFcDraPet extends EnemyDllBase
const COMMON_OPD := "res://assets/enemies_dlc/02/dll_fccommon/fccommon"   # stand-in so the base class can load an OPD; the part is never shown

var watching := false        # +0x44c0: the player has been in the same room (latched)
var signal_raised := false   # +0x3e (vt+0x34): set by the pre-think once watching; the host reads it only for boss-flagged objects (+0xec = the DLL +0x3d flag, which this class sets: CONFIRMED 2026-11-15)

func _init() -> void:
	boss = true   # ctor 0x88c113f0: DLL +0x3d = 1 -> host +0xec (boss statScale row, boss cue hook; spawn 1 of 00_10, so not the stage boss)
	dying_state = 9
	wake_from = -1

func setup(dir_path: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir_path, enemy_json, p_target, is_hard)
	set_gravity(false)       # Load never calls vt+0x28c; no probes, event masks 0 (+0x44a4 = 2)
	spr.visible = false      # no part record

func _init_state() -> void:   # Init = the stub: the base Init (dir / flame flip) only
	dir = 1.0 if facing >= 0 else -1.0

func _think(_dt: float) -> void:   # pre-think 0x88c11558 (vt+0x18); the Update (vt+0x1c) is the stub
	if done:
		return
	if death_flag:
		death_flag = false
		_dying()
		return
	if not watching and _room(position) == _room(_tp()):   # +0x221 (own room) == +0x220 (the target's room)
		watching = true
	if watching and not signal_raised:
		signal_raised = true

func fight_started_3e() -> bool:   # DLL +0x3e: the pre-think latch (a player in its room); it never defeats (+0x3f is never raised)
	return signal_raised

func boxes() -> Array:       # no part: the host registers no box
	return []

func hurt_boxes() -> Array:
	return []

func _dying() -> void:       # the stub vt+0x80: INFERRED removed at once, nothing drawn
	spr.visible = false
	done = true
	removed = true

func _reset() -> void:
	super._reset()
	spr.visible = false
	watching = false
	signal_raised = false
