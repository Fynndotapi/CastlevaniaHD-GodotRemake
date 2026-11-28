# viscera (00_02 object 0; create 0x823bd0c8, vtable 0x821e7fc0, Init 0x823bd2d0, Update 0x823bd540, Draw 0x823bd910; docs/gimmicks/viscera.md "RE").
# Backdrop decoration: no collision, hit, sound or save. Built: Init params, the Update state machine (scroll, wobble phase, clock, light axis).
# Draw (0x823bd910, docs "RE pass 2"): a flat 2D "tunnel" disc of 32 segments x 24 rings around the centre, rebuilt every frame (build_arrays), layer 2 depth 5000.
# The dchd_normalmap lighting body is a shader microcode that was not read: the shader (n . L x colour) is INFERRED; the light axis is read (fix 7) (docs "Open").
class_name GimmickViscera extends Node2D

const LIGHT_MAX := PI / 6.0     # light axis amplitude (read 2026-11-16, viscera.md fix 7; was the INFERRED 0.16 sway)
const DIR := "res://assets/gimmicks_arc/viscera/"
const SHADER := """shader_type canvas_item;
uniform sampler2D nrm : filter_linear, repeat_enable;
uniform vec3 light_dir = vec3(0.0, 0.0, 1.0);
uniform float light_col = 1.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	vec3 n = normalize(texture(nrm, UV).xyz * 2.0 - 1.0);
	float d = clamp(dot(n, normalize(light_dir)), 0.0, 1.0);
	COLOR = vec4(c.rgb * d * light_col, c.a);
}
"""

var centre := Vector2.ZERO       # +0xe8 / +0xec
var p0 := 0                      # +0xf0
var depth_near := 1.0            # +0xf4 (p1)
var depth_far := 1.0             # +0xf8 (p2)
var depth_range := 0.0           # +0xfc = p2 - p1
var segments := 0                # +0x100 (p3)
var rows_a := 0                  # +0x104 (p4)
var rows_b := 0                  # +0x108 (p5)
var colour_a := 0                # +0x10c (p6)
var colour_b := 0                # +0x110 (p7)
var scroll := 0.0                # +0x114
var scroll_speed := 0.0          # +0x118 = 1 / p8
var wobble := 0.0                # +0x11c phase
var wobble_speed := 0.0          # +0x11c speed (pi / p9)
var clock := 0.0                 # +0x15c
var state := 0
var tex: Texture2D
var nrm: Texture2D
var mat: ShaderMaterial
var mesh := ArrayMesh.new()

static func add_to(so: Node, o: Dictionary) -> GimmickViscera:
	var g := GimmickViscera.new()
	var p: Array = o.params
	g.centre = Vector2(float(o.x), float(o.y))
	g.position = g.centre
	g.p0 = int(p[0])
	g.depth_near = GimmickLight.f32(p[1]) if p[1] is float else float(int(p[1]))
	g.depth_far = float(int(p[2]))
	g.depth_range = g.depth_far - g.depth_near
	g.segments = int(p[3])
	g.rows_a = int(p[4])
	g.rows_b = int(p[5])
	g.colour_a = int(p[6]) & 0xffffffff
	g.colour_b = int(p[7]) & 0xffffffff
	var p8 := GimmickLight.f32(p[8]) if p.size() > 8 else 0.0
	var p9 := GimmickLight.f32(p[9]) if p.size() > 9 else 0.0
	g.scroll_speed = 1.0 / p8 if p8 != 0.0 else 0.0
	g.wobble_speed = fposmod(PI / p9, TAU) if p9 != 0.0 else 0.0
	g.z_index = DrawOrder.layer_depth(2, 5000.0)   # layer 2, depth [0x828f8284] = 5000: behind the room tiles
	g.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if ResourceLoader.exists(DIR + "tex_viscera.png"):
		g.tex = load(DIR + "tex_viscera.png")
		g.nrm = load(DIR + "tex_viscera_nrm.png")
		var sh := Shader.new()
		sh.code = SHADER
		g.mat = ShaderMaterial.new()
		g.mat.shader = sh
		g.mat.set_shader_parameter("nrm", g.nrm)
		g.material = g.mat
	so.add_child(g)
	return g

static func colour_of(v: int) -> Color:   # p6 / p7: 0xRRGGBBAA (INFERRED byte order; 0xffffffff white, 0x333333ff dark grey)
	return Color(float((v >> 24) & 255) / 255.0, float((v >> 16) & 255) / 255.0, float((v >> 8) & 255) / 255.0, float(v & 255) / 255.0)

# Ring radii r(k, j) of the edge k (0..N), j = 0..R (0x823bd910): r(k, 0) = p1, r(k, j + 1) = r(k, j) + step x (1.2 + cos(2 pi (j % p5) / p5 + 2 pi (j / p5) / p4 + w(k))),
# w(k) = pi cos(2 pi k / N + phase) for k = 1..N - 1; edges 0 and N reuse w(1).
func edge_radii(k: int) -> PackedFloat32Array:
	var n := maxi(segments, 1)
	var rows := rows_a * rows_b
	var kk := 1 if (k == 0 or k == n) else k
	var w := PI * cos(TAU * float(kk) / float(n) + wobble)
	var step := depth_range / float(maxi(rows, 1))
	var r := PackedFloat32Array()
	r.resize(rows + 1)
	r[0] = depth_near
	for j in rows:
		r[j + 1] = r[j] + step * (1.2 + cos(TAU * float(j % rows_b) / float(rows_b) + TAU * float(j / rows_b) / float(rows_a) + w))
	return r

# Mesh arrays of the disc: per quad (segment i, ring j) the corners (r(i, j+1), a), (r(i, j), a), (r(i+1, j), b), (r(i+1, j+1), b), a = -i 2 pi / N, b = -(i+1) 2 pi / N;
# y-up (r cos, r sin) -> Godot y-down (r cos, -r sin); u = 1 - row / R - scroll, v = i / N; colour lerp(p6, p7, row / R).
func build_arrays() -> Array:
	var n := segments
	var rows := rows_a * rows_b
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	if n <= 0 or rows <= 0:
		return []
	var ca := colour_of(colour_a)
	var cb := colour_of(colour_b)
	var radii: Array = []
	for k in n + 1:
		radii.append(edge_radii(k))
	for i in n:
		var ta := -TAU * float(i) / float(n)
		var tb := -TAU * float(i + 1) / float(n)
		var ra: PackedFloat32Array = radii[i]
		var rb: PackedFloat32Array = radii[i + 1]
		for j in rows:
			var base := verts.size()
			var corners := [[ra[j + 1], ta, j + 1, i], [ra[j], ta, j, i], [rb[j], tb, j, i + 1], [rb[j + 1], tb, j + 1, i + 1]]
			for c in corners:
				verts.append(Vector2(c[0] * cos(c[1]), -c[0] * sin(c[1])))
				uvs.append(Vector2(1.0 - float(c[2]) / float(rows) - scroll, float(c[3]) / float(n)))
				cols.append(ca.lerp(cb, float(c[2]) / float(rows)))
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

func _draw() -> void:
	if tex == null:
		return
	var arr := build_arrays()
	if arr.is_empty():
		return
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	draw_mesh(mesh, tex)


func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	match state:
		0:   # textures loaded -> 1
			state = 1
		1:   # 0x823bd540 state 1
			scroll = fposmod(scroll + scroll_speed * dt, 1.0)
			wobble = fposmod(wobble + wobble_speed * dt, TAU)
			clock += dt
			if mat != null:
				mat.set_shader_parameter("light_dir", light_vec())

# Light axis (0x823bd540, batch 5 read): a = (pi/6) cos(pi t / 2), b = -(pi/6) sin^2(pi t / 2), t = clock; direction = (0, 0, 1) turned by a, b
# (lane order INFERRED as cellController). The n . L shader body stays a stand-in (Xenos microcode unread).
func light_ab() -> Vector2:
	var h := PI * 0.5 * clock
	return Vector2(LIGHT_MAX * cos(h), -LIGHT_MAX * sin(h) * sin(h))

func light_vec() -> Vector3:
	var ab := light_ab()
	return Vector3(cos(ab.x) * sin(ab.y), -sin(ab.x), cos(ab.x) * cos(ab.y))
