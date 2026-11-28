# Own button-glyph art for the non-Xbox layouts (roadmap M3/15 phase 2, DECISIONS.md): PlayStation symbols, Nintendo letters, shoulder / trigger labels, keycaps.
# NOT in the game files: drawn here from plain geometry and a tiny 5x7 pixel font into Images (no outside art, no logos), in the ranktex_0 cell style
# (48 px source cells: a coloured circle with a dark outline and a white symbol; 72 x 32 grey rounded labels like the LB / RB cells; keycaps 48 px high).
# `white = true` gives the convsym-style variant: only the white shapes / text, no body, for text drawn in the FONT style (tinted by the caller).
class_name PromptArt

const CELL := 48
const OUTLINE := Color(0.12, 0.12, 0.14)
const GREY_FILL := Color(0.84, 0.84, 0.86)
const GREY_TEXT := Color(0.28, 0.28, 0.32)

# 5 x 7 pixel font, one string per glyph, rows top to bottom separated by "/"
const FONT := {
	"A": "01110/10001/10001/11111/10001/10001/10001", "B": "11110/10001/10001/11110/10001/10001/11110", "C": "01110/10001/10000/10000/10000/10001/01110",
	"D": "11110/10001/10001/10001/10001/10001/11110", "E": "11111/10000/10000/11110/10000/10000/11111", "F": "11111/10000/10000/11110/10000/10000/10000",
	"G": "01110/10001/10000/10111/10001/10001/01111", "H": "10001/10001/10001/11111/10001/10001/10001", "I": "01110/00100/00100/00100/00100/00100/01110",
	"J": "00111/00010/00010/00010/00010/10010/01100", "K": "10001/10010/10100/11000/10100/10010/10001", "L": "10000/10000/10000/10000/10000/10000/11111",
	"M": "10001/11011/10101/10101/10001/10001/10001", "N": "10001/11001/10101/10011/10001/10001/10001", "O": "01110/10001/10001/10001/10001/10001/01110",
	"P": "11110/10001/10001/11110/10000/10000/10000", "Q": "01110/10001/10001/10001/10101/10010/01101", "R": "11110/10001/10001/11110/10100/10010/10001",
	"S": "01111/10000/10000/01110/00001/00001/11110", "T": "11111/00100/00100/00100/00100/00100/00100", "U": "10001/10001/10001/10001/10001/10001/01110",
	"V": "10001/10001/10001/10001/10001/01010/00100", "W": "10001/10001/10001/10101/10101/10101/01010", "X": "10001/10001/01010/00100/01010/10001/10001",
	"Y": "10001/10001/01010/00100/00100/00100/00100", "Z": "11111/00001/00010/00100/01000/10000/11111",
	"0": "01110/10001/10011/10101/11001/10001/01110", "1": "00100/01100/00100/00100/00100/00100/01110", "2": "01110/10001/00001/00010/00100/01000/11111",
	"3": "11110/00001/00001/01110/00001/00001/11110", "4": "00010/00110/01010/10010/11111/00010/00010", "5": "11111/10000/11110/00001/00001/10001/01110",
	"6": "00110/01000/10000/11110/10001/10001/01110", "7": "11111/00001/00010/00100/01000/01000/01000", "8": "01110/10001/10001/01110/10001/10001/01110",
	"9": "01110/10001/10001/01111/00001/00010/01100",
	"+": "00000/00100/00100/11111/00100/00100/00000", "-": "00000/00000/00000/11111/00000/00000/00000", "'": "00100/00100/01000/00000/00000/00000/00000",
	",": "00000/00000/00000/00000/00110/00100/01000", ".": "00000/00000/00000/00000/00000/01100/01100", "/": "00001/00001/00010/00100/01000/10000/10000",
	";": "00000/01100/01100/00000/01100/00100/01000", "=": "00000/00000/11111/00000/11111/00000/00000", "[": "01110/01000/01000/01000/01000/01000/01110",
	"]": "01110/00010/00010/00010/00010/00010/01110", "\\": "10000/10000/01000/00100/00010/00001/00001", "`": "01000/00100/00010/00000/00000/00000/00000",
	"?": "01110/10001/00001/00110/00100/00000/00100", " ": "00000/00000/00000/00000/00000/00000/00000",
}

# ---- text coverage -------------------------------------------------------------------------------------------------

# width of `text` at pixel scale `s` (1 px gap between glyphs, scaled)
static func text_width(text: String, s: int) -> int:
	return maxi(0, text.length() * 6 * s - s)

# coverage mask (w x h floats 0..1) of `text` at scale s, softened by one 3 x 3 pass so the blocky pixel font reads smooth at this size
static func text_mask(text: String, s: int) -> Dictionary:
	var w := text_width(text, s) + 4
	var h := 7 * s + 4
	var m := PackedFloat32Array()
	m.resize(w * h)
	for ci in text.length():
		var rows: PackedStringArray = String(FONT.get(text[ci].to_upper(), "11111/10001/10001/10001/10001/10001/11111")).split("/")
		for ry in 7:
			for rx in 5:
				if rows[ry][rx] == "1":
					for dy in s:
						for dx in s:
							m[(2 + ry * s + dy) * w + 2 + ci * 6 * s + rx * s + dx] = 1.0
	var o := PackedFloat32Array()
	o.resize(w * h)
	for y in h:
		for x in w:
			var acc := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < w and yy < h:
						acc += m[yy * w + xx] * (2.0 if (dx == 0 and dy == 0) else 1.0)
			o[y * w + x] = minf(1.0, acc / 6.0 * 1.5)
	return {"w": w, "h": h, "m": o}

# ---- helpers -------------------------------------------------------------------------------------------------------

static func _cov(d: float, half: float) -> float:   # stroke coverage from the distance to its centre line
	return clampf(half - d + 0.5, 0.0, 1.0)

static func _over(img: Image, x: int, y: int, c: Color, a: float) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() or a <= 0.0:
		return
	var b := img.get_pixel(x, y)
	var oa := a + b.a * (1.0 - a)
	if oa <= 0.0:
		return
	var rgb := (Vector3(c.r, c.g, c.b) * a + Vector3(b.r, b.g, b.b) * b.a * (1.0 - a)) / oa
	img.set_pixel(x, y, Color(rgb.x, rgb.y, rgb.z, oa))

static func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _rrect_alpha(x: float, y: float, x0: float, y0: float, x1: float, y1: float, r: float) -> float:   # coverage of a rounded rect
	var cx := clampf(x, x0 + r, x1 - r)
	var cy := clampf(y, y0 + r, y1 - r)
	return clampf(r - Vector2(x, y).distance_to(Vector2(cx, cy)) + 0.5, 0.0, 1.0) * (1.0 if (x >= x0 - 0.5 and x <= x1 + 0.5 and y >= y0 - 0.5 and y <= y1 + 0.5) else 0.0)

static func _stamp_text(img: Image, text: String, scale: int, cx: float, cy: float, col: Color) -> void:
	var t := text_mask(text, scale)
	var ox := int(round(cx - t.w * 0.5))
	var oy := int(round(cy - t.h * 0.5))
	for y in int(t.h):
		for x in int(t.w):
			_over(img, ox + x, oy + y, col, float(t.m[y * int(t.w) + x]))

# stroke coverage of a PlayStation symbol at point p (relative to the cell centre)
static func _symbol_cov(sym: String, p: Vector2) -> float:
	match sym:
		"cross":
			return maxf(_cov(_seg(p, Vector2(-8, -8), Vector2(8, 8)), 2.0), _cov(_seg(p, Vector2(-8, 8), Vector2(8, -8)), 2.0))
		"circle":
			return _cov(absf(p.length() - 9.0), 2.0)
		"square":
			return _cov(absf(maxf(absf(p.x), absf(p.y)) - 8.0), 2.0) * (1.0 if maxf(absf(p.x), absf(p.y)) < 11.0 else 0.0)
		"triangle":
			var a := Vector2(0, -10.0)
			var b := Vector2(-10.0, 7.0)
			var c := Vector2(10.0, 7.0)
			return _cov(minf(_seg(p, a, b), minf(_seg(p, b, c), _seg(p, c, a))), 2.0)
	return 0.0

# ---- cells ---------------------------------------------------------------------------------------------------------

# 48 x 48 round button: spec {sym: "cross" .. or "", label: "B", color}; white = symbol only
static func circle_button(sym: String, label: String, fill: Color, white := false) -> Image:
	var img := Image.create(CELL, CELL, false, Image.FORMAT_RGBA8)
	var ctr := Vector2(23.5, 23.5)
	if not white:
		var rim := fill.darkened(0.55)
		for y in CELL:
			for x in CELL:
				var d := Vector2(x, y).distance_to(ctr)
				var a_out := clampf(21.8 - d + 0.5, 0.0, 1.0)
				if a_out <= 0.0:
					continue
				var a_in := clampf(19.3 - d + 0.5, 0.0, 1.0)
				var body := fill.lerp(Color.WHITE, 0.22 * (1.0 - y / float(CELL)))
				var c := rim.lerp(body, a_in)
				c.a = a_out
				img.set_pixel(x, y, c)
	var ink := Color.WHITE
	if sym != "":
		for y in CELL:
			for x in CELL:
				_over(img, x, y, ink, _symbol_cov(sym, Vector2(x, y) - ctr))
	elif label != "":
		_stamp_text(img, label, 3 if label.length() == 1 else 2, ctr.x, ctr.y, ink)
	return img

# 72+ x 32 rounded label like the LB / RB cells (grey, dark outline, dark text); white = text only
static func pill(text: String, white := false) -> Image:
	var s := 3 if text.length() <= 2 else 2
	var w := maxi(72, text_width(text, s) + 22)
	var img := Image.create(w, 32, false, Image.FORMAT_RGBA8)
	if not white:
		for y in 32:
			for x in w:
				var ao := _rrect_alpha(x, y, 0.5, 0.5, w - 1.5, 30.5, 9.0)
				if ao <= 0.0:
					continue
				var ai := _rrect_alpha(x, y, 2.5, 2.5, w - 3.5, 28.5, 7.0)
				var c := OUTLINE.lerp(GREY_FILL.lerp(Color.WHITE, 0.25 * (1.0 - y / 32.0)), ai)
				c.a = ao
				img.set_pixel(x, y, c)
	_stamp_text(img, text, s, w * 0.5, 15.5, Color.WHITE if white else GREY_TEXT)
	return img

# keycap, 48 px high: a rounded cap with a darker lower edge and the key's name; arrows (label "<", ">", "^", "v") draw a triangle
static func keycap(label: String, white := false) -> Image:
	var arrow := label in ["<", ">", "^", "v"]
	var s := 3 if label.length() == 1 else 2
	var w := CELL if arrow else maxi(CELL, text_width(label, s) + 22)
	var img := Image.create(w, CELL, false, Image.FORMAT_RGBA8)
	if not white:
		for y in CELL:
			for x in w:
				var ao := _rrect_alpha(x, y, 1.0, 3.0, w - 2.0, 45.0, 8.0)
				if ao <= 0.0:
					continue
				var ai_top := _rrect_alpha(x, y, 3.0, 5.0, w - 4.0, 38.0, 6.0)
				var ai_all := _rrect_alpha(x, y, 3.0, 5.0, w - 4.0, 43.0, 6.0)
				var side := OUTLINE.lerp(GREY_FILL.darkened(0.3), ai_all)
				var c := side.lerp(GREY_FILL.lerp(Color.WHITE, 0.3), ai_top)
				c.a = ao
				img.set_pixel(x, y, c)
	else:
		for y in CELL:
			for x in w:
				var ring := _rrect_alpha(x, y, 1.0, 3.0, w - 2.0, 45.0, 8.0) - _rrect_alpha(x, y, 4.0, 6.0, w - 5.0, 42.0, 5.0)
				_over(img, x, y, Color.WHITE, clampf(ring, 0.0, 1.0))
	var ink := Color.WHITE if white else GREY_TEXT
	var cy := 21.5
	if arrow:
		var dir: Vector2 = {"<": Vector2(-1, 0), ">": Vector2(1, 0), "^": Vector2(0, -1), "v": Vector2(0, 1)}[label]
		var perp := Vector2(-dir.y, dir.x)
		var c0 := Vector2(w * 0.5 - 0.5, cy)
		var tip := c0 + dir * 10.0
		var b1 := c0 - dir * 8.0 + perp * 10.0
		var b2 := c0 - dir * 8.0 - perp * 10.0
		for y in CELL:
			for x in w:
				var p := Vector2(x, y)
				var inside := _tri_in(p, tip, b1, b2)
				if inside:
					_over(img, x, y, ink, 1.0)
				else:
					_over(img, x, y, ink, _cov(minf(_seg(p, tip, b1), minf(_seg(p, b1, b2), _seg(p, b2, tip))), 0.5) * 0.9)
	else:
		_stamp_text(img, label, s, w * 0.5, cy, ink)
	return img

static func _tri_in(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))

# Image of a spec {kind: "circle" | "pill" | "key", sym, label, color}
static func render(spec: Dictionary, white := false) -> Image:
	match String(spec.get("kind", "")):
		"circle":
			return circle_button(String(spec.get("sym", "")), String(spec.get("label", "")), spec.get("color", Color(0.35, 0.35, 0.4)), white)
		"pill":
			return pill(String(spec.label), white)
		"key":
			return keycap(String(spec.label), white)
	return null
