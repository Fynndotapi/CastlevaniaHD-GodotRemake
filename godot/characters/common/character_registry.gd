## The one place a playable character is registered: char_id -> its CharacterKit (ARCHITECTURE.md "How to add a character").
class_name CharacterRegistry extends RefCounted

const SOMA := 1
const ALUCARD := 2
const JONATHAN := 3
const CHARLOTTE := 7
const YOKO := 8
const MARIA := 9
const SHANOA := 6
const JULIUS := 4
const RICHTER := 5
const SIMON := 10
const FUMA := 11
const KITS := {
	SOMA: preload("res://characters/soma/soma_kit.gd"),
	ALUCARD: preload("res://characters/alucard/alucard_kit.gd"),
	JONATHAN: preload("res://characters/jonathan/jonathan_kit.gd"),
	CHARLOTTE: preload("res://characters/charlotte/charlotte_kit.gd"),
	YOKO: preload("res://characters/yoko/yoko_kit.gd"),
	MARIA: preload("res://characters/maria/maria_kit.gd"),
	SHANOA: preload("res://characters/shanoa/shanoa_kit.gd"),
	JULIUS: preload("res://characters/julius/julius_kit.gd"),
	RICHTER: preload("res://characters/richter/richter_kit.gd"),
	SIMON: preload("res://characters/simon/simon_kit.gd"),
	FUMA: preload("res://characters/fuma/fuma_kit.gd"),
}

## The character has a kit (can be played).
static func has(char_id: int) -> bool:
	return KITS.has(char_id)

## A new kit of the character; an unregistered id gets Soma's.
static func kit(char_id: int) -> CharacterKit:
	var script: GDScript = KITS.get(char_id, KITS[SOMA])
	return script.new()
