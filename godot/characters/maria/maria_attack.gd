## Maria's X button (MARIA.md 2): the Doves are a cast, not a swing. Weapon row 77 Doves (global id 128, ATK 1 / 38, re-hit 20 f), body anims 0x49 stand / 0x4a crouch /
## 0x4b air (OPD 29 / 30 / 31), no recovery, no swing box: the press hands the cast to MariaSpells (kind 0), which pushes the Doves at the Enter. Her slot 1 (Y) is disabled.
class_name MariaAttack extends CharacterAttack

const DOVES_ID := 128                 # global item id of weaponset row 77 Doves (START_EQUIPMENT hand 0)

var def: CharacterDef
var spells: MariaSpells = null

func setup_maria(p: Node2D, st: StageObjects, d: CharacterDef) -> void:
	def = d
	setup(p, "", {}, d.str_stat, [])
	stage = st
	set_default_weapon()

func _load_default() -> void:
	var d := ItemDef.of(DOVES_ID)
	if d == null:
		return
	hand_defs[0] = d
	_load_hand(0)

func set_default_weapon() -> void:
	cancel()
	hand_defs[0] = ItemDef.of(DOVES_ID)
	hand_defs[1] = null
	_load_hand(0)

func set_hands(d0: ItemDef, _d1: ItemDef) -> void:
	super.set_hands(d0, null)

func _weapon_dir(_d: ItemDef) -> String:   # the doves are the shot's own look (wpa5, placeholder); no weapon sprite on the player
	return ""

func request(req_kind := 0) -> bool:
	if req_kind != 0 or spells == null:
		return false
	return spells.request_doves()

func body_names() -> Array:
	return []

func _show() -> void:
	spr.visible = false
