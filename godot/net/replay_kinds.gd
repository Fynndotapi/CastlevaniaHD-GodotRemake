# The kinds of the attack replay records (net/attack_replay.gd). A leaf class on purpose: the attack classes name these constants, and AttackReplay itself names them back by type
# (CharacterAttack <-> AttackReplay would be a parse cycle if the enums lived in AttackReplay).
class_name ReplayKinds extends RefCounted
enum Cast { SLASH, THROWN, TOMAHAWK, NUNCHAKU, GUN_SHOT, ROCKET, BURST, NEBULA }   # CAST record subtypes (the record's kind)
enum Cut { SWING = 1 }                                       # CUT record kinds: the owner's console ended the swing early
