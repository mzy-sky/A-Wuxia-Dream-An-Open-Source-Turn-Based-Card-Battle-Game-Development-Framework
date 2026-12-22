class_name CardBattleContent
extends RefCounted

## A validated, normalized, immutable-by-convention content pack.
##
## Build one with [method from_dict], call [method validate], then pass it to
## CardBattleEngine. Content is separated from rules: no game data is bundled
## with the framework itself. See docs/CONTENT_SCHEMA.md for the full schema.

const SCHEMA_VERSION: int = 1
const DEFAULT_RULES: Dictionary = {
	"draw_per_turn": 5,
	"hand_limit": 10,
	"max_energy": 3,
	"max_log": 40,
}
const EFFECT_OPS: Array = [
	"damage", "block", "heal", "apply_status", "draw",
	"gain_energy", "cleanse", "lose_hp", "add_card",
]
const TARGET_TOKENS: Array = ["self", "enemy", "opponent", "target"]
const ADD_CARD_DESTINATIONS: Array = ["hand", "draw_top", "discard"]

var content_id: String = ""
var cards: Dictionary = {}
var enemies: Dictionary = {}
var rules: Dictionary = DEFAULT_RULES.duplicate(true)


## Builds a content pack. Invalid shapes are preserved for [method validate]
## to report instead of being silently discarded.
static func from_dict(raw: Dictionary) -> CardBattleContent:
	var out := CardBattleContent.new()
	out._load(raw)
	return out


func _load(raw: Dictionary) -> void:
	content_id = str(raw.get("id", raw.get("content_id", "")))
	cards = {}
	var raw_cards: Variant = raw.get("cards", {})
	if raw_cards is Dictionary:
		for raw_id in (raw_cards as Dictionary).keys():
			var raw_card: Variant = (raw_cards as Dictionary)[raw_id]
			if raw_card is Dictionary:
				cards[str(raw_id)] = _normalize_card(str(raw_id), raw_card as Dictionary)
	enemies = {}
	var raw_enemies: Variant = raw.get("enemies", {})
	if raw_enemies is Dictionary:
		for raw_id in (raw_enemies as Dictionary).keys():
			var raw_enemy: Variant = (raw_enemies as Dictionary)[raw_id]
			if raw_enemy is Dictionary:
				enemies[str(raw_id)] = _normalize_enemy(str(raw_id), raw_enemy as Dictionary)
	rules = DEFAULT_RULES.duplicate(true)
	var raw_rules: Variant = raw.get("rules", {})
	if raw_rules is Dictionary:
		for key in (raw_rules as Dictionary).keys():
			rules[str(key)] = (raw_rules as Dictionary)[key]


func _normalize_card(id: String, raw: Dictionary) -> Dictionary:
	var card: Dictionary = raw.duplicate(true)
	card["id"] = str(card.get("id", id))
	card["name"] = str(card.get("name", card["id"]))
	card["cost"] = card.get("cost", 0)
	card["type"] = str(card.get("type", ""))
	card["description"] = str(card.get("description", card.get("desc", "")))
	card["effects"] = card.get("effects", [])
	card["tags"] = card.get("tags", [])
	card["exhaust"] = bool(card.get("exhaust", false))
	card["play_conditions"] = card.get("play_conditions", [])
	return card


func _normalize_enemy(id: String, raw: Dictionary) -> Dictionary:
	var enemy: Dictionary = raw.duplicate(true)
	enemy["id"] = str(enemy.get("id", id))
	enemy["name"] = str(enemy.get("name", enemy["id"]))
	enemy["description"] = str(enemy.get("description", enemy.get("desc", "")))
	enemy["max_hp"] = enemy.get("max_hp", enemy.get("hp", 0))
	enemy["intents"] = enemy.get("intents", {})
	enemy["pattern"] = enemy.get("pattern", [])
	enemy["specials"] = enemy.get("specials", [])
	return enemy


func get_card(id: String) -> Dictionary:
	var card: Variant = cards.get(id, {})
	return (card as Dictionary).duplicate(true) if card is Dictionary else {}


func get_enemy(id: String) -> Dictionary:
	var enemy: Variant = enemies.get(id, {})
	return (enemy as Dictionary).duplicate(true) if enemy is Dictionary else {}


func is_valid() -> bool:
	return validate().is_empty()


## Returns a list of human-readable validation errors (empty means valid).
func validate() -> Array:
	var errors: Array = []
	if cards.is_empty():
		errors.append("content.cards must contain at least one card")
	if enemies.is_empty():
		errors.append("content.enemies must contain at least one enemy")
	_validate_rules(errors)

	for raw_id in cards.keys():
		var id: String = str(raw_id)
		var card: Variant = cards[raw_id]
		if not (card is Dictionary):
			errors.append("cards.%s must be an object" % id)
			continue
		var c: Dictionary = card as Dictionary
		if str(c.get("id", "")) != id:
			errors.append("cards.%s.id must equal its key" % id)
		if str(c.get("name", "")).strip_edges() == "":
			errors.append("cards.%s.name is required" % id)
		if not (c.get("cost") is int or c.get("cost") is float):
			errors.append("cards.%s.cost must be a number" % id)
		elif int(c.get("cost", 0)) < 0:
			errors.append("cards.%s.cost must be >= 0" % id)
		if not (c.get("effects") is Array):
			errors.append("cards.%s.effects must be an array" % id)
		else:
			for i in range((c.get("effects") as Array).size()):
				_validate_effect((c.get("effects") as Array)[i], "cards.%s.effects[%d]" % [id, i], errors)
		if not (c.get("tags") is Array):
			errors.append("cards.%s.tags must be an array" % id)
		else:
			for tag in (c.get("tags") as Array):
				if typeof(tag) != TYPE_STRING:
					errors.append("cards.%s.tags must contain strings only" % id)
					break
		_validate_conditions(c.get("play_conditions", []), "cards.%s.play_conditions" % id, errors)

	for raw_id in enemies.keys():
		var eid: String = str(raw_id)
		var enemy: Variant = enemies[raw_id]
		if not (enemy is Dictionary):
			errors.append("enemies.%s must be an object" % eid)
			continue
		var e: Dictionary = enemy as Dictionary
		if str(e.get("id", "")) != eid:
			errors.append("enemies.%s.id must equal its key" % eid)
		if str(e.get("name", "")).strip_edges() == "":
			errors.append("enemies.%s.name is required" % eid)
		if not (e.get("max_hp") is int or e.get("max_hp") is float):
			errors.append("enemies.%s.max_hp must be a number" % eid)
		elif int(e.get("max_hp", 0)) < 1:
			errors.append("enemies.%s.max_hp must be >= 1" % eid)
		if not (e.get("intents") is Dictionary) or (e.get("intents") as Dictionary).is_empty():
			errors.append("enemies.%s.intents must be a non-empty object" % eid)
		else:
			for iid in (e.get("intents") as Dictionary).keys():
				var intent: Variant = (e.get("intents") as Dictionary)[iid]
				if not (intent is Dictionary):
					errors.append("enemies.%s.intents.%s must be an object" % [eid, str(iid)])
					continue
				var it: Dictionary = intent as Dictionary
				if not (it.get("effects") is Array):
					errors.append("enemies.%s.intents.%s.effects must be an array" % [eid, str(iid)])
				else:
					for i in range((it.get("effects") as Array).size()):
						_validate_effect((it.get("effects") as Array)[i], "enemies.%s.intents.%s.effects[%d]" % [eid, str(iid), i], errors)
		var pattern: Variant = e.get("pattern", [])
		if not (pattern is Array) or (pattern as Array).is_empty():
			errors.append("enemies.%s.pattern must be a non-empty array" % eid)
		elif e.get("intents") is Dictionary:
			for pid in (pattern as Array):
				if not (e.get("intents") as Dictionary).has(str(pid)):
					errors.append("enemies.%s.pattern references unknown intent '%s'" % [eid, str(pid)])
		var specials: Variant = e.get("specials", [])
		if not (specials is Array):
			errors.append("enemies.%s.specials must be an array" % eid)
		else:
			for i in range((specials as Array).size()):
				var sp: Variant = (specials as Array)[i]
				var path: String = "enemies.%s.specials[%d]" % [eid, i]
				if not (sp is Dictionary):
					errors.append(path + " must be an object")
					continue
				var spd: Dictionary = sp as Dictionary
				var sid: String = str(spd.get("intent", ""))
				if not (e.get("intents") is Dictionary) or not (e.get("intents") as Dictionary).has(sid):
					errors.append(path + ".intent references an unknown intent")
				if not spd.has("when"):
					errors.append(path + ".when is required")
				else:
					_validate_conditions(spd.get("when"), path + ".when", errors)
	return errors


func _validate_rules(errors: Array) -> void:
	if not (rules.get("draw_per_turn") is int or rules.get("draw_per_turn") is float) or int(rules.get("draw_per_turn", 0)) < 0:
		errors.append("rules.draw_per_turn must be a non-negative integer")
	if not (rules.get("hand_limit") is int or rules.get("hand_limit") is float) or int(rules.get("hand_limit", 0)) < 1:
		errors.append("rules.hand_limit must be >= 1")
	if not (rules.get("max_energy") is int or rules.get("max_energy") is float) or int(rules.get("max_energy", 0)) < 0:
		errors.append("rules.max_energy must be a non-negative integer")
	if not (rules.get("max_log") is int or rules.get("max_log") is float) or int(rules.get("max_log", 0)) < 1:
		errors.append("rules.max_log must be >= 1")


func _validate_effect(raw: Variant, path: String, errors: Array) -> void:
	if not (raw is Dictionary):
		errors.append(path + " must be an object")
		return
	var ef: Dictionary = raw as Dictionary
	var op: String = str(ef.get("op", ""))
	if not EFFECT_OPS.has(op):
		errors.append(path + ".op is not a supported operation: " + op)
		return
	if ef.has("target") and not TARGET_TOKENS.has(str(ef.get("target"))):
		errors.append(path + ".target must be one of self/enemy/opponent/target")
	if ef.has("when"):
		_validate_conditions(ef.get("when"), path + ".when", errors)
	match op:
		"damage":
			_require_number(ef, "value", path, errors, 0)
			if ef.has("hits") and (not (ef.get("hits") is int or ef.get("hits") is float) or int(ef.get("hits", 1)) < 1):
				errors.append(path + ".hits must be >= 1")
		"block", "heal", "draw", "gain_energy", "lose_hp":
			_require_number(ef, "value", path, errors, 0)
		"apply_status":
			if not CardBattleStatuses.is_known(str(ef.get("status", ""))):
				errors.append(path + ".status must be a built-in status")
			if not (ef.get("value") is int or ef.get("value") is float):
				errors.append(path + ".value must be a number")
		"cleanse":
			if ef.has("statuses"):
				if not (ef.get("statuses") is Array):
					errors.append(path + ".statuses must be an array")
				else:
					for st in (ef.get("statuses") as Array):
						if not CardBattleStatuses.is_known(str(st)):
							errors.append(path + ".statuses contains an unknown status")
		"add_card":
			var cid: String = str(ef.get("card_id", ""))
			if not cards.has(cid):
				errors.append(path + ".card_id references an unknown card: " + cid)
			if ef.has("destination") and not ADD_CARD_DESTINATIONS.has(str(ef.get("destination"))):
				errors.append(path + ".destination must be hand/draw_top/discard")
			if ef.has("count") and (not (ef.get("count") is int or ef.get("count") is float) or int(ef.get("count", 1)) < 1):
				errors.append(path + ".count must be >= 1")


func _require_number(ef: Dictionary, key: String, path: String, errors: Array, minimum: int) -> void:
	var value: Variant = ef.get(key, null)
	if not (value is int or value is float):
		errors.append("%s.%s must be a number" % [path, key])
	elif float(value) < float(minimum):
		errors.append("%s.%s must be >= %d" % [path, key, minimum])


func _validate_conditions(when: Variant, path: String, errors: Array) -> void:
	var list: Array = CardBattleConditions.normalize(when)
	if when != null and not (when is Dictionary) and not (when is Array):
		errors.append(path + " must be an object or array")
		return
	for i in range(list.size()):
		var raw: Variant = list[i]
		var p: String = "%s[%d]" % [path, i] if when is Array else path
		if not (raw is Dictionary):
			errors.append(p + " must be an object")
			continue
		var c: Dictionary = raw as Dictionary
		var check: String = str(c.get("check", ""))
		if not CardBattleConditions.SUPPORTED_CHECKS.has(check):
			errors.append("%s.check is not supported: %s" % [p, check])
			continue
		match check:
			"cards_played_at_least", "cards_played_equals", "turn_at_least":
				if not (c.get("value") is int or c.get("value") is float):
					errors.append(p + ".value must be a number")
			"tag_played_at_least", "tag_played_equals":
				if str(c.get("tag", "")) == "":
					errors.append(p + ".tag is required")
				if not (c.get("value") is int or c.get("value") is float):
					errors.append(p + ".value must be a number")
			"status_at_least":
				if not CardBattleStatuses.is_known(str(c.get("status", ""))):
					errors.append(p + ".status must be a built-in status")
				if not (c.get("value") is int or c.get("value") is float):
					errors.append(p + ".value must be a number")
			"hp_below_percent":
				var pct: Variant = c.get("percent", c.get("value", null))
				if not (pct is int or pct is float) or float(pct) < 0.0 or float(pct) > 100.0:
					errors.append(p + ".percent must be a number in 0..100")
			"has_block":
				if c.has("value") and not (c.get("value") is int or c.get("value") is float):
					errors.append(p + ".value must be a number")
			"turn_modulo":
				if not (c.get("value") is int or c.get("value") is float) or int(c.get("value", 0)) < 1:
					errors.append(p + ".value (modulus) must be >= 1")
