## The Belmont command input: the host's input history and the DLL's command matcher (JONATHAN.md 5 "How an art starts"). Shared by Jonathan and the
## later Belmonts; each character hands in its own command table.
class_name BelmontCommands extends RefCounted

## Held-word bits (host `& 0x7f`): directions are absolute (left / right swapped by facing at match time), buttons X and Y.
const LEFT := 1
const RIGHT := 2
const UP := 4
const DOWN := 8
const X := 0x20
const Y := 0x40
## Command steps are relative to the facing: back / forward instead of left / right.
const BACK := 1
const FWD := 2
const DIRS := 0xf
const MAX_ENTRIES := 20   # host list at player +0x96c
const CLEAR_TIME := 0.5   # 0x82103838: the list is cleared when it does not change for this long

## Held words, oldest first.
var entries: Array[int] = []
var idle_t := 0.0
var _last := 0

## One host frame (0x824495e8): a non-zero held word that differs from the last entry is appended (the oldest dropped beyond 20); an unchanged list is
## cleared after 0.5 s.
func feed(held: int, dt: float) -> void:
	held &= 0x7f
	if held != 0 and (entries.is_empty() or held != entries[entries.size() - 1]):
		entries.append(held)
		if entries.size() > MAX_ENTRIES:
			entries.pop_front()
		idle_t = 0.0
		return
	idle_t += dt
	if idle_t >= CLEAR_TIME:
		clear()

func clear() -> void:
	entries.clear()
	idle_t = 0.0

## The held word as the history stores it (the facing swaps nothing here).
static func held_word(left: bool, right: bool, up: bool, down: bool, x: bool, y: bool) -> int:
	return (LEFT if left else 0) | (RIGHT if right else 0) | (UP if up else 0) | (DOWN if down else 0) | (X if x else 0) | (Y if y else 0)

## True when `command` (newest step first; BACK / FWD / UP / DOWN, or the button bit Y / X) is found in the history
## (0x83136660): walk the entries from the newest; an entry equal to the next step advances, a button step needs that button in the entry, an entry
## holding the opposite direction of a direction step aborts, any other entry is skipped.
func matches(command: Array, facing: int) -> bool:
	var step := 0
	var i := entries.size() - 1
	while i >= 0 and step < command.size():
		var e := _relative(entries[i], facing)
		var s: int = command[step]
		if s & DIRS:
			if (e & DIRS) == s:
				step += 1
			elif (e & DIRS & _opposite(s)) != 0:
				return false
		elif e & s:
			step += 1
		i -= 1
	return step == command.size()

## The art among `table` (entries with "command") that matches with the most steps, owned and affordable; -1 for none. `owned` / `afford` take the table row.
func pick(table: Array, facing: int, owned: Callable, afford: Callable) -> int:
	var best := -1
	var best_len := 0
	for k in table.size():
		var cmd: Array = table[k]["command"]
		if cmd.size() > best_len and owned.call(table[k]) and afford.call(table[k]) and matches(cmd, facing):
			best = k
			best_len = cmd.size()
	return best

# Held word with left / right turned into back / forward for a character facing right (+1) or left (-1).
static func _relative(word: int, facing: int) -> int:
	if facing >= 0:
		return (word & ~3) | (BACK if word & LEFT else 0) | (FWD if word & RIGHT else 0)
	return (word & ~3) | (BACK if word & RIGHT else 0) | (FWD if word & LEFT else 0)

static func _opposite(step: int) -> int:
	match step:
		BACK: return FWD
		FWD: return BACK
		UP: return DOWN
		DOWN: return UP
	return 0
