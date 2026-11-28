## Alucard's parts: weapon swing (AlucardAttack), dark magic on the B slots (AlucardSpells) and the RB Mist form (AlucardMist).
class_name AlucardKit extends CharacterKit

func _init() -> void:
	char_id = 2
	def_path = "res://characters/alucard/alucard.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := AlucardAttack.new()   # sword swing
	player.add_child(atk)
	atk.setup_alucard(player, stage, player.def)
	player.attack = atk
	var spells := AlucardSpells.new()   # spells on B / Up+B / Forward+B / Down+B
	player.add_child(spells)
	spells.setup_alucard(player, stage, player.def, atk, save)
	spells.stage = stage
	player.soul = spells
	var mist := AlucardMist.new()   # RB Mist form (sets player.skill)
	player.add_child(mist)
	mist.setup(player, player.def)
	var shield := AlucardShield.new()   # SH-G1 shield guard (X / Y held with a type 0xe item)
	player.add_child(shield)
	shield.setup_shield(player, atk)
	mist.shield = shield
	player.guard_shield = shield
	var arts := WeaponArts.new()   # weapon arts: down, down-forward, forward + X / Y (state 0x27); wraps the Mist and becomes player.skill
	player.add_child(arts)
	arts.setup_weapon_arts(player, save, player.skill)
