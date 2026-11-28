## Maria's parts (MARIA.md): the Doves cast on X (MariaAttack, which drives MariaSpells), the Four Sacred Beasts and the Hymn on the B slots (MariaSpells) and Xuan Wu
## on RB (MariaXuanWu). No commands, no martial arts, no guard: dllMaria sets no ability bit and no command table.
class_name MariaKit extends CharacterKit

func _init() -> void:
	char_id = 9
	def_path = "res://characters/maria/maria.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := MariaAttack.new()   # Doves on X
	player.add_child(atk)
	atk.setup_maria(player, stage, player.def)
	player.attack = atk
	var spells := MariaSpells.new()   # beasts / Hymn on B / Up+B / Side+B / Down+B
	player.add_child(spells)
	spells.setup_maria(player, stage, player.def, atk, save)
	spells.stage = stage
	player.soul = spells
	atk.spells = spells
	var rb := MariaXuanWu.new()   # RB Xuan Wu (becomes player.skill)
	player.add_child(rb)
	rb.setup_xuan_wu(player, player.def)
