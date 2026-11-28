# Multiplayer test level (debug, not an original stage): a plain rectangle room with a respawning zombie zone, a gold chest, an item chest
# and a boss chest. Everything is the real code: StageObjects zone respawn (3..5 s, ENEMY_AI.md), GimmickChest roll / give, boss chest -> StageSession.end(1).
#   Start: godot --path godot -- --stage test_mp      (see godot/README.md "Multiplayer test level")
# Two players share one session (coop rules: scaling, targeting, blue-chest rule); per-player input does not exist yet, so player 2 stands still.
class_name TestLevel extends Node2D
const ID := "test_mp"
const W := 96                    # tiles
const H := 30
const FLOOR_ROW := 26            # floor surface y = 416
const FLOOR_Y := FLOOR_ROW * 16
const GOLD_CHEST_X := 480
const ITEM_CHEST_X := 560
const BOSS_CHEST_X := 640
const ZONE := {"x0": 760, "y0": FLOOR_Y, "x1": 1000, "y1": FLOOR_Y, "mode": 0, "pool": 1, "spawnLimit": 0, "b10": 1, "enemyParam": 0, "b11": 0, "name": "zombi", "tail": ""}
const GOLD_PAIR := [[(1 << 16) | 4, 1000]]       # category 1 index 4 = id 5 = 500 gold, weight 1000 x10 = always
const ITEM_PAIR := [[(14 << 16) | 0, 1000]]      # category 14 index 0 = id 7321, always (any character may take it)

var hit: StageHit
var players: Array = []
var objs: StageObjects
var session: StageSession
var hud: Hud
var gold_chest: GimmickChest
var item_chest: GimmickChest
var boss_chest: GimmickChest
var zombie: EnemyBase

static func make_hit() -> StageHit:
	var h := StageHit.new()
	h.w = W
	h.h = H
	h.data.resize(W * H * 2)
	for ty in H:
		for tx in W:
			var solid := ty >= FLOOR_ROW or ty < 2 or tx < 2 or tx >= W - 2
			h.data[(ty * W + tx) * 2] = 1                 # one room
			h.data[(ty * W + tx) * 2 + 1] = 3 if solid else 0
	return h

# `p_players`: Player nodes already created by the caller (position / save / kit are the caller's), in slot order. `local` = the slot this
# console controls (online, net/net_session.gd; solo 0): it gets the camera and the HUD's first gauge, the others stand.
func build(p_players: Array, with_camera := true, local := 0) -> void:
	hit = make_hit()
	players = p_players
	var bg := Node2D.new()                            # the backdrop sits behind every object band (enemies z -20, chests -30), not on top of them
	bg.z_index = DrawOrder.STAGE_BG
	bg.draw.connect(_draw_bg.bind(bg))
	add_child(bg)
	for i in players.size():
		var p: Player = players[i]
		p.hit = hit
		p.position = Vector2(200 + 32 * i, FLOOR_Y)
		p.fx = p.position.x
		p.fy = p.position.y
		p.on_ground = true
		add_child(p)
		if i != local:
			p.use_script = true                       # no per-player input yet: the others stand (online: copies fed by the net)
	objs = StageObjects.new()
	add_child(objs)
	objs.setup(hit, ID, players)                      # no set.dat for this id: empty object lists
	for p in players:
		if p.get("damage") == null:
			var pd := PlayerDamage.new()
			p.add_child(pd)
			pd.setup(p, objs)
			p.damage = pd
	var hud_list: Array = players.slice(local, local + 1) + players.slice(0, local) + players.slice(local + 1)   # the HUD draws its first player as the local one
	hud = Hud.create(hud_list)
	add_child(hud)
	session = StageSession.new()
	session.local_slot = local
	add_child(session)
	session.setup(players, objs, hud)
	gold_chest = _chest(GOLD_CHEST_X, 0, GOLD_PAIR)
	item_chest = _chest(ITEM_CHEST_X, 2, ITEM_PAIR)
	boss_chest = _chest(BOSS_CHEST_X, GimmickChest.BOSS, [])
	session.hook_chests([gold_chest, item_chest, boss_chest])   # setup ran before the chests existed
	objs._add_zone(ZONE)
	if not objs.zones.is_empty() and not objs.zones[0].members.is_empty():
		zombie = objs.zones[0].members[0]
		zombie.died.connect(session._on_enemy_died)   # the zone was added after session.setup
	if with_camera and local < players.size():
		var cam := PlayerCamera.new()
		players[local].add_child(cam)
		cam.setup(Vector2(W * 16, H * 16))

func _chest(x: int, type: int, pairs: Array) -> GimmickChest:
	var o := {"x": x, "y": FLOOR_Y, "mode": 0, "fields": {"type": type, "p1": false, "p2": -1, "p3": -1, "pairs": pairs}}
	var c := GimmickChest.add_to(objs, o)
	c.coop = players.size() >= 2
	if type == GimmickChest.BOSS:
		c.set_dormant(false)   # no boss in the test room: it stands from the start
	return c

func _draw_bg(c: Node2D) -> void:   # placeholder art: plain rectangles
	c.draw_rect(Rect2(0, 0, W * 16, H * 16), Color(0.08, 0.08, 0.14))
	c.draw_rect(Rect2(0, FLOOR_ROW * 16, W * 16, (H - FLOOR_ROW) * 16), Color(0.35, 0.3, 0.25))
	c.draw_rect(Rect2(0, 0, 32, H * 16), Color(0.25, 0.22, 0.2))
	c.draw_rect(Rect2((W - 2) * 16, 0, 32, H * 16), Color(0.25, 0.22, 0.2))
	c.draw_rect(Rect2(0, 0, W * 16, 32), Color(0.25, 0.22, 0.2))
