# Registry of the lobby's levels: loads every LevelDef resource in res://stage/levels/, sorted by number. To add a level, add a .tres there.
class_name LevelRegistry
const DIR := "res://stage/levels"
static var _cache: Array = []

static func all() -> Array:
	if _cache.is_empty():
		for f in DirAccess.get_files_at(DIR):
			f = f.trim_suffix(".remap")   # exported builds list the remapped resource
			if f.ends_with(".tres"):
				var d = load(DIR.path_join(f))
				if d is LevelDef:
					_cache.append(d)
		_cache.sort_custom(func(a, b): return a.number < b.number)
	return _cache

static func get_def(number: int) -> LevelDef:
	for d in all():
		if d.number == number:
			return d
	return null

static func stage_of(number: int) -> String:   # "" = no such level (not available yet)
	var d := get_def(number)
	return d.stage_id if d != null else ""

static func title_of(number: int) -> String:
	var d := get_def(number)
	return d.title if d != null else ""

# Numbers listed in Select a Chapter for this save and difficulty, ascending.
static func open_numbers(save: SaveData, hard: bool) -> Array:
	var out := []
	for d in all():
		if hard and not d.hard_list:
			continue
		if d.unlock == LevelDef.Unlock.ALWAYS or save.chapter_open(d.number, hard):
			out.append(d.number)
	return out

static func has_records(number: int) -> bool:   # save High Score / Best Time / clear flag exist for it
	var d := get_def(number)
	return d != null and d.records
