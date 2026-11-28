## Jonathan's parts: the whip lash (JonathanAttack), the subweapon throw on the B slots (BelmontSubweapons), the RB Guard (BelmontGuard), the held whip (BelmontHeldWhip) and the
## command martial arts (BelmontArts over the Guard, rows from JonathanArts).
class_name JonathanKit extends CharacterKit

func _init() -> void:
	char_id = 3
	def_path = "res://characters/jonathan/jonathan.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := JonathanAttack.new()   # whip lash on X
	player.add_child(atk)
	atk.setup_jonathan(player, stage, player.def, save)
	player.attack = atk
	var throws := BelmontSubweapons.new()   # subweapons on B / Up+B / Side+B / Down+B
	player.add_child(throws)
	throws.setup_belmont(player, stage, player.def, atk, save)
	throws.stage = stage
	player.soul = throws
	var guard := BelmontGuard.new()   # RB Guard (sets player.skill)
	player.add_child(guard)
	guard.setup(player, player.def)
	var whip := BelmontHeldWhip.new()   # held whip (state 0x2b) over the Guard
	player.add_child(whip)
	whip.setup_whip(player, atk, guard)
	atk.held_whip = whip
	var arts := BelmontArts.new()   # command arts; becomes player.skill and forwards the held-whip / Guard hooks
	player.add_child(arts)
	arts.setup_arts(player, JonathanArts.table(), save, whip)
