# The exe's text table (assets/json/text_en.json, bundled by rebuild step "text"): text id = category << 16 | index, strings stored per category.
# Category 16 is the menu / lobby category (HARD_MODE.md H9: index 0x67 "Hard", 0x68 "Normal").
class_name GameText extends RefCounted

const PATH := "res://assets/json/text_en.json"
const CAT_MENU := 16
const HARD := 0x67
const NORMAL := 0x68
static var _t: Dictionary = {}

static func get_text(cat: int, index: int, fallback := "") -> String:
	if _t.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			return fallback
		var d = JSON.parse_string(f.get_as_text())
		if not (d is Dictionary):
			return fallback
		_t = d
	var cats: Array = _t.categories
	if cat < 0 or cat >= cats.size() or index < 0 or index >= int(cats[cat].count):
		return fallback
	var i := int(cats[cat].first) + index
	var s: Array = _t.strings
	return ButtonPrompts.swap_text(String(s[i])) if i < s.size() else fallback   # button words of the current layout (M3/15)

static func difficulty(hard: bool) -> String:
	return get_text(CAT_MENU, HARD if hard else NORMAL, "Hard" if hard else "Normal")
