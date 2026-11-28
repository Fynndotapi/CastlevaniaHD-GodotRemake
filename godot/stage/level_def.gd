# One entry of the lobby's level list (Select a Chapter). Resources live in res://stage/levels/*.tres and are read by LevelRegistry
# (stage/level_registry.gd); the lobby, the stage loader and the result records all go through the registry, nothing is hardcoded there.
class_name LevelDef extends Resource
enum Unlock { CHAIN, ALWAYS }   # CHAIN = chapter 1 always, the next once the previous is cleared on the same difficulty (SaveData.chapter_open); ALWAYS = always listed
@export var number := 1                 # list number shown as "Chapter N"; 1..SaveData.CHAPTERS are chapters with save records
@export var title := ""
@export var stage_id := ""              # stage the port runs ("00_00" = assets/stage00, others assets/stage<id>; TestLevel.ID is built in code)
@export var unlock := Unlock.CHAIN
@export var records := true             # High Score / Best Time rows and clear flag (save records exist for chapters 1..SaveData.CHAPTERS only)
@export var hard_list := true           # also listed on the Hard list
@export_multiline var provenance := ""  # where title / stage id / order come from (CONFIRMED / INFERRED), moved here from the old lobby comments
