# Menace's corpse dissolve (draw 0x822a0268 with +0xf4fe set, timers from state 0x16 0x822a6320; docs/enemies/last.md "Death dissolve").
# 25 pieces from the table 0x821dc9e8 (joint, OPD frame). Piece i starts when i <= 0.3 x t (t = seconds since the death anim ended, +0xf4d0) and then
# counts its own time T (+0xf5d4 + 4i). While T < 50 s and not done, its joint sprite is hidden and drawn by the piece instead: the frame loses its top
# `rows` source rows (+0xf670 + 4i; rows += 1 per update while rows < R, R = 3 x max(2.5 T - rows / w, 0)), and every removed row u still within
# d = 40 (R - u) < 150 is drawn as one particle per source pixel: table 0x821dcba0 entry (dx, dy, L, A, D) picked per pixel, alpha = 1 - d / (150 L),
# offset (dx, dy) x s with s = (50 A c + 5) c, c = max(0.1 (R - u) - D, 0) (screen px, y down = falling ash). The piece is done when a row at or past
# the frame height has d >= 150. The pixel -> entry pick in the exe hashes the vertex values (0x822a0268, lane code): here a fixed hash of (piece,
# row, pixel) (INFERRED, the only guessed part). Runs on its own: the enemy is already `removed` (the boss chest) while this plays.
class_name MenaceDissolve extends Node2D

const TABLE := [[24, 0], [7, 10], [21, 3], [10, 6], [25, 4], [11, 7], [27, 5], [12, 8], [1, 13], [13, 9], [5, 11], [14, 27], [37, 28], [15, 19], [38, 29],
	[2, 15], [17, 20], [3, 16], [0, 14], [29, 21], [31, 22], [18, 23], [19, 24], [33, 25], [35, 26]]
const CELLS := [[0.0, 1.0, 1.0, 6.0, 0.1], [0.1, 0.9, 0.5, 6.1, 0.35], [0.2, 0.8, 0.9, 6.2, 0.0], [0.3, 0.7, 0.6, 6.3, 0.3], [0.4, 0.6, 0.8, 6.4, 0.25],
	[-0.4, 1.0, 0.7, 4.5, 0.1], [-0.3, 1.1, 0.7, 4.6, 0.05], [-0.2, 1.2, 0.9, 4.7, 0.1], [-0.1, 1.3, 0.6, 4.8, 0.2], [0.0, 1.4, 1.0, 4.9, 0.3],
	[1.0, 0.5, 1.0, 5.0, 0.15], [0.9, 0.6, 1.1, 2.9, 0.3], [0.8, 0.7, 1.2, 2.8, 0.1], [0.7, 0.8, 1.3, 2.7, 0.3], [0.6, 0.9, 1.4, 2.6, 0.25],
	[-0.6, 0.5, 0.5, 2.5, 0.1], [-0.7, 0.6, 0.6, 2.4, 0.05], [-0.8, 0.7, 0.7, 2.3, 0.1], [-0.9, 0.8, 0.8, 2.2, 0.2], [-1.0, 0.9, 0.9, 2.1, 0.35]]
const START_RATE := 0.3     # DAT_821c1240
const T_MAX := 50.0         # DAT_821c4524
const ROW_RATE := 2.5       # DAT_821d4ac4
const ROW_K := 3.0          # DAT_821be748
const D_PER_ROW := 40.0     # DAT_821d8f34
const D_MAX := 150.0        # DAT_821c4468
const C_K := 0.1            # DAT_821037d8
const S_K := 50.0           # DAT_821c4524
const S_0 := 5.0            # DAT_821d8700

var jp: JntPlayer
var t := 0.0
var pieces: Array = []      # {active, T, rows, done, sprite, w, h, cells: {row: [Sprite2D]}}
var particles := 0          # live particle sprites (tests)

func start(p_jp: JntPlayer) -> void:
	jp = p_jp
	for e in TABLE:
		pieces.append({"active": false, "T": 0.0, "rows": 0, "done": false, "cells": {}})

func all_done() -> bool:
	for p in pieces:
		if not p.done:
			return false
	return true

func _physics_process(dt: float) -> void:
	if jp == null:
		return
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		if p.active:
			p.T += dt
		if float(i) <= t * START_RATE:
			p.active = true
	t += dt
	for i in pieces.size():
		_piece(i)
	if all_done():
		for p in pieces:
			_clear(p)
		set_physics_process(false)

func _piece(i: int) -> void:
	var p: Dictionary = pieces[i]
	if not p.active or p.done or p.T >= T_MAX:
		return
	var j: int = TABLE[i][0]
	if j >= jp.sprites.size():
		p.done = true
		return
	var s: Sprite2D = jp.sprites[j]
	if s.texture == null:
		p.done = true
		return
	if not p.has("w"):
		p.w = int(s.texture.get_width())
		p.h = int(s.texture.get_height())
		p.off = s.offset
		p.sprite = s
	var w: int = p.w
	var h: int = p.h
	var r := ROW_K * maxf(ROW_RATE * p.T - float(p.rows) / float(w), 0.0)
	if float(p.rows) < r:
		p.rows += 1
	# the remaining frame below the removed rows (the drawn top is eaten, whatever the flips)
	var rows: int = mini(p.rows, h)
	s.region_enabled = true
	if s.flip_v:
		s.region_rect = Rect2(0, 0, w, h - rows)
	else:
		s.region_rect = Rect2(0, rows, w, h - rows)
	s.offset = p.off + Vector2(0, rows)
	s.visible = rows < h
	# removed rows as falling pixels
	for u in range(0, p.rows + 1):
		var dr := r - float(u)
		var d := dr * D_PER_ROW
		if d >= D_MAX:
			if u >= h:
				p.done = true
			if p.cells.has(u):
				_free_row(p, u)
			continue
		if u >= h:
			continue
		if not p.cells.has(u):
			p.cells[u] = _make_row(i, s, u, w, h)
		var row: Array = p.cells[u]
		for c in row.size():
			var px: Sprite2D = row[c]
			var e: Array = CELLS[px.get_meta("k")]
			var a := maxf(1.0 - d / (D_MAX * float(e[2])), 0.0)
			var cc := maxf(dr * C_K - float(e[4]), 0.0)
			var sv := (S_K * float(e[3]) * cc + S_0) * cc
			px.global_position = px.get_meta("base") + Vector2(float(e[0]), float(e[1])) * sv
			px.modulate.a = a
	if p.done:
		s.visible = false
		_clear(p)

func _make_row(i: int, s: Sprite2D, u: int, w: int, h: int) -> Array:
	var out: Array = []
	var sy := (h - 1 - u) if s.flip_v else u
	for c in w:
		var sx := (w - 1 - c) if s.flip_h else c
		var px := Sprite2D.new()
		px.texture = s.texture
		px.material = s.material
		px.centered = false
		px.region_enabled = true
		px.region_rect = Rect2(sx, sy, 1, 1)
		px.z_index = s.z_index
		px.z_as_relative = s.z_as_relative
		add_child(px)
		# the pixel's place on the uncut frame: local (offset + (c, u)) through the joint sprite's transform
		var base := s.global_transform * (Vector2(pieces[i].off) + Vector2(c, u))
		px.global_position = base
		px.global_rotation = s.global_rotation
		px.global_scale = s.global_scale
		px.set_meta("base", base)
		px.set_meta("k", (i * 7 + u * 13 + c * 31) % CELLS.size())   # INFERRED pick (the exe hashes vertex values)
		out.append(px)
		particles += 1
	return out

func _free_row(p: Dictionary, u: int) -> void:
	for px in p.cells[u]:
		if is_instance_valid(px):
			px.queue_free()
			particles -= 1
	p.cells.erase(u)

func _clear(p: Dictionary) -> void:
	for u in p.cells.keys():
		_free_row(p, u)
