# Riffle page part (exe base 0x823db4c0, timer 0x823db268, leaves 0x823db6a0; docs/menus/shared-widgets.md section 1 "Riffle page"):
# 8 extra leaves in a ring; one starts every period P = factor x 0.125 (base factor 0.8 = 0.1 s, the Loading page sets 1.2 = 0.15 s); SE kind 6 at every period
# end (the stopping one included); a stop request (owner "ready", base: page time >= 0.75 s) makes the next period end finish the page and request the next page.
class_name PageRiffle extends RefCounted
signal se(kind: int)
signal finished(next_id: int, back: bool)
const SLOTS := 8
const PERIOD := 0.125
const READY_TIME := 0.75
const SE_PAGE := 6
var factor := 0.8
var se_on := true
var direction := 0         # 0 = forward (right to left), 1 = backward
var next_id := 0
var leaves: Array = []     # 8 slots: PageLeaf or null (inactive)
var started := 0           # leaves started so far
var next_slot := 0
var timer := 0.0
var stop_request := false
var done := false

func _init() -> void:
	leaves.resize(SLOTS)

func period() -> float:
	return factor * PERIOD

func active_count() -> int:
	var n := 0
	for l in leaves:
		if l != null:
			n += 1
	return n

# One update (page vt+0xc timer, then the leaves update 0x823db6a0). `ready` = the owner's vt+0x1c answer for this frame.
func step(dt: float, ready: bool) -> void:
	if not done:
		timer += dt
		var p := period()
		if timer >= p:
			timer -= p
			if not stop_request or timer >= p:
				_start_leaf()
			else:
				done = true
				finished.emit(next_id, direction != 0)
			if se_on:
				se.emit(SE_PAGE)
	for i in SLOTS:
		var l: PageLeaf = leaves[i]
		if l == null:
			continue
		l.advance(dt)
		if (l.dir == 0 and l.t <= 0.0) or (l.dir == 1 and l.t >= 1.0):
			leaves[i] = null
	if ready:
		stop_request = true

func _start_leaf() -> void:
	var l: PageLeaf
	if direction == 0:
		l = PageLeaf.new(1)   # t 1, dir 1, snapped
		l.change_dir(0)       # tau 0.01, turning left
	else:
		l = PageLeaf.new(0)
		l.change_dir(1)
	leaves[next_slot] = l
	next_slot = (next_slot + 1) % SLOTS
	started += 1
