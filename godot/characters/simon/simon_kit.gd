## Simon's parts (SIMON.md): the whip lash with the three whip levels (SimonAttack), the subweapon throw on the B slots (BelmontSubweapons; a
## crouching throw stands him up, the first knife spawns 8 px nearer and 6 px lower), and the weapon skill (SimonSkill: down, down-forward,
## forward + X fires the Vampire Killer shot). No held whip (dllSimon has no state 0x2a / 0x2b and no effect-10 ability bit), no Guard, no arts.
class_name SimonKit extends CharacterKit

func _init() -> void:
	char_id = 10
	def_path = "res://characters/simon/simon.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := SimonAttack.new()   # whip lash on X
	player.add_child(atk)
	atk.setup_whip_attack(player, stage, player.def, save)
	player.attack = atk
	var throws := BelmontSubweapons.new()   # subweapons on B / Up+B / Side+B / Down+B
	player.add_child(throws)
	throws.setup_belmont(player, stage, player.def, atk, save)
	throws.stage = stage
	throws.knife_shift = Vector2(-8.0, 6.0)
	player.soul = throws
	var skill := SimonSkill.new()   # weapon skill; becomes player.skill
	player.add_child(skill)
	skill.setup_skill(player, save, atk, throws)
