class_name GergothVacuum extends RefCounted
# Split out of EnemyGergoth (M10 P4, pure move): the code below is the enemy's own, with member access through `g`.

var g: EnemyGergoth

func _init(p_g: EnemyGergoth) -> void:
	g = p_g

# Vacuum particles (0x8229bc08 init, 0x8229be10 update, drawn in state 10 by the Draw slot with p_com00 frame rand(0, 6) + 5 = "brock05..10"): 16 of them, each
# waits frand(0.01, 0.5) s, then is drawn flying from a point mouth + (s x frand(50, 300), frand(-300, 300)) (s = the facing sign) to the mouth with
# factor k t^2 (k = frand(1, 2), capped at 1) and a spin frand(0, pi) x s rad/s; within 16 px of the mouth it respawns (wait frand(0, 0.05)); no respawn after
# the first 2 s of the inhale (+0xf464). Path: quadratic Bezier 0x825c1e60 via mouth + (128 s, 0); drawn with palette shift 0x73 (holder +0xf42c).
func _vac_init() -> void:
	_vac_clear()
	var m := g._mouth()
	for i in g.VAC_N:
		var d := {"on": false, "wait": g.rng.randf_range(0.01, 0.5), "t": 0.0, "ang": 0.0, "spr": null}
		_vac_respawn(d, m)
		g.vac_p.append(d)

func _vac_respawn(d: Dictionary, m: Vector2) -> void:
	d.start = m + Vector2(g.facing * g.rng.randf_range(50.0, 300.0), g.rng.randf_range(-300.0, 300.0))
	d.pos = d.start
	d.k = g.rng.randf_range(1.0, 2.0)
	d.spin = g.rng.randf_range(0.0, PI) * g.facing
	d.frame = g.rng.randi_range(0, 5) + 5
	d.t = 0.0
	d.ang = 0.0

func _vac_step(dt: float) -> void:
	var m := g._mouth()
	for d in g.vac_p:
		if not d.on:
			if not g.vac_emit:   # +0xf464 off: only the ones already flying finish
				continue
			d.wait -= dt
			if d.wait > 0.0:
				continue
			d.on = true
		if d.pos.distance_to(m) >= g.VAC_ARRIVE:
			d.t += dt
			var f := minf(d.k * d.t * d.t, 1.0)
			d.ang += d.spin * dt
			var c := m + Vector2(g.VAC_CTRL * g.facing, 0.0)   # quadratic Bezier 0x825c1e60: start -> control (mouth + (128 s, 0), 0x821f91e0) -> mouth
			d.pos = d.start * (1.0 - f) * (1.0 - f) + c * 2.0 * (1.0 - f) * f + m * f * f
			if d.spr == null:
				d.spr = Dust.frame_sprite(g.get_parent(), d.frame, d.pos)
				var pm := Dust.shift_material(GergothRocks.PAL_SHIFT)
				if d.spr != null and pm != null:
					d.spr.material = pm
			if d.spr != null:
				d.spr.position = d.pos
				d.spr.rotation = -d.ang
		else:
			d.on = false
			d.wait = g.rng.randf_range(0.0, 0.05)
			if d.spr != null:
				d.spr.queue_free()
				d.spr = null
			_vac_respawn(d, m)

func _vac_clear() -> void:
	for d in g.vac_p:
		if d.spr != null and is_instance_valid(d.spr):
			d.spr.queue_free()
	g.vac_p.clear()

# Vacuum pull (0x82?? message 0x205, docs): unit vector toward the mouth, strength |dx|/256 x t^2 (INFERRED: units and per-frame use).
func _inhale(t: float) -> void:
	if g.target == null:
		return
	var mouth := g._mouth()
	var tp := g._target_pt()
	var d := mouth - tp   # CONFIRMED: |dx| and |dy| are measured from the mouth joint to the target point (the pull ends where the target reaches the mouth x)
	if absf(d.x) <= 0.0 or absf(d.x) >= g.VAC_DX or absf(d.y) >= g.VAC_DY:
		return
	# message 0x205 (0x82294348, CONFIRMED): x = unit(d.x, 0).x x (|d.x| / 256) x t^2 = d.x t^2 / 256 px per frame, y = 0; the player adds it to its position
	# once per frame (0x82460e80 -> +0x9d8, 0x82458448). The logs' "constant 98 px/s" was V's own walking (player walk speed 90..95, state 5) on top of a small pull.
	g.last_pull = Vector2(d.x * t * t * g.VAC_PULL_K, 0.0)
	if g.on_pull.is_valid():
		g.on_pull.call(g.target, g.last_pull)
	elif "pull_acc" in g.target:
		g.target.pull_acc += g.last_pull   # the player applies it once per frame (Player._physics_process)
