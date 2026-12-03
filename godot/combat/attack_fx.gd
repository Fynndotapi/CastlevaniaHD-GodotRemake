# Effects a player's attack spawns (M5/34 "VIS gaps"). Same calls as HitSpark.spawn / FxSprite.spawn / FxSprite.spawn_from / FxBlob.spawn, plus a tag
# (INFERRED, ours: the exe's online layout is M5/30) that tells NetVisuals "this effect belongs to a player's attack, show it on the other consoles".
# Effects of enemies stay untagged (they are the host's own business). Offline the tag is one meta entry.
class_name AttackFx extends RefCounted
const META := "net_fx"

static func tag(n: Node) -> Node:
	if n != null:
		n.set_meta(META, true)
	return n

static func hit_spark(parent: Node, pos: Vector2, flags := 0) -> HitSpark:
	return tag(HitSpark.spawn(parent, pos, flags)) as HitSpark

static func fx_sprite(parent: Node, anim: int, at: Vector2, loop := false) -> FxSprite:
	return tag(FxSprite.spawn(parent, anim, at, loop)) as FxSprite

static func fx_sprite_from(parent: Node, frames: SpriteFrames, mat: Material, anim: int, at: Vector2, loop := false, start_s := 0.0) -> FxSprite:
	return tag(FxSprite.spawn_from(parent, frames, mat, anim, at, loop, start_s)) as FxSprite

static func blob(parent: Node, at: Vector2, drift: Vector2, damping: Vector2, col: Color, fade_start: float, start_alpha := FxBlob.ALPHA) -> FxBlob:
	return tag(FxBlob.spawn(parent, at, drift, damping, col, fade_start, start_alpha)) as FxBlob
