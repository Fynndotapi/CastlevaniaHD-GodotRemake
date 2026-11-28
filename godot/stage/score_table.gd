# The Survival score table (exe save +0x4bd0, docs/SURVIVAL.md "Scoring" / "Sync", CONFIRMED): 6 entries of 8 bytes {u8 network id (0 = free), s32 score}, lock
# +0x4c00, setter 0x82224158(id, score) = find the entry of the id or take the first free one. Every player-state packet (0x8243f738) carries the sender's Results
# Total and stores it in the sender's own table; the receiver (0x82440108) stores the sender's. Ids here are roster slot + 1 (0 stays "free").
class_name ScoreTable extends RefCounted
const SIZE := 6
var ids: Array = []      # u8 network ids, 0 = free
var scores: Array = []   # s32

func _init() -> void:
	clear()

func clear() -> void:
	ids = []
	scores = []
	for i in SIZE:
		ids.append(0)
		scores.append(0)

# 0x82224158: the entry of `id`, else the first free entry; a full table without the id drops the update (the exe loop ends without a store).
func set_score(id: int, score: int) -> bool:
	if id <= 0:
		return false
	for i in SIZE:
		if ids[i] == id:
			scores[i] = clampi(score, -2147483648, 2147483647)
			return true
	for i in SIZE:
		if ids[i] == 0:
			ids[i] = id
			scores[i] = clampi(score, -2147483648, 2147483647)
			return true
	return false

func has(id: int) -> bool:
	return ids.has(id) and id != 0

func score_of(id: int, default := 0) -> int:
	for i in SIZE:
		if ids[i] == id and id != 0:
			return int(scores[i])
	return default

func entries() -> Array:   # [[id, score], ...] of the used entries in table order
	var r := []
	for i in SIZE:
		if ids[i] != 0:
			r.append([ids[i], scores[i]])
	return r
