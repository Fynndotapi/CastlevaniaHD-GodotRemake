## Yoko's staff swing (X): the shared host swing (CharacterAttack) with dllYoko's data (YOKO.md 2): the Belnades Staff (weaponset row 113, global id 164, ATK 1 / 60,
## re-hit 28 f), the body anims 0x49 stand / 0x4a crouch / 0x4b air with the recoveries 0x4d / 0x4e. The staff has no weapon sprite and pushes no host object: the
## hit boxes are box 1 of her own OPD frames (OPD box 0 = body; the host player box pass 0x8244a450 reads only boxes 0 and 1, box 1 = the attack box, PLAYER_PHYSICS.md
## "Hitboxes"): live on every frame that has one, the wind-up frames included (the same rule as Julius / Richter / Fuma; YOKO.md 2).
class_name YokoAttack extends CharacterAttack

const STAFF_ID := 164                 # global item id of weaponset row 113 Belnades Staff (START_EQUIPMENT hand 0)
## Body anims (DLL ids): stand, crouch, air, stand recovery, crouch recovery (Enters 0x834012c8 / 0x834013b0.. / 0x83401518; the air one has no recovery).
const ANIMS := [0x49, 0x4a, 0x4b, 0x4d, 0x4e]

var def: CharacterDef

func setup_yoko(p: Node2D, st: StageObjects, d: CharacterDef) -> void:
	def = d
	setup(p, "", {}, d.str_stat, [])
	stage = st
	set_default_weapon()

func _load_default() -> void:   # hand 1 empty -> the Belnades Staff
	var d := ItemDef.of(STAFF_ID)
	if d == null:
		return
	hand_defs[0] = d
	_load_hand(0)

func set_default_weapon() -> void:
	cancel()
	hand_defs[0] = ItemDef.of(STAFF_ID)
	hand_defs[1] = null
	_load_hand(0)

## Hand 2 does nothing for Yoko (slot mask 0x4ffc, as Charlotte).
func set_hands(d0: ItemDef, _d1: ItemDef) -> void:
	super.set_hands(d0, null)

func request(req_kind := 0) -> bool:
	if req_kind != 0:
		return false
	return super.request(req_kind)

func _opd(aid: int) -> int:
	return maxi(def.opd_of(aid), 0) if def != null else 0

func _resolve_body() -> void:
	for i in 3:
		body_ids[i] = _opd(ANIMS[i])
	recovery_ids = [_opd(ANIMS[3]), _opd(ANIMS[4])]

func _on_swing_start() -> void:
	body_ticks = _measure_body()

func body_names() -> Array:   # every swing and recovery anim: they play once
	var out := []
	for a in ANIMS:
		if def != null and def.opd_of(a) >= 0:
			out.append("a%03d" % _opd(a))
	return out

## Step of the body anim at the current tick, -1 when the player sprite is not loaded or the anim is over.
func _body_step() -> int:
	if not ("spr" in player) or player.spr == null or player.spr.sprite_frames == null:
		return -1
	var f: SpriteFrames = player.spr.sprite_frames
	var n := body_anim()
	if not f.has_animation(n):
		return -1
	var t := 0.0
	for i in f.get_frame_count(n):
		t += f.get_frame_duration(n, i)
		if tick < t:
			return i
	return -1

func replay_body() -> bool:   # boxes() below = the body animation's box 1: ReplayBody (the copy's body sprite is the owner's)
	return true

## World attack boxes: OPD box 1 of the current swing frame (mirrored by facing).
func boxes() -> Array:
	var out := []
	if not attacking:
		return out
	var st := _body_step()
	if st < 0:
		return out
	var bs := HitCheck.frame_boxes(player.spr.sprite_frames, body_anim(), st)
	if bs.size() > 1:   # only boxes 0 and 1 are ever read (0x8244a450)
		out.append(SpriteFlip.box(bs[1], player.position, _facing() < 0))
	return out

func _show() -> void:   # no weapon sprite
	spr.visible = false
