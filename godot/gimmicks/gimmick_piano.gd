# piano (vtable 0x821e7d28, create 0x823b75f0, ctor 0x823b7648, Init 0x823b7878, Load 0x823b78b0, region slot 0x823b79f0, reward step 0x823b7d60, Update 0x823b7de0, Draw 0x823b7ed0,
# message handler 0x823b83b0, key steps 0x823b8480, contacts -> keys 0x823b86e8, note + melody 0x823b88f0, online 0x823b8b00 / 0x823b8458), docs/gimmicks/piano.md. Exe 0.0.2.4, CONFIRMED unless tagged.
# 00_01's walkable keyboard (set.dat (0, 0), p0 = reward item 0x000E0001 -> 7322; the keyboard is hard-coded at x 1840, y 1552). Solid white-key top (1840, 1552)..(2480, 1568); six
# black keys = one-way boxes (x off + 1830, y) 20 x 16. A body that starts standing on a key presses it: depth 1 - 20 t over 0.05 s -> down + note (SE at (key x + 1840, 1584)); leaving
# releases it (depth 20 t). The last 8 notes equal F3 A#3 G3 F3 D#3 F3 A#3 G3 (keys 10, 4, 11, 10, 1, 10, 4, 11) -> solved: item at (2162, 1400) and SE 0x174 once.
# Draw: 16 quads of pianokey (white u 0..64 sinking 34 px, black u 64..90 sinking 9 px), layer 2, depth 20262.145. Lanes read 2026-11-16 (CONFIRMED): white x = own offset .. next record's offset (key 15: + 64), y 1520 + drop .. 1584; black x -13 .. +13, y 1496 + drop .. 1542. Not breakable (no region). Nothing saved.
# INFERRED / OPEN (roadmap M4/09): the picture-vs-collider offset (white picture 1520..1584 vs collider top 1552, black bottom 1542 vs 1547) is the exe's own (look at the render); the black key box
# y follows the sink (1547 + (1 - depth) x 9); the player-side 0x204 contact is taken as "standing on the surface row"; online relay 0x214 / receive 0x823b8458 left to the gimmick var resync.
class_name GimmickPiano extends StageMover
const DIR := "res://assets/gimmicks/piano"
const BASE_X := 1840.0
const BASE_Y := 1552.0
const BLACK_X := 1830.0
const BLACK_Y := 1547.0
const NOTE_Y := 1584.0
const PRESS_T := 0.05
const REWARD_AT := Vector2(2162, 1400)
const SE_BELL := 0x174
const MELODY := [10, 4, 11, 10, 1, 10, 4, 11]    # table 0x821d4c64
const SE := [0x1c2, 0x1c3, 0x1c4, 0x1c5, 0x1c6, 0x1c7, 0x1c1, 0x10a, 0x10b, 0x10c, 0x10d, 0x10e, 0x10f, 0x110, 0x111, 0x1c8]
const XOFF := [120.0, 200.0, 312.0, 384.0, 456.0, 568.0, -0.5, 64.0, 127.75, 192.0, 255.75, 320.0, 382.75, 447.0, 511.25, 576.0]

class PKey extends RefCounted:
	var index := 0
	var black := false
	var state := 0          # 0 up, 1 pressing, 2 down, 3 releasing
	var clock := 0.0
	var depth := 1.0
	var now := false        # stood on now
	var last := false

class BlackBox extends StageMover:   # the one-way box of a black key
	var key: PKey
	var piano: GimmickPiano
	func rect() -> Rect2:
		return Rect2(int(XOFF[key.index] + BLACK_X), int(BLACK_Y + (1.0 - key.depth) * 9.0), 20, 16)

var keys: Array = []
var boxes: Array = []
var history: Array = []
var solved := false              # +0xec
var rewarded := false            # +0xed
var item := 0                    # +0xe8
var notes: Array = []            # key indexes played (tests)
var stage: Node = null
var players: Array = []
var harmful := false
var dead := false
var tex: Texture2D = null

static func add_to(so: Node, o: Dictionary) -> GimmickPiano:
	var g := GimmickPiano.new()
	var v := int(o.params[0]) if o.params.size() > 0 else 0
	if v != 0:
		g.item = GimmickChest.BASE[(v >> 16) & 0xffff] + (v & 0xffff)
	g.stage = so
	if "players" in so:
		g.players = so.players
	g.position = Vector2(BASE_X, BASE_Y)
	g.solid = true   # kind 3
	g.z_index = DrawOrder.layer_depth(2, 20262.145)   # [0x82923e68] = 20262.145, layer 2 (read 2026-11-16)
	for i in 16:
		var k := PKey.new()
		k.index = i
		k.black = i < 6
		g.keys.append(k)
		if k.black:
			var b := BlackBox.new()
			b.key = k
			b.piano = g
			b.solid = false
			g.boxes.append(b)
			so.add_child(b)
			if so.hit:
				so.hit.movers.append(b)
			so.movers.append(b)
	if ResourceLoader.exists(DIR + "/pianokey.png"):
		g.tex = load(DIR + "/pianokey.png")
	so.add_child(g)
	if so.hit:
		so.hit.movers.append(g)
	so.movers.append(g)
	return g

func rect() -> Rect2:   # solid white-key top (1840, 1552) .. (2480, 1568)
	return Rect2(BASE_X, BASE_Y, 640.0, 16.0)

# contacts -> keys (0x823b86e8): a body standing on a black key's box marks that key, one on the solid base marks white key 6 + (x - 1840) / 64
func _marks(players_: Array) -> Dictionary:
	var m := {}
	for p in players_:
		if not is_instance_valid(p) or not ("fx" in p) or not p.on_ground or p.dead:
			continue
		var on_black := false
		for b in boxes:
			var r: Rect2 = b.rect()
			if absf(p.fy - r.position.y) < 1.0 and p.fx >= r.position.x and p.fx < r.end.x:
				m[b.key.index] = true
				on_black = true
		if on_black:
			continue
		if absf(p.fy - BASE_Y) < 1.0 and p.fx >= BASE_X and p.fx < BASE_X + 640.0:
			m[6 + int((p.fx - BASE_X) / 64.0)] = true
	return m

func update(dt: float, players_: Array) -> void:   # called by StageObjects each frame
	press_step(dt, _marks(players_))

func press_step(dt: float, marks: Dictionary) -> void:   # key steps 0x823b8480 + Update 0x823b7de0 + reward step 0x823b7d60
	for k in keys:
		k.last = k.now
		k.now = marks.has(k.index)
		match k.state:
			0:
				if k.now and not k.last:
					k.state = 1
					k.clock = 0.0
			1:
				k.clock += dt
				k.depth = 1.0 - 20.0 * k.clock
				if k.clock >= PRESS_T:
					k.depth = 0.0
					k.state = 2
					k.clock = 0.0
					_note(k.index)
			2:
				if not k.now and k.last:
					k.state = 3
					k.clock = 0.0
			3:
				k.clock += dt
				k.depth = 20.0 * k.clock
				if k.clock >= PRESS_T:
					k.depth = 1.0
					k.state = 0
					k.clock = 0.0
	if solved and not rewarded:
		rewarded = true
		_reward()

func _note(i: int) -> void:   # 0x823b88f0
	notes.append(i)
	SePlayer.play(SE[i], Vector2(float(XOFF[i]) + BASE_X, NOTE_Y))
	if solved:
		return
	history.append(i)
	while history.size() > MELODY.size():
		history.pop_front()
	if history == MELODY:
		solved = true

func _reward() -> void:   # reward step: item 0x1c9a at (2162, 1400), SE 0x174 there, once
	SePlayer.play(SE_BELL, REWARD_AT)
	if item <= 0 or stage == null or not is_instance_valid(stage):
		return
	var pk := Pickup.new()
	pk.id = item
	pk.persistent = true   # spawn flag 1 (0x82377e78(.., 1))
	pk.position = REWARD_AT
	pk.players = players
	if "hit" in stage:
		pk.hit = stage.hit
	stage.add_child(pk)
	if "pickups" in stage:
		stage.pickups.append(pk)
	reward_item = pk

var reward_item: Pickup = null

func net_vars_applied() -> void:   # a guest: `solved` arrives with the gimmick var resync (the exe's kind 0xc receive 0x823b8458)
	if solved and not rewarded:
		rewarded = true
		_reward()

func _process(_dt: float) -> void:
	queue_redraw()

func white_rect(i: int) -> Rect2:   # world rect of white key i at depth 1 (x own offset .. next record's offset, key 15: + 64; y 1520 .. 1584)
	var x0: float = BASE_X + XOFF[i]
	var x1: float = BASE_X + (XOFF[i + 1] if i < 15 else XOFF[i] + 64.0)
	return Rect2(x0, 1520.0, x1 - x0, 64.0)

func quad_rect(k: PKey) -> Rect2:   # world rect of the drawn quad: white 1520 + drop .. 1584 (drop = (1 - depth) x 34), black x -13 .. +13, 1496 + drop .. 1542 (drop x 9)
	var drop := (1.0 - k.depth) * (9.0 if k.black else 34.0)
	if k.black:
		return Rect2(BASE_X + XOFF[k.index] - 13.0, 1496.0 + drop, 26.0, 46.0 - drop)
	var r := white_rect(k.index)
	return Rect2(r.position.x, 1520.0 + drop, r.size.x, 64.0 - drop)

func _draw() -> void:   # 0x823b7ed0 draw lanes (CONFIRMED 2026-11-16): white u 0..64, v 0..(64 - drop); black u 64..90, v 18..(64 - drop)
	if tex == null:
		return
	for n in 16:   # white keys first, the black keys in front
		var k: PKey = keys[(n + 6) % 16]
		var r := quad_rect(k)
		r.position -= position
		if k.black:
			draw_texture_rect_region(tex, r, Rect2(64, 18, 26, r.size.y))
		else:
			draw_texture_rect_region(tex, r, Rect2(0, 0, 64, r.size.y))
