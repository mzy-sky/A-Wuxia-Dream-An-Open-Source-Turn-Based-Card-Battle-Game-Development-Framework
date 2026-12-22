extends RefCounted

## Small, generic demo content (not shipped by the framework as game content).
## It exercises conditionals, multi-hit attacks, statuses, exhaust, played
## conditions, enemy patterns and enemy specials.


static func build() -> Dictionary:
	return {
		"id": "demo_duel",
		"rules": {"draw_per_turn": 5, "hand_limit": 10, "max_energy": 3, "max_log": 60},
		"cards": {
			"strike": {
				"name": "Strike", "type": "attack", "cost": 1,
				"description": "Deal 6 damage.",
				"effects": [{"op": "damage", "value": 6}],
			},
			"guard": {
				"name": "Guard", "type": "skill", "cost": 1,
				"description": "Gain 6 Block.",
				"effects": [{"op": "block", "value": 6}],
			},
			"venom_cut": {
				"name": "Venom Cut", "type": "attack", "cost": 1,
				"description": "Deal 3 damage and apply 3 Poison.",
				"effects": [
					{"op": "damage", "value": 3},
					{"op": "apply_status", "status": "poison", "value": 3},
				],
			},
			"insight": {
				"name": "Insight", "type": "skill", "cost": 1,
				"description": "Draw 1 card. If you played 2 cards this turn, draw 1 more.",
				"effects": [
					{"op": "draw", "value": 1},
					{"op": "draw", "value": 1, "when": [{"check": "cards_played_at_least", "value": 2}]},
				],
			},
			"cleave": {
				"name": "Cleave", "type": "attack", "cost": 2,
				"description": "Deal 4 damage twice.",
				"effects": [{"op": "damage", "value": 4, "hits": 2}],
			},
			"finisher": {
				"name": "Finisher", "type": "attack", "cost": 1,
				"description": "Play only if the enemy is Poisoned. Deal 10 damage.",
				"play_conditions": [{"check": "status_at_least", "side": "target", "status": "poison", "value": 1}],
				"effects": [{"op": "damage", "value": 10}],
			},
			"purify": {
				"name": "Purify", "type": "skill", "cost": 1,
				"description": "Remove Weak, Vulnerable and Poison from yourself. Exhaust.",
				"exhaust": true,
				"effects": [{"op": "cleanse"}],
			},
			"second_wind": {
				"name": "Second Wind", "type": "skill", "cost": 1,
				"description": "Heal 4 HP and gain 1 Energy. Exhaust.",
				"exhaust": true,
				"effects": [{"op": "heal", "value": 4}, {"op": "gain_energy", "value": 1}],
			},
			"kindle": {
				"name": "Kindle", "type": "skill", "cost": 1,
				"description": "Apply 2 Weak and 1 Vulnerable.",
				"effects": [
					{"op": "apply_status", "status": "weak", "value": 2},
					{"op": "apply_status", "status": "vulnerable", "value": 1},
				],
			},
			"ember": {
				"name": "Ember", "type": "attack", "cost": 0,
				"description": "Deal 2 damage. Exhaust.",
				"exhaust": true,
				"effects": [{"op": "damage", "value": 2}],
			},
		},
		"enemies": {
			"cinder_golem": {
				"name": "Cinder Golem", "max_hp": 34,
				"description": "A slow but sturdy training opponent.",
				"intents": {
					"smash": {"name": "Smash", "description": "Deal 5 damage.", "effects": [{"op": "damage", "value": 5}]},
					"shell": {"name": "Stone Shell", "description": "Gain 5 Block and 1 Strength.", "effects": [{"op": "block", "value": 5}, {"op": "apply_status", "status": "strength", "value": 1}]},
					"sweep": {"name": "Sweep", "description": "Deal 3 damage twice.", "effects": [{"op": "damage", "value": 3, "hits": 2}]},
					"cinder_wall": {"name": "Cinder Wall", "description": "Gain 8 Block.", "effects": [{"op": "block", "value": 8}]},
					"inferno": {"name": "Inferno", "description": "Deal 8 damage and apply 1 Vulnerable.", "effects": [{"op": "damage", "value": 8}, {"op": "apply_status", "status": "vulnerable", "value": 1}]},
				},
				"pattern": ["smash", "shell", "sweep"],
				"specials": [
					{"intent": "inferno", "when": [{"check": "hp_below_percent", "side": "self", "percent": 50}]},
					{"intent": "cinder_wall", "when": [{"check": "has_block", "side": "target", "value": 8}]},
				],
			},
			"mossling": {
				"name": "Mossling", "max_hp": 18,
				"intents": {
					"nibble": {"name": "Nibble", "description": "Deal 2 damage twice.", "effects": [{"op": "damage", "value": 2, "hits": 2}]},
					"spores": {"name": "Spores", "description": "Apply 2 Weak.", "effects": [{"op": "apply_status", "status": "weak", "value": 2}]},
					"roll": {"name": "Roll", "description": "Deal 4 damage.", "effects": [{"op": "damage", "value": 4}]},
				},
				"pattern": ["nibble", "roll", "spores"],
				"specials": [],
			},
		},
	}


static func start_config(seed_value: int = 20260101) -> Dictionary:
	return {
		"seed": seed_value,
		"enemy_id": "cinder_golem",
		"player": {
			"name": "Duelist",
			"max_hp": 48,
			"start_deck": [
				"strike", "strike", "strike", "strike",
				"guard", "guard", "guard",
				"venom_cut", "venom_cut", "finisher",
				"insight", "cleave", "purify", "second_wind", "kindle", "ember",
			],
		},
	}
