# Victim-side hit walk of a replayed attack (docs/SURVIVAL.md RP-2): a child of an object the receiving console spawned from another player's attack record.
# It tests the object's regions against the LOCAL player's body only (never enemies or candles: the host owns those; never a copy: a copy takes no damage) and
# hands a touch to NetSession.replay_judge (Pvp.victim_hit + the PVP_REPORT to the attacker). A landed hit starts the re-hit time; an ignored one (invincible, blocked) tries again next frame.
# `on_touch` (optional) runs at every contact, judged or not: the object's own after-hit slot (a thrown sickle / tomahawk / bullet ends on its first contact, as on the owner's console).
class_name ReplayVictim extends Node
var replay: AttackReplay = null
var attacker := 0               # the owner's roster slot
var regions: Callable = Callable()   # -> Array of world Rect2 / HitQuad (the object's hit regions this frame)
var on_touch: Callable = Callable()
var power := 0.0
var flags := 0
var rehit := 0.0
var _cool := 0.0

func _init() -> void:
	process_physics_priority = -1   # before the owner object advances its animation / position: the regions of the frame the owner's console tested

func _physics_process(dt: float) -> void:
	_cool = maxf(_cool - minf(dt, Player.DT_MAX), 0.0)
	if replay == null or not regions.is_valid():
		return
	var victim := replay.local_player()
	if victim == null or victim.dead:
		return
	var rs: Array = regions.call()
	if rs.is_empty() or not HitCheck.any(rs, victim.body_rect()):
		return
	if _cool > 0.0:
		return
	var src := get_parent() as Node2D
	var x: float = src.global_position.x if src != null else victim.position.x
	var judged := replay.net.replay_judge(attacker, power, flags, x, Vector2.INF)
	if on_touch.is_valid():
		on_touch.call()
	if judged:
		_cool = rehit
