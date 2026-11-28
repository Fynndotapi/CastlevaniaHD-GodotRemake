# Attack visuals of remote players, VISUAL ONLY (docs/COOP.md "Prototype"). The owner's console runs the real attack objects (whip lash, held
# whip links, subweapon shots, spells, their effects) and applies their hits; a copy shows what they draw and nothing else. Generic, no
# class list: the owner collects every visible textured Sprite2D / AnimatedSprite2D of (a) its player's subtree except the body sprite
# (weapon sprite, held-whip links, ...) and (b) every node from a res://characters/ script it adds to the level (shots, spell objects and
# their children), and sends texture path, atlas region, transform relative to the player, offset / flip / centered, z, modulate and
# material at the state rate. The copy draws them as plain Sprite2D nodes (no script, no boxes: they cannot hit anything), placed at the
# copy's interpolated position so the whip stays in the copy's hand.
# Gaps: nodes that draw with _draw() (e.g. Hellfire, Mist, glyph lances), textures without a resource path, shader materials built in
# code, sounds (the owner's attack sounds are not played on the other consoles), changes to the body sprite itself (Mist hiding it).
class_name NetVisuals extends RefCounted
const SCRIPTS := "res://characters/"

var level: Node2D
var players: Array = []
var local_slot := 0
var _roots: Array = []            # owner: world nodes of the local player's attacks
var _pools := {}                  # copy slot -> Node2D holding the mirror sprites
var _mats := {}                   # material definition (var_to_str) -> Material

func setup(p_level: Node2D, p_players: Array, p_local: int) -> void:
	level = p_level
	players = p_players
	local_slot = p_local
	_roots.clear()
	var t := level.get_tree()
	if not t.node_added.is_connected(_on_node_added):
		t.node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if not (n is CanvasItem) or n is Player or level == null or not is_instance_valid(level) or not level.is_ancestor_of(n):
		return
	var s: Script = n.get_script()
	if s == null or not s.resource_path.begins_with(SCRIPTS):
		return
	var a := n.get_parent()   # nodes inside a Player are collected through the player walk
	while a != null and a != level:
		if a is Player:
			return
		a = a.get_parent()
	_roots.append(n)

# ---- owner side
func collect() -> Array:
	var me: Player = players[local_slot]
	var mats := []
	var items := []
	var seen := {}
	_roots = _roots.filter(func(r): return is_instance_valid(r) and r.is_inside_tree())
	var origin := Transform2D(0.0, -me.position) * level.global_transform.affine_inverse()
	for c in me.get_children():
		if c != me.spr:
			_walk(c, origin, mats, items, seen)
	for r in _roots:
		_walk(r, origin, mats, items, seen)
	return [mats, items]

func _walk(n: Node, origin: Transform2D, mats: Array, items: Array, seen: Dictionary) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if (n is Sprite2D or n is AnimatedSprite2D) and not seen.has(n):
		seen[n] = true
		var it := _item(n, origin, mats)
		if not it.is_empty():
			items.append(it)
	for c in n.get_children():
		_walk(c, origin, mats, items, seen)

func _item(n, origin: Transform2D, mats: Array) -> Array:   # n = Sprite2D or AnimatedSprite2D (same draw fields)
	var tex: Texture2D = null
	if n is AnimatedSprite2D:
		var a := n as AnimatedSprite2D
		if a.sprite_frames == null or not a.sprite_frames.has_animation(a.animation) or a.frame >= a.sprite_frames.get_frame_count(a.animation):
			return []
		tex = a.sprite_frames.get_frame_texture(a.animation, a.frame)
	else:
		tex = (n as Sprite2D).texture
	if tex == null or not n.is_visible_in_tree():
		return []
	var region = null
	var path := tex.resource_path
	if tex is AtlasTexture:
		region = (tex as AtlasTexture).region
		path = (tex as AtlasTexture).atlas.resource_path if (tex as AtlasTexture).atlas != null else ""
	elif n is Sprite2D and (n as Sprite2D).region_enabled:
		region = (n as Sprite2D).region_rect
	if path == "":
		return []
	var mod := Color.WHITE
	var z := 0
	var p: Node = n
	var z_rel := true
	while p != null and p != level and p is CanvasItem:
		var ci := p as CanvasItem
		mod *= ci.modulate
		if z_rel:
			z += ci.z_index
			z_rel = ci.z_as_relative
		p = p.get_parent()
	mod *= n.self_modulate
	return [path, region, origin * n.global_transform, n.offset, n.centered, n.flip_h, n.flip_v, z, mod, _mat_index(n.material, mats)]

func _mat_index(m: Material, mats: Array) -> int:
	var d = null
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path != "":
		var sm := m as ShaderMaterial
		var params := {}
		for u in sm.shader.get_shader_uniform_list():
			var v = sm.get_shader_parameter(u.name)
			if v is Resource:
				v = "@" + (v as Resource).resource_path if (v as Resource).resource_path != "" else null
			if v != null:
				params[u.name] = v
		d = ["s", sm.shader.resource_path, params]
	elif m is CanvasItemMaterial:
		d = ["c", (m as CanvasItemMaterial).blend_mode]
	if d == null:
		return -1
	var i := mats.find(d)
	if i < 0:
		mats.append(d)
		i = mats.size() - 1
	return i

# ---- copy side
func apply(slot: int, data: Array) -> void:
	if level == null or slot == local_slot or slot < 0 or slot >= players.size() or data.size() < 2:
		return
	var pool: Node2D = _pools.get(slot)
	if pool == null or not is_instance_valid(pool):
		pool = Node2D.new()
		pool.name = "NetVisuals%d" % slot
		level.add_child(pool)
		_pools[slot] = pool
	var mats: Array = data[0]
	var items: Array = data[1]
	while pool.get_child_count() < items.size():
		var s := Sprite2D.new()
		s.z_as_relative = false
		pool.add_child(s)
	for i in pool.get_child_count():
		var s: Sprite2D = pool.get_child(i)
		if i >= items.size():
			s.visible = false
			continue
		var it: Array = items[i]
		var tex := load(String(it[0])) as Texture2D if ResourceLoader.exists(String(it[0])) else null
		s.visible = tex != null
		if tex == null:
			continue
		s.texture = tex
		s.region_enabled = it[1] != null
		if it[1] != null:
			s.region_rect = it[1]
		s.transform = it[2]
		s.offset = it[3]
		s.centered = it[4]
		s.flip_h = it[5]
		s.flip_v = it[6]
		s.z_index = int(it[7])
		s.modulate = it[8]
		s.material = _material(mats[int(it[9])]) if int(it[9]) >= 0 and int(it[9]) < mats.size() else null
	follow()

func follow() -> void:   # every frame: the mirror rides on the copy's interpolated position
	for slot in _pools:
		var pool: Node2D = _pools[slot]
		if is_instance_valid(pool) and slot < players.size() and is_instance_valid(players[slot]):
			pool.position = players[slot].position
			pool.visible = players[slot].visible

func mirror(slot: int) -> Node2D:   # tests: the mirror node of a copy slot (null before its first message)
	return _pools.get(slot)

func _material(d: Array) -> Material:
	var key := var_to_str(d)
	if _mats.has(key):
		return _mats[key]
	var m: Material = null
	if d[0] == "s" and ResourceLoader.exists(String(d[1])):
		var sm := ShaderMaterial.new()
		sm.shader = load(String(d[1]))
		for k in (d[2] as Dictionary):
			var v = d[2][k]
			if v is String and (v as String).begins_with("@"):
				v = load((v as String).substr(1)) if ResourceLoader.exists((v as String).substr(1)) else null
			sm.set_shader_parameter(k, v)
		m = sm
	elif d[0] == "c":
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = int(d[1])
		m = cm
	_mats[key] = m
	return m
