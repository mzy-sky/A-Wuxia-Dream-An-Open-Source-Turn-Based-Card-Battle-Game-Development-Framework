extends RefCounted

const Fixture = preload("res://tests/fixture.gd")


func _state_for(enemy_id: String) -> Dictionary:
	var engine := CardBattleEngine.new(Fixture.content())
	Fixture.start(engine, ["strike"], enemy_id, 3)
	return engine.get_state()


func run(t) -> void:
	t.section("director: initial intent and pattern cycle")
	var content: CardBattleContent = Fixture.content()
	var enemy: Dictionary = content.enemies["switcher"]
	var state: Dictionary = _state_for("switcher")
	var intent: Dictionary = CardBattleDirector.choose_initial(enemy, state)
	t.eq(intent["id"], "a", "initial intent is pattern[0]")
	t.eq(state["enemy_pattern_index"], 0, "cursor moves to 0")
	intent = CardBattleDirector.choose_next(enemy, state)
	t.eq(intent["id"], "b", "next intent is pattern[1]")
	t.eq(state["enemy_pattern_index"], 1, "cursor 1")
	intent = CardBattleDirector.choose_next(enemy, state)
	t.eq(intent["id"], "a", "pattern wraps")
	t.eq(state["enemy_pattern_index"], 0, "cursor wraps to 0")
	t.eq(CardBattleDirector.build_intent("missing", enemy, state), {}, "unknown intent yields empty")

	t.section("director: intent snapshot is a copy")
	intent = CardBattleDirector.build_intent("a", enemy, state)
	t.eq(intent["name"], "A", "intent name")
	t.eq(intent["damage_estimate"], 2, "damage estimate")
	intent["effects"][0]["value"] = 999
	t.eq(enemy["intents"]["a"]["effects"][0]["value"], 2, "mutating snapshot does not mutate content")

	t.section("director: specials priority and no repeats")
	var cond_enemy: Dictionary = content.enemies["conditional"]
	state = _state_for("conditional")
	state["actors"][1]["hp"] = 10
	state["enemy_last_intent_id"] = ""
	state["enemy_pattern_index"] = 0
	intent = CardBattleDirector.choose_next(cond_enemy, state)
	t.eq(intent["id"], "rage", "low-HP special overrides pattern")
	state["enemy_last_intent_id"] = "rage"
	intent = CardBattleDirector.choose_next(cond_enemy, state)
	t.eq(intent["id"], "poke", "same special cannot be chosen twice in a row")
	state["enemy_last_intent_id"] = "poke"
	intent = CardBattleDirector.choose_next(cond_enemy, state)
	t.eq(intent["id"], "rage", "special is eligible again after a pattern intent")
	state["actors"][1]["hp"] = 20
	state["actors"][0]["block"] = 5
	state["enemy_last_intent_id"] = ""
	intent = CardBattleDirector.choose_next(cond_enemy, state)
	t.eq(intent["id"], "shell", "block-threshold special fires")

	t.section("director: damage estimates")
	state = _state_for("switcher")
	var base_intent: Dictionary = {"effects": [{"op": "damage", "value": 10}]}
	t.eq(CardBattleDirector.estimate_damage(base_intent, state, 1), 10, "plain 10")
	state["actors"][1]["statuses"]["strength"] = 2
	t.eq(CardBattleDirector.estimate_damage(base_intent, state, 1), 12, "strength adds per hit")
	state["actors"][1]["statuses"]["weak"] = 1
	t.eq(CardBattleDirector.estimate_damage(base_intent, state, 1), 9, "weak: floor(12 * 0.75)")
	state["actors"][0]["statuses"]["vulnerable"] = 1
	t.eq(CardBattleDirector.estimate_damage(base_intent, state, 1), 13, "vulnerable: floor(9 * 1.5)")
	var multi: Dictionary = {"effects": [{"op": "damage", "value": 4, "hits": 2}, {"op": "block", "value": 99}]}
	state = _state_for("switcher")
	t.eq(CardBattleDirector.estimate_damage(multi, state, 1), 8, "hits multiply estimate; non-damage ignored")
