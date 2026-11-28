# Headless test: godot --headless --path godot --script res://tests/net/hard_rule_test.gd
# Hard team rule (HARD_MODE.md RE 6, fix list H1 / H2): the exe's Finalize loop (0x8240b700) and the client's own Hard unlock (0x8247cb18).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

# team mask: Normal chapters 1..n_open, Hard chapters in hard_list
func _mask(normal_to: int, hard_list: Array) -> int:
	var m := 0
	for c in range(1, normal_to + 1):
		m |= 1 << (c - 1)
	for c in hard_list:
		m |= 1 << ((c - 1) + 32)
	return m

func _init() -> void:
	# (a) Hard ch 4 chosen, Hard open (ch 1) but ch 2..4 Hard missing -> Hard ch 1
	var r := NetSession.finalize_choice(_mask(6, [1]), 4, true)
	_check("a: Hard 4 -> Hard 1", r == [1, true], str(r))
	# Hard ch 4 open for everyone: unchanged
	r = NetSession.finalize_choice(_mask(6, [1, 2, 3, 4]), 4, true)
	_check("Hard 4 kept", r == [4, true], str(r))
	# Hard ch 4 chosen, Hard 3 open only: descends to 3
	r = NetSession.finalize_choice(_mask(6, [1, 3]), 4, true)
	_check("Hard 4 -> Hard 3", r == [3, true], str(r))
	# (b) Hard ch 3 chosen, nobody-has-Hard-ch1 -> Normal, highest Normal chapter <= 6 (not ch 3 when ch 5 is open)
	r = NetSession.finalize_choice(_mask(5, []), 3, true)
	_check("b: Hard 3, no Hard -> Normal 5", r == [5, false], str(r))
	r = NetSession.finalize_choice(_mask(8, []), 3, true)
	_check("b2: Normal capped at 6", r == [6, false], str(r))
	r = NetSession.finalize_choice(_mask(2, []), 3, true)
	_check("b3: Normal 2", r == [2, false], str(r))
	# (c) Normal ch 5, one member has only 3 -> Normal 3
	r = NetSession.finalize_choice(_mask(3, []), 5, false)
	_check("c: Normal 5 -> 3", r == [3, false], str(r))
	r = NetSession.finalize_choice(_mask(0, []), 1, false)
	_check("Normal 1 always", r == [1, false], str(r))
	# H2: a client needs its own unlock; the host does not
	var locked := SaveData.new_game()
	var open := SaveData.new_game()
	open.set_cleared(6, false)
	var s := NetSession.new()
	s.settings = {"max": 6, "hard": true, "chapter": 1}
	_check("client locked -> Normal", not s.stage_hard(locked))
	_check("client unlocked -> Hard", s.stage_hard(open))
	s._host = true
	_check("host uses the team setting", s.stage_hard(locked))
	s._host = false
	s.settings.hard = false
	_check("team Normal stays Normal", not s.stage_hard(open))
	s.free()
	print("FAILS: ", fails)
	quit(1 if fails else 0)
