# ---- enemy zones. Pool created up front; a removed enemy waits frand(3,5) s then is reset at a new random spot; counter starts at pool,
# +1 per respawn, stops at spawnLimit (0 = unlimited) (docs/STAGES.md zones, ENEMY_AI.md). Zones always active here (gap: activation rule).
extends RefCounted
var z: Dictionary
var members: Array = []
var waits: Dictionary = {}
var spots: Dictionary = {}        # member -> respawn spot picked at its removal (`_zone_respawn_spot`)
var spawned := 0
var driver: Node = null           # exe zone class with its own wake / respawn rules (MedusaZone): the generic respawn below skips it
