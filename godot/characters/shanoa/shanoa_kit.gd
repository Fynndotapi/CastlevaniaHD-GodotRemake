## Shanoa's parts (SHANOA.md): the weapon swing on X / Y (ShanoaAttack, Confodere in both hands at the start), the glyph casts on the B slots (ShanoaGlyphs) and
## Magnes on RB (ShanoaMagnes, the RB glyph slot; sets player.skill).
class_name ShanoaKit extends CharacterKit

func _init() -> void:
	char_id = 6
	def_path = "res://characters/shanoa/shanoa.tres"

func _build(player: Player, stage: StageObjects, save: SaveData) -> void:
	var atk := ShanoaAttack.new()   # rapier on X / Y
	player.add_child(atk)
	atk.setup_shanoa(player, stage, player.def, save)
	player.attack = atk
	var glyphs := ShanoaGlyphs.new()   # glyphs on B / Up+B / Side+B / Down+B
	player.add_child(glyphs)
	glyphs.setup_shanoa(player, stage, player.def, atk, save)
	glyphs.stage = stage
	player.soul = glyphs
	var magnes := ShanoaMagnes.new()   # RB: Magnes (becomes player.skill)
	player.add_child(magnes)
	magnes.setup_magnes(player, save)
