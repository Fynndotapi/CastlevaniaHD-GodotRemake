## Soma's parts: weapon swing (SomaAttack), bullet souls (SomaSoulAttack) and the RB guardian soul driver (SomaGuardian).
class_name SomaKit extends CharacterKit

func _init() -> void:
	char_id = 1
	def_path = "res://characters/soma/soma.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := SomaAttack.new()   # basic weapon attack; key X / J / Ctrl
	player.add_child(atk)
	atk.setup_default(player, stage)
	player.attack = atk
	var soul := SomaSoulAttack.new()   # bullet souls: B / Down+B / Left-Right+B / Up+B
	player.add_child(soul)
	soul.setup(player, stage, [], atk)
	soul.stage = stage
	soul.souls.save = save   # soul levels are the save item bytes; chests, pickups and kills must share one save
	player.soul = soul
	var guardian := SomaGuardian.new()   # RB guardian soul toggle + MP drain; key Q, pad RB
	player.add_child(guardian)
	guardian.setup(player, stage, soul.souls, soul)
	guardian.stage = stage
	var arts := WeaponArts.new()   # weapon arts: down, down-forward, forward + X / Y (state 0x25); becomes player.skill
	player.add_child(arts)
	arts.setup_weapon_arts(player, save, player.skill)
