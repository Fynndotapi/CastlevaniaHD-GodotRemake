## Builds one character's parts onto a Player: the weapon swing (Player.attack), the B-button casts (Player.soul) and the RB skill
## (Player.skill). One subclass per character, registered in CharacterRegistry. ARCHITECTURE.md "CharacterKit and CharacterRegistry".
class_name CharacterKit extends RefCounted

## Character record id (Soma 1, Alucard 2, Jonathan 3, Shanoa 6, Charlotte 7).
var char_id := 0
## The character's CharacterDef resource (characters/<name>/<name>.tres).
var def_path := ""

## The CharacterDef that Player.def gets before the player enters the tree.
func player_def() -> CharacterDef:
	return load(def_path) as CharacterDef

## Creates the parts as children of `player` and sets player.attack, player.soul and player.skill.
func build(player: Player, stage: StageObjects, save: SaveData) -> void:
	_build(player, stage, save)

## Virtual: create and wire the character's parts.
func _build(_player: Player, _stage: StageObjects, _save: SaveData) -> void:
	pass
