## Maria's Hymn (beast row 4; class 0x82529510, vtable 0x821ef030, update 0x82529718; MARIA.md 3). The main object has no hit box: it follows the caster (cast point feet + 5.5, 16 px up) and releases seven notes (class 0x82529978, MariaHymnNote) at the table 0x821c3320: absolute times 0, 0.358, 1.684, 1.977, 2.26, 2.655, 3.102 s after the cast
## with the frames 8, 9, 8, 8, 7, 7, 8 of p_es00. The first comes out on the first update; each next timer is the difference of the table times.
## MEASURED (maria_hymn3): the first note comes out 1 tick after the cast state starts, the next ones follow the table with +0.5 tick each (a timer that overshoots is not carried), the
## spawn point is x = the caster, y = feet - 10.5 (the cast point feet + 5.5 minus 16). The cast state itself
## lasts 4.727 s (0x83482150, DLL update 0x834915d0): the singing voice 0x1e plays meanwhile and a state change request cancels it. Damage: category 7 id 4 (beast row 4).
class_name MariaHymn extends MariaShot

const TIMES := [0.0, 0.358, 1.684, 1.977, 2.26, 2.655, 3.102]
const KINDS := [8, 9, 8, 8, 7, 7, 8]
const LIFETIME := 60.0              # 0x821c3000

var timer := 0.0                    # +0x17c
var count := 0                      # +0x180, notes released
var type := 0

func setup_hymn(facing: int, t: int, dmg: float, at: Vector2) -> void:
	base_dir = ES
	setup(4, t + 1, facing, dmg, at + Vector2(0, -16))
	type = t

func hit_rects() -> Array:
	return []

func _follow() -> void:
	if is_instance_valid(thrower):
		position = thrower.position + Vector2(0, CAST_DY - HOST_UP - 16.0)

func _update(dt: float) -> void:
	if age > LIFETIME:
		remove()
		return
	_follow()
	if count >= TIMES.size():
		if get_meta("notes_left", 0) <= 0:
			remove()
		return
	timer -= dt
	if timer < 0.0:
		_spawn(count)
		count += 1
		if count < TIMES.size():
			timer = TIMES[count] - TIMES[count - 1]

func _spawn(i: int) -> void:
	var n := MariaHymnNote.new()
	adopt(n)
	n.setup_note(dir, type, power, position, KINDS[i], self)
	if add_shot.is_valid():
		add_shot.call(n)
	else:
		get_parent().add_child(n)
	set_meta("notes_left", int(get_meta("notes_left", 0)) + 1)

func note_gone() -> void:
	set_meta("notes_left", int(get_meta("notes_left", 0)) - 1)
