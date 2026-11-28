## Yoko's parts (YOKO.md): the Belnades Staff swing on X (YokoAttack) and the three spirit casts on the B slots (YokoSpells). No RB skill (her state list has no
## 0x25+), no commands, no guard: dllYoko sets no ability bit and no command table.
class_name YokoKit extends CharacterKit

func _init() -> void:
	char_id = 8
	def_path = "res://characters/yoko/yoko.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := YokoAttack.new()   # staff on X
	player.add_child(atk)
	atk.setup_yoko(player, stage, player.def)
	player.attack = atk
	var spells := YokoSpells.new()   # spirits on B / Up+B / Side+B / Down+B
	player.add_child(spells)
	spells.setup_yoko(player, stage, player.def, atk, save)
	spells.stage = stage
	player.soul = spells
