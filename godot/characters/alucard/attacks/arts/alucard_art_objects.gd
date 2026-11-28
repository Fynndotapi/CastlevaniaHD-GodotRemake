## Factory of Alucard's weapon art objects (rows 6..0x18, docs/attacks/art/weapon-art-alucard.md). Charge visuals (rows 8 / 10 / 22 / 24, the variant-1 push p5 = 1: ArtCharge), row 6 (AlucardSwordArt),
## row 7 (MoonRodArt), row 9 (DaybreakArt + its six unit classes), row 0x13 (HeavensSwordArt + HeavensSwordFlare). Row 17 (Dark Metamorphosis) and rows 16 / 21 (mode-2 swings)
## are handled by WeaponArts itself.
class_name AlucardArtObjects

const AGNI_ATTACK := 1   # p4 of the 0.7 s push of the charge rows: 1 = the attack object, 0 (with p5 1) = the charge visual

static func make(arts: WeaponArts, row: int, p4: int, p5: int) -> Node2D:
	var p := arts.player
	var atk := p.attack
	var cast: Vector2 = atk._cast_point()
	var point := Callable(atk, "_cast_point")
	var f: int = p.facing
	var attack_push := p4 == AGNI_ATTACK and p5 == 0
	var charge_push := p4 == 0 and p5 == 1
	var terrain: StageHit = atk.stage.hit if atk.stage != null else null
	var register := Callable(arts, "register")
	match row:
		6:
			var o := AlucardSwordArt.new()
			o.setup_art(f, point, cast)
			return o
		7:
			var o := MoonRodArt.new()
			o.setup_art(f, point, cast)
			o.terrain = terrain
			return o
		9:
			var o := DaybreakArt.new()
			o.setup_art(f, point, cast, (randi() % 13) if p4 < 0 else p4, register, Callable(p, "get_position"))
			o.terrain = terrain
			return o
		0x13:
			var o := HeavensSwordArt.new()
			o.setup_art(f, point, cast, terrain, Callable(arts, "register"))
			o.set_meta("rehit_fast", HeavensSwordArt.REHIT)   # the blades set re-hit +0x114 = 0.01 s at their launch (state 5)
			return o
		8:
			if charge_push:
				var o := ArtCharge.new()
				o.setup_art(f, point, cast, ArtCharge.AGNI, register)
				return o
			if attack_push:
				var o := AgniFlameArt.new()
				o.setup_art(f, point, cast)
				return o
		10:
			if charge_push:
				var o := ArtCharge.new()
				o.setup_art(f, point, cast, ArtCharge.INDRA, register)
				return o
			if attack_push:
				var o := IndraHammerArt.new()
				o.setup_art(f, point, cast, p)
				return o
		11, 23:
			var o := FistFlurryArt.new()
			o.setup_art(f, point, cast, row == 23, WeaponArts.art_rehit_of(row))   # WA-AL11c
			return o
		12:
			var o := TulkasFireballArt.new()
			o.setup_art(f, point, cast)
			o.terrain = terrain
			return o
		13:
			var o := GreatSwordWaveArt.new()
			o.setup_art(f, point, cast, atk.weapon_row)
			return o
		15:
			var o := ShotelArt.new()
			o.setup_art(f, point, cast)
			o.terrain = terrain
			return o
		0x12:
			var o := MasamuneArt.new()
			o.setup_art(f, point, cast)
			return o
		20:
			var o := HolySwordArt.new()
			o.setup_art(f, point, cast)
			return o
		22:
			if charge_push:
				var o := ArtCharge.new()
				o.setup_art(f, point, cast, ArtCharge.RAHAB, register)
				return o
			if attack_push:
				var o := RahabArt.new()
				o.setup_art(f, point, cast, Callable(arts, "register"))
				return o
		24:
			if charge_push:
				var o := ArtCharge.new()
				o.setup_art(f, point, cast, ArtCharge.LAEVATAIN, register)
				return o
			if attack_push:
				var o := LaevatainArt.new()
				o.setup_art(f, point, cast, Callable(arts, "register"))
				return o
	return null
