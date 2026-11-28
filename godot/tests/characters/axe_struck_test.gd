# Headless test: godot --headless --path godot --script res://tests/characters/axe_struck_test.gd
# AT-P2-4 (docs/attacks/subweapon/axe.md "Player axe struck by guards and enemy shots"): the player axe (Jonathan subweapon / Soma Axe Knight soul)
# is reversed (harmless, gravity on, n += 1) by an enemy guard region or by the attack box of an enemy shot; an enemy body or a partner's shot does nothing.
extends SceneTree
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

class ShotStub extends Node2D:   # an enemy shot: harmful, one box
	var harmful := true
	var dead := false
	var rect := Rect2()
	func hit_rects() -> Array:
		return [rect]

class Body extends Node2D:       # an enemy body without guard
	var hp := 1000.0
	var removed := false
	var rect := Rect2()
	func hurt_boxes() -> Array:
		return [rect]
	func receive_hit(power: float, _flags := 0) -> float:
		return power

class Guarded extends Body:      # a stub enemy with a guard region (shield up)
	func guard_boxes() -> Array:
		return [rect]

func _axe(sp: CharacterSpells, at: Vector2) -> SomaSoulAxe:
	var ax := SomaSoulAxe.new()
	ax.setup_soul(1, 1, 10.0)
	ax.position = at
	root.add_child(ax)
	sp.shots.append(ax)
	return ax

func _init() -> void:
	var st := StageObjects.new()
	root.add_child(st)
	var sp := CharacterSpells.new()
	root.add_child(sp)
	sp.stage = st
	await physics_frame
	var at := Vector2(300, 300)
	var box := Rect2(at - Vector2(12, 12), Vector2(24, 24))
	# 1. an enemy shot touching the axe reverses it, once
	var ax := _axe(sp, at)
	var v0 := ax.vel
	var shot := ShotStub.new()
	shot.rect = box
	st.bones = [shot]
	sp._physics_process(1.0 / 60.0)
	_eq("enemy shot: harmless", ax.harmful, false)
	_eq("enemy shot: gravity on", ax.grav, true)
	_eq("enemy shot: n += 1", ax.n, 1)
	_eq("enemy shot: velocity reversed", ax.vel, -v0)
	sp._physics_process(1.0 / 60.0)
	_eq("enemy shot: only once", ax.n, 1)
	# 2. a stub enemy with guard_boxes does the same
	sp.shots.clear()
	ax = _axe(sp, at)
	st.bones = []
	var g := Guarded.new()
	g.rect = box
	root.add_child(g)
	sp.enemies = [g]
	sp._physics_process(1.0 / 60.0)
	_eq("guard: reversed + harmless + gravity", [ax.harmful, ax.grav, ax.n], [false, true, 1])
	# 3. an enemy body without guard leaves it harmful
	sp.shots.clear()
	ax = _axe(sp, at)
	var b := Body.new()
	b.rect = box
	root.add_child(b)
	sp.enemies = [b]
	sp._physics_process(1.0 / 60.0)
	_eq("body without guard: still harmful", [ax.harmful, ax.n], [true, 0])
	# 4. a co-op partner's shot (net shot) and another player axe do not touch it
	sp.enemies = []
	var partner := ShotStub.new()
	partner.rect = box
	st.net_shots[1] = partner
	var other := _axe(sp, at)
	st.bones = [partner, other]
	sp.shots = [ax]
	sp._physics_process(1.0 / 60.0)
	_eq("partner shot / other player axe: untouched", [ax.harmful, ax.n], [true, 0])
	# 5. a shot that does not overlap does nothing
	st.net_shots.clear()
	var far := ShotStub.new()
	far.rect = Rect2(Vector2(900, 900), Vector2(10, 10))
	st.bones = [far]
	sp._physics_process(1.0 / 60.0)
	_eq("far shot: untouched", ax.harmful, true)
	# BS-I-2: knock direction = the attacking region's vector (not the contact direction)
	var ek := EnemyAxe.new()
	root.add_child(ek)
	for case in [[50.0, Vector2(600, 0), Vector2(50, 0)], [150.0, Vector2.ZERO, Vector2(70, 200)], [0.0, Vector2(1, 0), Vector2(70, 200)]]:
		ek.position = Vector2(0, 0); ek.harmful = true; ek.dead = false; ek.vel = Vector2(-70, -200)
		ek.hit_from = Vector2(0, -20); ek.hit_knock = case[0]; ek.hit_vec = case[1]
		ek.take_player_hit(1.0, 0, Vector2.ZERO)
		_eq("knock %s vec %s" % [case[0], case[1]], ek.vel, case[2])
	ek.harmful = true; ek.vel = Vector2(-70, -200); ek.hit_knock = 100.0; ek.hit_vec = Vector2(1, 0)
	ek.on_guarded()
	_eq("on_guarded still reverses", ek.vel, Vector2(70, 200))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
