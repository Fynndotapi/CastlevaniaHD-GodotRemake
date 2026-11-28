## Charlotte's parts (CHARLOTTE.md): the Book of Binding swing on X (CharlotteAttack), the learned spells on the B slots (CharlotteSpells) and Bound Spells on RB
## (CharlotteBound, sets player.skill).
class_name CharlotteKit extends CharacterKit

func _init() -> void:
	char_id = 7
	def_path = "res://characters/charlotte/charlotte.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := CharlotteAttack.new()   # book swing on X
	player.add_child(atk)
	atk.setup_charlotte(player, stage, player.def, save)
	player.attack = atk
	var spells := CharlotteSpells.new()   # spells on B / Up+B / Side+B / Down+B
	player.add_child(spells)
	spells.setup_charlotte(player, stage, player.def, atk, save, atk.skill_ids)
	spells.stage = stage
	player.soul = spells
	var bound := CharlotteBound.new()   # RB Bound Spells (becomes player.skill)
	player.add_child(bound)
	bound.setup_bound(player, player.def, save)
