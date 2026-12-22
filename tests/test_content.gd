extends RefCounted

const Fixture = preload("res://tests/fixture.gd")


func run(t) -> void:
	t.section("content: valid fixture")
	var content: CardBattleContent = Fixture.content()
	t.eq(content.validate(), [], "fixture validates cleanly")
	t.check(content.is_valid(), "is_valid() true")
	t.eq(content.cards.size(), 22, "fixture card count")
	t.eq(content.enemies.size(), 5, "fixture enemy count")
	t.eq(content.get_card("strike").get("name"), "Strike", "get_card returns definition")
	t.eq(content.get_card("nope"), {}, "unknown card returns empty")
	t.eq(content.get_enemy("sparring").get("max_hp"), 100, "enemy max_hp normalized")

	t.section("content: normalization")
	var raw: Dictionary = {
		"cards": {"z": {"cost": 0, "effects": []}},
		"enemies": {"e": {"hp": 9, "intents": {"i": {"effects": []}}, "pattern": ["i"]}},
	}
	var normalized: CardBattleContent = CardBattleContent.from_dict(raw)
	t.eq(normalized.validate(), [], "minimal normalized content is valid")
	t.eq(normalized.cards["z"]["name"], "z", "card name defaults to id")
	t.eq(normalized.cards["z"]["type"], "", "card type defaults to empty")
	t.eq(normalized.cards["z"]["exhaust"], false, "exhaust defaults false")
	t.eq(normalized.enemies["e"]["name"], "e", "enemy name defaults to id")
	t.eq(normalized.rules["draw_per_turn"], 5, "default draw_per_turn")
	t.eq(normalized.rules["hand_limit"], 10, "default hand_limit")
	t.eq(normalized.rules["max_energy"], 3, "default max_energy")

	t.section("content: copy safety")
	var copy: Dictionary = content.get_card("strike")
	copy["cost"] = 999
	t.eq(content.cards["strike"]["cost"], 1, "get_card returns a deep copy")

	t.section("content: validation catches errors")
	var bad: Dictionary = Fixture.build()
	bad["cards"]["strike"]["effects"][0]["op"] = "teleport"
	var errs: Array = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0 and str(errs[0]).find("supported") >= 0, "unknown effect op rejected")

	bad = Fixture.build()
	bad["cards"]["finisher"]["play_conditions"] = [{"check": "moon_phase", "value": 1}]
	errs = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0, "unknown condition rejected")

	bad = Fixture.build()
	bad["cards"]["poison_dart"]["effects"][1]["status"] = "frostbite"
	errs = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0, "unknown status rejected")

	bad = Fixture.build()
	bad["enemies"]["sparring"]["pattern"] = ["ghost"]
	errs = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0 and str(errs[0]).find("unknown intent") >= 0, "bad pattern intent rejected")

	bad = Fixture.build()
	bad["enemies"]["sparring"]["specials"] = [{"intent": "idle", "when": [{"check": "hp_below_percent", "percent": 300}]}]
	errs = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0, "out-of-range percentage rejected")

	bad = Fixture.build()
	bad["cards"]["summon"]["effects"][0]["card_id"] = "missing_card"
	errs = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0 and str(errs[0]).find("unknown card") >= 0, "add_card reference checked")

	bad = Fixture.build()
	bad["rules"]["hand_limit"] = 0
	errs = CardBattleContent.from_dict(bad).validate()
	t.check(errs.size() > 0, "invalid hand_limit rejected")

	t.section("content: supported conditions coverage")
	for check in ["always", "cards_played_at_least", "cards_played_equals", "tag_played_at_least", "tag_played_equals", "status_at_least", "hp_below_percent", "has_block", "turn_at_least", "turn_modulo"]:
		t.check(CardBattleConditions.SUPPORTED_CHECKS.has(check), "condition listed: " + check)
