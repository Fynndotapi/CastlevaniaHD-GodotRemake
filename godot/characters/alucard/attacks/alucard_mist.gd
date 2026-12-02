## Alucard's Mist form on RB (personal skill): one press = 0.3 s transform-in, 0.1 s free float, 0.3 s transform-out, then 0.2 s before the next;
## costs 15 MP at the press (host init 0x82445d78 overwrites the DLL factory 0), no damage taken while it runs. The effect hides the body and draws the `fog` frame as a wobbling 17 x 17 vertex mesh (Fx below,
## colour / blend in alucard_mist.gdshader). Facts and addresses: CHARACTER_PHYSICS.md "Alucard" and CHARACTERS.md "Code notes: AlucardMist".
class_name AlucardMist extends CharacterSkill
const IN_TIME := 0.3        # 0x830021e0
const FLOAT_TIME := 0.1     # 0x830021e4
const OUT_TIME := 0.3
const SPEED_K := 0.2        # 0x83002188 x P+0x13c
const SNAP_K := 0.6         # 0x83002168
const ANIM_FOG := 0x102
const ANIM_FALL := 0x22
const REUSE := 0.2          # 0x83002188, vt+0x234 at the end of 0x26
const SE_CHANGE := 7        # SE_PL_CHANGE, 0x25 Enter
enum Phase { NONE, IN, FLOAT, OUT }

var phase := Phase.NONE
var t := 0.0
var vel := Vector2.ZERO
var cost := 0.0
var reuse_t := 0.0          # obj+0x304
var script_press := false    # tests: RB press this frame
var script_dir := Vector2.ZERO
var fx: Fx

# Host effect type 3 mesh (0x82469260 / 0x82468008 / 0x82468c80). Vertex (i, j), i, j = 0..16, sits at (8i - 64, 8j - 64) from the
# centre of the 128x128 `fog` frame (cell 0x821d6564 x 0x821c0708 = 8, half 0x821d6c94 = 64).
class Fx extends Node2D:
	const N := 17
	const WOBBLE_MAX := 3.5          # 0x821ca2ac: per-vertex circle radius, uniform 0..3.5 px
	const SPEED_MAX := PI / 2.0      # 0x82927e84 (static init 0x8281eb30): phase speed, uniform 0..pi/2 rad/s
	const FLICKER := 32.0            # 0x821bf808: alpha -= (sin(phase) + 1) * 32 (of 255)
	const BREATH_K := 0.2            # 0x82103d38: wave step per column / row
	const BREATH_ROW_T := 0.7        # 0x82103bc8: row wave runs at 0.7 x time
	const BREATH_A := 0.2            # 0x821e0320
	const BREATH_C := 0.8            # 0x821c497c: position *= sin(..) * 0.2 + 0.8
	var player: Player
	var progress := 0.0
	var t := 0.0
	var amp := PackedFloat32Array()
	var phase := PackedFloat32Array()
	var speed := PackedFloat32Array()
	var mesh := ArrayMesh.new()

	func start() -> void:   # Start(1) 0x82469260: fresh random vertex table, body hidden (player+0x72 = 1)
		amp.resize(N * N); phase.resize(N * N); speed.resize(N * N)
		for k in N * N:
			amp[k] = randf_range(0.0, WOBBLE_MAX)
			phase[k] = randf_range(0.0, TAU)
			speed[k] = randf_range(0.0, SPEED_MAX)
		t = 0.0
		progress = 0.0
		var m := material as ShaderMaterial
		if m.get_shader_parameter("palette") == null and player.spr.material is ShaderMaterial:
			m.set_shader_parameter("palette", (player.spr.material as ShaderMaterial).get_shader_parameter("palette"))
		visible = true
		player.spr.visible = false

	func stop() -> void:   # Start(0): table freed, player+0x72 = 0
		visible = false
		player.spr.visible = true

	func step(dt: float) -> void:   # update 0x82468008
		t += dt
		for k in N * N:
			phase[k] += speed[k] * dt
		queue_redraw()

	func _draw() -> void:   # 0x82468c80: nothing while |progress| <= 1e-5
		if absf(progress) <= 1e-5:
			return
		var tex := player.spr.sprite_frames.get_frame_texture(player.spr.animation, player.spr.frame)
		if tex == null:
			return
		var size := Vector2(tex.get_size())
		var c := player.spr.position + size / 2.0
		# 0x82468c80: wobble scale = min(progress, 1), or progress + 1 while negative (transform-out runs -1..0)
		var p := minf(progress, 1.0) if progress >= 0.0 else progress + 1.0
		var q := 1.0 - p
		var verts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		verts.resize(N * N); uvs.resize(N * N); cols.resize(N * N)
		for j in N:
			var wy := sin(j * BREATH_K + t * BREATH_ROW_T) * BREATH_A + BREATH_C
			for i in N:
				var wx := sin(i * BREATH_K + t) * BREATH_A + BREATH_C
				var k := j * N + i
				var g := Vector2(i * size.x / 16.0 - size.x / 2.0, j * size.y / 16.0 - size.y / 2.0)
				# 0x82468008: transform-in (0 <= progress < 1) pulls every vertex to the centre by (1-p)^2 in x and (1-p) in y (as
				# decompiled); transform-out (progress < 0) by (progress + 1) on both axes. Target = centre INFERRED (VMX operands lost).
				var v := Vector2(g.x - g.x * q * q, g.y - g.y * q) if progress >= 0.0 else g * (-progress)
				v += Vector2(cos(phase[k]), sin(phase[k])) * amp[k] * p
				v = Vector2(v.x * wx, v.y * wy)
				verts[k] = c + v
				var u := float(i) / 16.0
				uvs[k] = Vector2(1.0 - u if player.spr.flip_h else u, float(j) / 16.0)
				cols[k] = Color(1, 1, 1, (255.0 - (sin(phase[k]) + 1.0) * FLICKER) / 255.0)
		var idx := PackedInt32Array()
		for j in N - 1:
			for i in N - 1:
				var a := j * N + i
				idx.append_array([a, a + 1, a + N + 1, a, a + N + 1, a + N])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.clear_surfaces()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		draw_mesh(mesh, tex)

func setup(p: Player, d: CharacterDef) -> void:
	player = p
	cost = d.personal_skill_cost
	p.skill = self
	fx = Fx.new()
	fx.player = p
	fx.visible = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://characters/alucard/attacks/alucard_mist.gdshader")
	fx.material = m
	p.add_child(fx)

# Progress handed to effect 3: 0x25 phase 0 = t * 3.333 (0..1), phase 1 = 1, 0x26 = t * 3.333 - 1 (-1..0; the Enter writes 1.0 first).
func progress() -> float:
	match phase:
		Phase.IN: return clampf(t / IN_TIME, 0.0, 1.0)
		Phase.FLOAT: return 1.0
		Phase.OUT: return clampf(t / OUT_TIME - 1.0, -1.0, 0.0)
	return 0.0

## SH-G1: the raised shield's body pose (the Mist is not running).
var shield: AlucardShield = null

func pose() -> String:
	return shield.pose() if shield != null and phase == Phase.NONE else ""

func busy() -> bool:
	return phase != Phase.NONE

func invulnerable() -> bool:   # obj+0x2b8 (vt+0x218(1)) from 0x25 Enter to the end of 0x26: the damage handler 0x8244bf10 refuses every hit
	return busy()

func _pressed() -> bool:
	if player.use_script:
		var p := script_press
		script_press = false
		return p
	return InputMap.has_action("guardian") and GameInput.just("guardian")

func _dir() -> Vector2:
	if player.use_script:
		return script_dir
	return Vector2(GameInput.axis("left", "right"), GameInput.axis("up", "down"))

# 0x8301d5a8 conditions, in the Godot state names.
func can_start() -> bool:
	var p := player
	if p.dead or p.hurt_t > 0.0 or p.knock or p._swinging() or p.slide_t >= 0.0 or p.dash_t >= 0.0 or p.air == Player.Air.KICK:
		return false
	if not p.can_stand() or reuse_t > 0.0:
		return false
	return p.mp_available() >= cost

# Called by Player first every frame; true = the mist owns this frame (Player skips its own movement).
func _skill_update(dt: float) -> bool:
	var pressed := _pressed()
	if phase == Phase.NONE:
		reuse_t = maxf(0.0, reuse_t - dt)
		if not (pressed and can_start()):
			return false
		player.spend_mp(cost)
		Player.attack_se(self, SE_CHANGE, player.position)
		phase = Phase.IN
		t = 0.0
		vel = Vector2.ZERO
		player.vel = Vector2.ZERO
		player.slide_t = -1.0
		player.dash_t = -1.0
		player.land = 0
		player.crouching = false
		player._play("a%03d" % player.def.opd_of(ANIM_FOG), true)
		fx.start()
		return true
	t += dt
	match phase:
		Phase.IN:
			if t >= IN_TIME:
				phase = Phase.FLOAT
				t = 0.0
		Phase.FLOAT:
			if t >= FLOAT_TIME or pressed:
				phase = Phase.OUT
				t = 0.0
			else:
				_float(dt)
		Phase.OUT:
			if t >= OUT_TIME:
				_finish()
				return true
	player._place_sprite()
	fx.progress = progress()
	fx.step(dt)
	return true

func _float(dt: float) -> void:
	var w := player.walk_speed()
	var acc := Vector2(-signf(vel.x) * w, -signf(vel.y) * w)   # drag against motion (P+0x158/0x15c)
	if vel.x != 0.0:
		player.facing = 1 if vel.x > 0.0 else -1
	if absf(vel.x) < SNAP_K * w:
		vel.x = 0.0; acc.x = 0.0
	if absf(vel.y) < SNAP_K * w:
		vel.y = 0.0; acc.y = 0.0
	var d := _dir()
	if d.x != 0.0:
		vel.x = signf(d.x) * SPEED_K * w
	if d.y != 0.0:
		vel.y = signf(d.y) * SPEED_K * w
	vel += acc * dt
	_move(vel * dt)

func _move(dv: Vector2) -> void:   # free float: stop at walls / floors / ceilings
	var nx := player.fx + dv.x
	if not player._blocked(int(floor(nx)), int(floor(player.fy))):
		player.fx = nx
	var ny := player.fy + dv.y
	if not player._blocked(int(floor(player.fx)), int(floor(ny))) and not (dv.y > 0.0 and player._floor_below(int(floor(player.fx)), int(floor(ny)), true)):
		player.fy = ny
	player.position = Vector2(int(floor(player.fx)), int(floor(player.fy)))

func _finish() -> void:
	phase = Phase.NONE
	reuse_t = REUSE
	fx.stop()
	var x := int(player.position.x)
	var y := int(player.position.y)
	player.on_ground = player._floor_below(x, y, true)
	if not player.on_ground:   # fall 0xf; on a floor the fall lands at once, and landing clears obj+0x256 again
		player.air_jump_used = true   # 0x83013620: obj+0x256 = 1 (no unlimited air jumps)
		player._air(Player.Air.FALL)
	player.vel = Vector2.ZERO
	player._play("a%03d" % player.def.opd_of(ANIM_FALL), true)
	player._place_sprite()
