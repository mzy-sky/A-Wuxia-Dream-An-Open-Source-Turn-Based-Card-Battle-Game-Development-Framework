extends RefCounted

## Deterministic, generic test content. Not for redistribution as game content.


static func build() -> Dictionary:
	return {
		"id": "framework_tests",
		"rules": {"draw_per_turn": 5, "hand_limit": 10, "max_energy": 3, "max_log": 40},
		"cards": {
			"strike": {"name": "Strike", "type": "attack", "cost": 1, "effects": [{"op": "damage", "value": 6}]},
			"guard": {"name": "Guard", "type": "skill", "cost": 1, "effects": [{"op": "block", "value": 5}]},
			"poison_dart": {"name": "Poison Dart", "type": "attack", "cost": 1, "effects": [{"op": "damage", "value": 2}, {"op": "apply_status", "status": "poison", "value": 3}]},
			"venom_bolt": {"name": "Venom Bolt", "type": "skill", "cost": 0, "effects": [{"op": "apply_status", "status": "poison", "value": 3}]},
			"weak_shard": {"name": "Weak Shard", "type": "skill", "cost": 0, "effects": [{"op": "apply_status", "status": "weak", "value": 2}]},
			"vuln_mark": {"name": "Vulnerable Mark", "type": "skill", "cost": 0, "effects": [{"op": "apply_status", "status": "vulnerable", "value": 1}]},
			"flex": {"name": "Flex", "type": "skill", "cost": 0, "effects": [{"op": "apply_status", "status": "strength", "value": 2, "target": "self"}, {"op": "damage", "value": 4}]},
			"heavy": {"name": "Heavy Blow", "type": "attack", "cost": 2, "effects": [{"op": "damage", "value": 4, "hits": 2}]},
			"piercer": {"name": "Piercer", "type": "attack", "cost": 1, "effects": [{"op": "damage", "value": 5, "ignore_block": true}]},
			"bandage": {"name": "Bandage", "type": "skill", "cost": 0, "effects": [{"op": "heal", "value": 5}]},
			"purify": {"name": "Purify", "type": "skill", "cost": 0, "exhaust": true, "effects": [{"op": "cleanse"}]},
			"insight": {"name": "Insight", "type": "skill", "cost": 1, "effects": [{"op": "draw", "value": 2}]},
			"surge": {"name": "Surge", "type": "skill", "cost": 0, "effects": [{"op": "gain_energy", "value": 1}]},
			"summon": {"name": "Summon Blade", "type": "skill", "cost": 0, "effects": [{"op": "add_card", "card_id": "strike", "destination": "hand"}]},
			"finisher": {"name": "Finisher", "type": "attack", "cost": 1, "play_conditions": [{"check": "status_at_least", "side": "target", "status": "poison", "value": 1}], "effects": [{"op": "damage", "value": 10}]},
			"execute": {"name": "Execute", "type": "attack", "cost": 0, "effects": [{"op": "damage", "value": 4}, {"op": "damage", "value": 6, "when": [{"check": "status_at_least", "side": "target", "status": "poison", "value": 1}]}]},
			"combo_draw": {"name": "Combo Draw", "type": "skill", "cost": 0, "effects": [{"op": "draw", "value": 1}, {"op": "draw", "value": 1, "when": [{"check": "cards_played_at_least", "value": 2}]}]},
			"follow_up": {"name": "Follow Up", "type": "attack", "cost": 1, "effects": [{"op": "damage", "value": 10, "when": [{"check": "tag_played_at_least", "tag": "attack", "value": 2}]}]},
			"self_bleed": {"name": "Self Bleed", "type": "skill", "cost": 0, "effects": [{"op": "lose_hp", "value": 5, "target": "self"}]},
			"regen_ward": {"name": "Regen Ward", "type": "skill", "cost": 0, "effects": [{"op": "apply_status", "status": "regen", "value": 2, "target": "self"}]},
			"stun_card": {"name": "Stun Strike", "type": "attack", "cost": 1, "effects": [{"op": "damage", "value": 1}, {"op": "apply_status", "status": "stun", "value": 1}]},
			"self_debuff": {"name": "Self Debuff", "type": "skill", "cost": 0, "effects": [{"op": "apply_status", "status": "weak", "value": 1, "target": "self"}, {"op": "apply_status", "status": "vulnerable", "value": 1, "target": "self"}]},
		},
		"enemies": {
			"sparring": {"name": "Sparring Dummy", "max_hp": 100, "intents": {"idle": {"name": "Idle", "description": "Does nothing.", "effects": []}}, "pattern": ["idle"], "specials": []},
			"poker": {"name": "Poker", "max_hp": 60, "intents": {"poke": {"name": "Poke", "description": "Deal 5 damage.", "effects": [{"op": "damage", "value": 5}]}}, "pattern": ["poke"], "specials": []},
			"stony": {"name": "Stony", "max_hp": 30, "intents": {"shell": {"name": "Shell", "description": "Gain 6 Block.", "effects": [{"op": "block", "value": 6}]}}, "pattern": ["shell"], "specials": []},
			"switcher": {"name": "Switcher", "max_hp": 30, "intents": {"a": {"name": "A", "description": "Deal 2 damage.", "effects": [{"op": "damage", "value": 2}]}, "b": {"name": "B", "description": "Gain 3 Block.", "effects": [{"op": "block", "value": 3}]}}, "pattern": ["a", "b"], "specials": []},
			"conditional": {"name": "Conditional", "max_hp": 20, "intents": {"poke": {"name": "Poke", "description": "Deal 3 damage.", "effects": [{"op": "damage", "value": 3}]}, "rage": {"name": "Rage", "description": "Deal 10 damage.", "effects": [{"op": "damage", "value": 10}]}, "shell": {"name": "Shell", "description": "Gain 6 Block.", "effects": [{"op": "block", "value": 6}]}}, "pattern": ["poke"], "specials": [{"intent": "rage", "when": [{"check": "hp_below_percent", "side": "self", "percent": 50}]}, {"intent": "shell", "when": [{"check": "has_block", "side": "target", "value": 5}]}]},
		},
	}


static func content() -> CardBattleContent:
	return CardBattleContent.from_dict(build())


static func start(engine: CardBattleEngine, deck: Array, enemy_id: String = "sparring", seed_value: int = 7, rules: Dictionary = {}) -> CardBattleResult:
	return engine.start_battle({
		"seed": seed_value,
		"enemy_id": enemy_id,
		"player": {"name": "Tester", "max_hp": 60, "start_deck": deck},
		"rules": rules,
	})
