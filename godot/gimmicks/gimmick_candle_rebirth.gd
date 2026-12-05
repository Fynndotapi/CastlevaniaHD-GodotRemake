# candleRebirth (class table 0x821d7ac8; create 0x82383488, vtable 0x821e5cd0, Init 0x82383580, break 0x82383838, drop roll 0x823838a0, failed roll 0x82383600,
# tick 0x82383788; docs/gimmicks/candleRebirth.md). The base candle (the `Candle` of stage_objects.gd) that comes back 10 s after each break until it has been broken more
# than the limit p2 times; then it rolls its drop (item p3, chance p4 per mille; default item 7 at 500) or fires the class-0xb shot. Never placed in a shipped stage.
# Built: break counter, 10 s re-arm (tick state 4: re-arm flag set -> back to state 1), the drop roll. Failed roll: the level-1 Grenade shot (fix 2, StageObjects._candle_grenade; class 0xb = factory 1 row 11).
# `rolled` is also emitted with dropped = false.
class_name GimmickCandleRebirth extends Node

signal rolled(dropped: bool, item_id: int)
signal failed_shot(at: Vector2, left: bool, vec: Vector2)   # the class-0xb shot (fix 2): candle point, facing-left flag (burst x <= 0), burst vector

const REARM := 10.0             # 0x82103b00
const DEFAULT_CHANCE := 500     # per mille
const DEFAULT_ITEM := 7         # money tier 7

var candle: Node2D = null
var limit := -1                 # +0x1d0 = p2 (signed; < 0 = never exhausted)
var count := 0                  # +0x1d4
var item_id := -1               # +0x1d8 (-1 = unset)
var chance := -1                # +0x1dc (-1 = unset)
var rearm := true               # +0x1cc
var clock := 0.0                # +0x1c8
var state := 1                  # 1 standing, 4 broken (waiting to re-arm or dead)
var failed_shots := 0           # the class-0xb shots fired (tests)
var dead := false
var rng := RandomNumberGenerator.new()

static func item_of(p3: int) -> int:   # setItem packing 0x821d4878[p3 >> 16] + (p3 & 0xffff)
	var cat := (p3 >> 16) & 0xffff
	if cat < GimmickSetItem.BASE.size():
		return int(GimmickSetItem.BASE[cat]) + (p3 & 0xffff)
	return p3 & 0xffff

static func attach(c: Node2D, p: Array) -> GimmickCandleRebirth:
	var g := GimmickCandleRebirth.new()
	g.candle = c
	var raw := int(p[2]) if p.size() > 2 else -1
	g.limit = raw if raw < 0x80000000 else raw - 0x100000000
	if p.size() > 4:   # params longer than 0x13 bytes: item + chance
		g.item_id = item_of(int(p[3]))
		g.chance = int(p[4])
	g.rng.randomize()
	c.add_child(g)
	c.broke.connect(g._on_break)
	return g

func _on_break(_c) -> void:   # 0x82383838
	count += 1
	state = 4
	clock = 0.0
	if limit >= 0 and count > limit:
		rearm = false
		_roll()

func _roll() -> void:   # 0x823838a0
	var ch := chance if (chance >= 0 and item_id >= 0) else DEFAULT_CHANCE
	var id := item_id if (chance >= 0 and item_id >= 0) else DEFAULT_ITEM
	if rng.randi_range(0, 999) < ch:
		rolled.emit(true, id)
	else:
		failed_shots += 1
		var vec := Vector2.ZERO   # burst vector +0x16c = candle - attacker (candle.md "Burst vector sense"; none known -> zero, the exe floors the length)
		if is_instance_valid(candle.breaker) and candle.breaker is Node2D:
			vec = candle.position - (candle.breaker as Node2D).position
		failed_shot.emit(candle.position, vec.x <= 0.0, vec)
		rolled.emit(false, -1)

func _physics_process(dt: float) -> void:
	if state != 4 or dead:
		return
	if not rearm:   # tick state 4: re-arm flag clear -> dead (as the base candle)
		dead = true
		return
	clock += minf(dt, Player.DT_MAX)
	if clock >= REARM:   # back to state 1: the candle stands again
		state = 1
		clock = 0.0
		candle.broken = false
		candle.breaker = null
		candle.visible = true
		candle.add_to_group("breakables")


# The failed-roll grenade's blast as a neutral attacker (candleRebirth.md "Blast targets", CONFIRMED 2026-12-05): the exe registers the grenade's blast box with the flags of the
# Grenade row minus bits 30-31 (no owner side, so it lands in the room's neutral list): it hurts every player (strong hit: 0x20000 without bit 31 = thrown back), power 10 flat
# (the row's o0a: the candle is no player handle), and never an enemy. Listed in stage.bones like the other neutral attackers (Rock, guillotine); the player damage walk reads
# harmful / hit_rects / atk / flags / knock_strong. Not built: the grenade's own re-hit time (the blast lasts 0.3 s and the player's hurt state covers it).
class NeutralBlast extends Node2D:
	var grenade: BelmontGrenade = null
	var atk := 10.0
	var flags := 0
	var knock_strong := true
	var harmful: bool:
		get: return is_instance_valid(grenade) and grenade.exploding and not grenade.dead
	var dead: bool:
		get: return not is_instance_valid(grenade) or grenade.dead

	static func make(g: BelmontGrenade, power: float, hit_flags: int) -> NeutralBlast:
		var n := NeutralBlast.new()
		n.grenade = g
		n.atk = power
		n.flags = hit_flags
		n.knock_strong = (hit_flags & 0x20000) != 0 and (hit_flags & 0x80000000) == 0
		n.position = g.position
		return n

	func hit_rects() -> Array:
		return [grenade.blast_rect()] if harmful else []

	func _physics_process(_dt: float) -> void:
		if not is_instance_valid(grenade) or grenade.dead:
			var host := get_parent()
			if host != null and "bones" in host:
				host.bones.erase(self)
			queue_free()
			return
		position = grenade.position
