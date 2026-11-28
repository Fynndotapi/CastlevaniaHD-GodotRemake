## Julius's parts (JULIUS.md): the whip lash in nine directions on X and RB (JuliusAttack), the subweapon throw on the B slots (BelmontSubweapons; a crouching
## throw stands him up), the held whip started in the lash's direction (JuliusHeldWhip, 16 links), the magnet swing from an RB lash (JuliusSwing, the RB
## personal skill "Swing Whip") and the two command arts (BelmontArts with JuliusArts: Omnia Vanitas, Uppercut). No Guard.
class_name JuliusKit extends CharacterKit

func _init() -> void:
	char_id = 4
	def_path = "res://characters/julius/julius.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := JuliusAttack.new()   # whip lash on X and RB
	player.add_child(atk)
	atk.setup_whip_attack(player, stage, player.def, save)
	player.attack = atk
	var throws := BelmontSubweapons.new()   # subweapons on B / Up+B / Side+B / Down+B
	player.add_child(throws)
	throws.setup_belmont(player, stage, player.def, atk, save)
	throws.stage = stage
	player.soul = throws
	var swing := JuliusSwing.new()   # magnet swing 0x28 / launch 0x29
	player.add_child(swing)
	swing.setup_swing(player, atk)
	var whip := JuliusHeldWhip.new()   # held whip (state 0x27) over the swing
	player.add_child(whip)
	whip.setup_whip(player, atk, swing)
	whip.swing = swing
	atk.held_whip = whip
	var arts := BelmontArts.new()   # command arts; becomes player.skill and forwards the held-whip / swing hooks
	player.add_child(arts)
	arts.setup_arts(player, JuliusArts.table(), save, whip)
