# eraseWall (class 15, create 0x8238f518, vtable 0x821e61c8, init 0x8238f6a8, update 0x8238f758, draw 0x8238f858), docs/gimmicks/eraseWall.md.
# A picture only (data/gimmick/ewall/ewall<p0>_<p1>.dds, p0/p1 = params 0/1), no collision. Placed as the child of an attackBreakWall (stage 00_08:
# index 5 -> 6). Message 0x209 from the parent (handler 0x8238fcc8) arms it once; then the picture fades out: alpha = 1 - t / 3 (`0x821df680`
# = 1/3) over 3 s, then the object dies. Online: arming sends the 0x20f packet once (net_send) and the kind-6 receive (net_recv) arms the other copies without a relay (exe layout M5/30; ours INFERRED). INFERRED: x, y = top-left corner of the picture
# (320x176 at (1824, 336), both tile aligned: CONFIRMED top-left, quad centred on x + w/2, y + h/2). Draw 0x8238f858: layer 5 (FRONT), depth 20655.36 =
# [0x8292232c] -> DrawOrder.layer_depth(5, 20655.36): in front of the players and the fg walls. The DLC pictures (00_09 p0 3: ewall03_00..02, 00_11 p0 7:
# ewall07_00..01) are extracted by tools/rebuild_assets.mjs dlcEwall into the same folder.
class_name GimmickEraseWall extends Node2D
const DIR := "res://assets/gimmicks/ewall"
const FADE_TIME := 3.0
var state := 1          # 1 wait, 2 fading, 3 dead
var t := 0.0
var armed := false
var sent := false       # +0x115: the 0x20f packet was sent (or the kind-6 packet received): no relay
var so: StageObjects = null
var spr: Sprite2D

static func add_to(so: Node, o: Dictionary) -> GimmickEraseWall:
	var e := GimmickEraseWall.new()
	var p: Array = o.params
	e.position = Vector2(int(o.x), int(o.y))
	e.z_index = DrawOrder.layer_depth(5, 20655.36)
	var tex := "%s/ewall%02d_%02d.png" % [DIR, int(p[0]), int(p[1])]
	if ResourceLoader.exists(tex):
		e.spr = Sprite2D.new()
		e.spr.centered = false
		e.spr.texture = load(tex)
		e.add_child(e.spr)
	e.so = so as StageObjects
	so.add_child(e)
	so.movers.append(e)
	return e

func message(_on = true) -> void:   # 0x209 (the exe sets it only while +0x115 == 0)
	if not sent:
		armed = true

func _relay() -> void:   # 0x8238fe50: once, the 0x20f packet to the other consoles
	if not sent and so != null and so.online():
		sent = true
		so.net_send(self, 1)

## Kind-6 receive 0x8238fcf8: armed and marked sent (no relay back). The host's broadcast also reaches the sender, which is past state 1 by then.
func net_recv(_word: int, _slot: int) -> void:
	if state == 1 and not armed:
		sent = true
		armed = true

func update(dt: float, _players: Array) -> void:
	match state:
		1:
			if armed:
				_relay()
				state = 2
				t = 0.0
		2:
			t += dt
			var a := 1.0 - t / FADE_TIME
			if a > 0.0:
				if spr:
					spr.modulate.a = a
			else:
				state = 3
				visible = false
