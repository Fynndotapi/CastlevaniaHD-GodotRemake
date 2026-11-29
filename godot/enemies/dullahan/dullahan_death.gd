class_name DullahanDeath extends RefCounted
# Split out of EnemyDullahan (M10 P4, pure move): the code below is the enemy's own, with member access through `own`.

var own: EnemyDullahan

func _init(p_g: EnemyDullahan) -> void:
	own = p_g

func _death(dt: float) -> void:   # 0x82305060
	match own.sub:
		0:
			own._play(own.A_DEATH, false)
			own.vel = Vector2.ZERO
			own.sword = false
			own.sub = 1
		1:
			if own._at_step(2):   # neck flame 0x823096a0 at pts4 record 8
				own._neck_flame()
				own._fire_t = 0.0
				own.sub = 2
		2:
			own._fire_t += dt
			if not own.jp.finished or own.hstate != own.H_GONE:
				if own._fire_t > own.FIRE_SE_T:
					own._fire_t -= own.FIRE_SE_T
					own._se(own.SE_FIRE)
				return
			_break_up()
			own._se(own.SE_BREAK)
			own.sub = 3
		3:
			if _pieces_think(dt):
				own.state = own.S_GONE
				own.visible = false
				own.removed = true

func _break_up() -> void:   # 20 pieces (0x82309ca8), one per joint with its own OPD frame and delay
	own.snap = false
	for e in own.PIECES:
		var j: int = e[0]
		var s: Sprite2D = own.jp.sprites[j]
		var fr: int = e[1]
		var c := Sprite2D.new()
		c.centered = false
		c.material = s.material
		if fr < own.jp.frames.size() and own.jp.frames[fr].tex != null:
			var f = own.jp.frames[fr]
			c.texture = f.tex
			c.flip_h = s.flip_h
			c.offset = Vector2(-f.ox - f.w if s.flip_h else f.ox, f.oy)
		c.position = s.position
		c.rotation = s.rotation
		c.z_index = s.z_index
		own.add_child(c)
		own.jp.detached[j] = true
		own._pieces.append({"n": c, "delay": float(e[2]) * own.PIECE_T, "t": 0.0, "v": Vector2.ZERO, "landed": false, "done": false,
			"w": own.rng.randf_range(PI / 12.0, PI / 4.0) * (1.0 if own.rng.randi() % 2 == 0 else -1.0)})
	for s in own.jp.sprites:
		s.visible = false

func _pieces_think(dt: float) -> bool:   # 0x82309e48 per piece; true when all are done
	var all_done := true
	for p in own._pieces:
		if p.done:
			continue
		all_done = false
		var c: Sprite2D = p.n
		p.t += dt
		if not p.landed and p.t <= p.delay:   # +0x30 delay, then it falls (+0x29)
			continue
		p.v.y += own.PIECE_G * dt
		c.position += p.v * dt
		c.rotation += p.w * dt
		if own._solid(own.position + c.position):
			if not p.landed:
				p.landed = true   # piece smoke 0x82309bc0 (first floor touch)
				FxSprite.smoke(own._fx_parent(), own.position + c.position, own.SMOKE_LIFE, own.SMOKE_S0, own.SMOKE_S1, own.SMOKE_RISE, own.SMOKE_ALPHA)
				own.fx_n += 1
				p.t = 0.0
			p.v = Vector2(p.v.x * own.PIECE_BOUNCE.x, p.v.y * own.PIECE_BOUNCE.y)
			if absf(p.v.y) < own.PIECE_STOP:
				p.v = Vector2.ZERO
				p.w = 0.0
				c.position.y -= 1.0
		if p.landed:
			if p.t >= own.PIECE_FADE:
				p.done = true
				c.visible = false
			else:
				c.modulate.a = 1.0 - p.t / own.PIECE_FADE
	return all_done
