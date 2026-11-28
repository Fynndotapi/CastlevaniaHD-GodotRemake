# The owner's side of the Puppet Master swap (player update 0x82453680): for 0.5 s (0x82103838) the player cannot act, then it is put at the
# puppet's point (floor state reset: it falls when there is no floor there). Runs as the player's skill so the frame is owned meanwhile.
class_name SomaPuppetSwap extends CharacterSkill

var target := Vector2.ZERO
var time := 0.5
var _t := 0.0
var prev: CharacterSkill = null   ## the skill the swap replaced (Soma's weapon arts): put back when it ends
var _hidden := false

func start(p: Player, to: Vector2, t: float) -> void:
	player = p
	prev = p.skill
	target = to
	time = t
	_hide(true)

func blocks_grab() -> bool:   # SO-B2-9: enemy grabs are off during the swap
	return true

# SO-B2-9: the real Soma sprite is hidden (alpha 0) for the 0.5 s; the swap draw shows his copy (SomaSoulPuppet).
func _hide(on: bool) -> void:
	if player != null and player.spr != null:
		player.spr.modulate.a = 0.0 if on else 1.0
		_hidden = on

func busy() -> bool:
	return true

func _skill_update(dt: float) -> bool:
	_hide(true)
	_t += dt
	player.vel = Vector2.ZERO
	if _t < time:
		return true
	player.position = target
	player.fx = target.x
	player.fy = target.y
	player.vel = Vector2.ZERO
	player.on_ground = false   # vt+0x1e8 + ChangeState 8 (fall) when the new point has no floor; the normal step lands it otherwise
	_hide(false)
	player.skill = prev
	queue_free()
	return false
