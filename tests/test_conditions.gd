extends RefCounted


func _state() -> Dictionary:
	return {
		"round": 3,
		"actors": [
			{"hp": 20, "max_hp": 100, "block": 7, "cards_played_this_turn": 2, "tags_played_this_turn": {"attack": 2, "skill": 1}, "statuses": {"poison": 3, "weak": 0, "vulnerable": 0, "strength": 0, "regen": 0, "stun": 0}},
			{"hp": 40, "max_hp": 50, "block": 0, "cards_played_this_turn": 0, "tags_played_this_turn": {}, "statuses": {"poison": 0, "weak": 0, "vulnerable": 0, "strength": 2, "regen": 0, "stun": 0}},
		],
	}


func run(t) -> void:
	t.section("conditions: context and side resolution")
	var state: Dictionary = _state()
	t.eq(CardBattleConditions.resolve_side("self", 0, 1), 0, "self = actor")
	t.eq(CardBattleConditions.resolve_side("enemy", 0, 1), 1, "enemy = opponent")
	t.eq(CardBattleConditions.resolve_side("target", 0, 1), 1, "target uses resolved target")
	t.eq(CardBattleConditions.resolve_side("target", 0, -1), 1, "missing target falls back to opponent")
	t.eq(CardBattleConditions.resolve_side("opponent", 1, 0), 0, "opponent from enemy is player")
	t.eq(CardBattleConditions.resolve_side(2, 0, 1), 1, "integer side 2 clamps to 1")

	t.section("conditions: numeric and status checks")
	t.check(CardBattleConditions.evaluate(null, state, 0, 1), "null = always true")
	t.check(CardBattleConditions.evaluate({"check": "always"}, state, 0, 1), "always true")
	t.check(CardBattleConditions.evaluate({"check": "cards_played_at_least", "value": 2}, state, 0, 1), "cards_played_at_least 2")
	t.check(not CardBattleConditions.evaluate({"check": "cards_played_at_least", "value": 3}, state, 0, 1), "cards_played_at_least 3 false")
	t.check(CardBattleConditions.evaluate({"check": "cards_played_equals", "value": 2}, state, 0, 1), "cards_played_equals")
	t.check(CardBattleConditions.evaluate({"check": "tag_played_at_least", "tag": "attack", "value": 2}, state, 0, 1), "tag_played_at_least")
	t.check(CardBattleConditions.evaluate({"check": "tag_played_equals", "tag": "skill", "value": 1}, state, 0, 1), "tag_played_equals")
	t.check(not CardBattleConditions.evaluate({"check": "tag_played_at_least", "tag": "magic", "value": 1}, state, 0, 1), "missing tag = 0")
	t.check(CardBattleConditions.evaluate({"check": "status_at_least", "side": "self", "status": "poison", "value": 3}, state, 0, 1), "status on self")
	t.check(CardBattleConditions.evaluate({"check": "status_at_least", "side": "target", "status": "strength", "value": 2}, state, 0, 1), "status on target")
	t.check(not CardBattleConditions.evaluate({"check": "status_at_least", "side": "target", "status": "poison", "value": 1}, state, 0, 1), "absent status false")
	t.check(CardBattleConditions.evaluate({"check": "hp_below_percent", "side": "self", "percent": 20}, state, 0, 1), "hp 20/100 <= 20%")
	t.check(not CardBattleConditions.evaluate({"check": "hp_below_percent", "side": "self", "percent": 19}, state, 0, 1), "hp 20/100 > 19%")
	t.check(CardBattleConditions.evaluate({"check": "hp_below_percent", "side": "target", "percent": 80}, state, 0, 1), "target hp 40/50 <= 80%")
	t.check(CardBattleConditions.evaluate({"check": "has_block", "side": "self", "value": 7}, state, 0, 1), "has_block self")
	t.check(not CardBattleConditions.evaluate({"check": "has_block", "side": "target", "value": 1}, state, 0, 1), "target has no block")
	t.check(CardBattleConditions.evaluate({"check": "turn_at_least", "value": 3}, state, 0, 1), "turn_at_least 3")
	t.check(not CardBattleConditions.evaluate({"check": "turn_at_least", "value": 4}, state, 0, 1), "turn_at_least 4 false")
	t.check(CardBattleConditions.evaluate({"check": "turn_modulo", "value": 3, "remainder": 0}, state, 0, 1), "turn_modulo 3 == 0")

	t.section("conditions: composition and negation")
	t.check(CardBattleConditions.evaluate([{"check": "turn_at_least", "value": 2}, {"check": "has_block", "side": "self", "value": 1}], state, 0, 1), "array is AND (true)")
	t.check(not CardBattleConditions.evaluate([{"check": "turn_at_least", "value": 2}, {"check": "has_block", "side": "self", "value": 99}], state, 0, 1), "array is AND (false)")
	t.check(CardBattleConditions.evaluate({"check": "always", "negate": true}, state, 0, 1) == false, "negate flips true to false")
	t.check(CardBattleConditions.evaluate({"check": "turn_at_least", "value": 999, "negate": true}, state, 0, 1), "negate flips false to true")
	t.check(not CardBattleConditions.evaluate("bogus", state, 0, 1), "non-dictionary conditions reject")
	t.check(not CardBattleConditions.evaluate({"check": "does_not_exist"}, state, 0, 1), "unknown check is false")
