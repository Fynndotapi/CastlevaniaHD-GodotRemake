# Static rules of the lobby (chapter masks, Finalize choice, ping bars, refuse texts); moved out of net_session.gd in M10 P4, NetSession keeps forwarding statics with the same names.
extends RefCounted

static func reason_text(reason: String) -> String:   # exe texts where they exist (16/556, 16/553, 16/582, 16/394), the rest is ours (INFERRED)
	match reason:
		"disbanded": return "The team has been disbanded."
		"lost": return "The connection to your opponent has been lost. This game will not count towards your ranking."   # 16/549 (no code reference found: the closest exe text for a Survival connection loss, INFERRED use)
		"kicked": return "You have been kicked off the team."
		"unreachable": return "Unable to join the team."
		"full": return "The team is full."
		"started": return "The game has already started."
		"closed": return "The team is closed to new members."
		"version": return "The game versions do not match."
		"server": return "Unable to reach the matchmaking server."   # ours (internet play, NET_SERVER.md; INFERRED text)
		"nocode": return "No team has this code."                      # ours
		"relay": return "Unable to connect to the team."               # ours: hole punch and relay both failed
	return "Network error."

# Unlocked-chapter mask of a save: Normal chapters in the low 32 bits, Hard in the high 32 (the exe's member record +0x10).
static func unlocked_mask(save: SaveData) -> int:
	var m := 0
	for hard in [false, true]:
		if hard and not save.hard_unlocked():
			continue
		for c in LevelRegistry.open_numbers(save, hard):
			m |= 1 << ((c - 1) + (32 if hard else 0))
	return m

static func mask_open(mask: int, chapter: int, hard: bool) -> bool:
	return (mask >> ((chapter - 1) + (32 if hard else 0))) & 1 == 1

# The exe's Finalize loop (0x8240b700, HARD_MODE.md RE 6): [chapter, hard] for the team mask and the host's choice.
# Hard descends through the Hard chapters; when "Hard is open" (Hard ch 1) is closed it falls to Normal from chapter 6 down.
static func finalize_choice(team: int, chapter: int, hard: bool) -> Array:
	var c := maxi(chapter, 1)
	while c >= 1:
		if c == 1:
			if not hard or mask_open(team, 1, true):
				return [1, hard]
			hard = false
			c = 6
			continue
		if mask_open(team, c, hard):
			return [c, hard]
		c -= 1
	return [1, false]

static func ping_bars(ping_ms: int) -> int:   # 5 - min(ping / 60 ms, 5) (card draw 0x824008a8)
	return 5 - mini(ping_ms / 60, 5)

static func unlocked_chapters(hard := false) -> Array:   # chapter numbers this save has open on that difficulty
	return LevelRegistry.open_numbers(SaveData.current(), hard and SaveData.current().hard_unlocked())
