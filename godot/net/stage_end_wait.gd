# Online stage-end wait of page 0x25 (docs/menus/online-results-extras.md, MN-online-results-extras-4; exe 0x8241f9d0 / 0x82420c18). While the page is open this console sends
# STAGE_END = [slot, score, bits] every 500 ms and at once when the bits change (reliable; a client's goes through the host, which relays it). bit 0 = done (the exe's upload
# states are over; nothing is uploaded here), bit 1 = ended: set once every other member is done. The exe sets bit 1 when its Xbox session has ended; our transport has no such
# session, so this message stands in for it (V 2026-12-04, Q10). The page may turn to Results when every member still in the session has sent a score and bit 1.
# A member silent for 30 s is dropped by the host with the peer kick. A lost connection ends the wait (the exe: no session members left).
extends RefCounted
const SEND_S := 0.5        # 0x82420c18: net message 8 every 500 ms
const SILENT_S := 30.0     # 0x8241f9d0: 30000 ms
const DONE := 1
const ENDED := 2

var open := false          # this console is on page 0x25
var score := 0             # own Results Total
var reports := {}          # roster slot -> [score, bits] last received
var _silent := {}          # roster slot -> seconds without a report while this page is open (host)
var _send_t := 0.0
var _sent_bits := 0        # own bits as last sent
var _net: NetSession

func _init(p_net: NetSession) -> void:
	_net = p_net

func reset() -> void:      # a new stage
	open = false
	score = 0
	reports.clear()
	_silent.clear()
	_send_t = 0.0
	_sent_bits = 0

func begin(total: int) -> void:
	open = true
	score = total
	_silent.clear()
	_send()

func close() -> void:      # the page turned to Results
	open = false

func receive(slot: int, p_score: int, bits: int) -> void:
	reports[slot] = [p_score, bits]
	_silent[slot] = 0.0

func ready() -> bool:
	if not _net.connection_up():
		return true
	if (_sent_bits & ENDED) == 0:
		return false
	for slot in _net.other_member_slots():
		if not reports.has(slot) or int(reports[slot][0]) < 0 or (int(reports[slot][1]) & ENDED) == 0:
			return false
	return true

func tick(dt: float) -> void:
	if not open or not _net.connection_up():
		return
	_send_t += dt
	if _bits() != _sent_bits or _send_t >= SEND_S:
		_send()
	if not _net.is_host():
		return
	for slot in _net.other_member_slots():
		_silent[slot] = float(_silent.get(slot, 0.0)) + dt
		if _silent[slot] > SILENT_S:
			_net.drop_member(slot)

func _bits() -> int:
	for slot in _net.other_member_slots():
		if not reports.has(slot) or (int(reports[slot][1]) & DONE) == 0:
			return DONE
	return DONE | ENDED

func _send() -> void:
	_send_t = 0.0
	_sent_bits = _bits()
	_net.send_stage_end(score, _sent_bits)
