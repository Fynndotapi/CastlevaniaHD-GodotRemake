## Richter's parts (RICHTER.md): the whip lash (RichterAttack), the subweapon throw on the B slots (BelmontSubweapons; a crouching throw stands him up),
## the held whip (BelmontHeldWhip, 16 links) and the five martial arts (BelmontArts with RichterArts: Uppercut, Tackle, RB Spin Kick, LB Somersault,
## Sliding Kick). He has no Guard: RB is the Spin Kick.
class_name RichterKit extends CharacterKit

func _init() -> void:
	char_id = 5
	def_path = "res://characters/richter/richter.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := RichterAttack.new()   # whip lash on X
	player.add_child(atk)
	atk.setup_whip_attack(player, stage, player.def, save)
	player.attack = atk
	var throws := BelmontSubweapons.new()   # subweapons on B / Up+B / Side+B / Down+B
	player.add_child(throws)
	throws.setup_belmont(player, stage, player.def, atk, save)
	throws.stage = stage
	player.soul = throws
	var whip := BelmontHeldWhip.new()   # held whip (state 0x2a)
	whip.links = 16
	whip.hand_stand = Vector2(26.0, -30.0)
	whip.hand_crouch_y = -14.0
	whip.hand_air_down = Vector2(26.0, -30.0)
	whip.air_down_pose = false       # RH-H1: Richter's air hold has no pi/4 down pose (Enter 0x83371f50, angle 0)
	whip.landing_down_exits = false  # RH-H2: a landing never leaves the hold (Update 0x833720d0)
	whip.anim_ids = [0xbb, 0xbc, 0xbd, 0xbd]
	player.add_child(whip)
	whip.setup_whip(player, atk, null)
	atk.held_whip = whip
	var arts := BelmontArts.new()   # martial arts; becomes player.skill and forwards the held-whip hooks
	player.add_child(arts)
	arts.setup_arts(player, RichterArts.table(), save, whip)
