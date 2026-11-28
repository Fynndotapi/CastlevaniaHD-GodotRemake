## Fuma's parts (FUMA.md): the Pulse Blade swing with its pulse shots (FumaAttack), the subweapon throw on the B slots (FumaSubweapons: War Drum,
## Hexplosives, Throwing Star). No skill, no arts, no held whip, no Guard: dllFuma sets no ability bit and no command table.
class_name FumaKit extends CharacterKit

func _init() -> void:
	char_id = 11
	def_path = "res://characters/fuma/fuma.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := FumaAttack.new()   # sword on X
	player.add_child(atk)
	atk.setup_whip_attack(player, stage, player.def, save)
	player.attack = atk
	var throws := FumaSubweapons.new()   # subweapons on B / Up+B / Side+B / Down+B
	player.add_child(throws)
	throws.setup_belmont(player, stage, player.def, atk, save)
	throws.stage = stage
	player.soul = throws
	atk.throws = throws
