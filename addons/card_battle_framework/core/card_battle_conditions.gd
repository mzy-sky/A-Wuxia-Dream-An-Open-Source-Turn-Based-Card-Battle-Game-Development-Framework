class_name CardBattleConditions
extends RefCounted

## Declarative checks shared by card effects and enemy intent specials.
##
## A condition set is a single Dictionary or an Array of Dictionaries. All
## entries are ANDed. Every entry may include "negate": true. The context is
## 1v1: actor is the side resolving the effect (0 player, 1 enemy); target is
## the resolved side of that effect (defaults to the opponent).

const SUPPORTED_CHECKS: Array = [
	"always",
	"cards_played_at_least",
	"cards_played_equals",
	"tag_played_at_least",
	"tag_played_equals",
	"status_at_least",
	"hp_below_percent",
	"has_block",
	"turn_at_least",
	"turn_modulo",
]


## Normalizes null / Dictionary / Array into an Array of condition Dictionaries.
static func normalize(when: Variant) -> Array:
	if when == null:
		return []
	if when is Dictionary:
		return [when]
	if when is Array:
		return when as Array
	return []


static func evaluate(when: Variant, state: Dictionary, actor: int, target: int = -1) -> bool:
	if when != null and not (when is Dictionary) and not (when is Array):
		return false
	for raw in normalize(when):
		if not (raw is Dictionary):
			return false
		var cond: Dictionary = raw as Dictionary
		var passed: bool = _evaluate_one(cond, state, actor, target)
		if bool(cond.get("negate", false)):
			passed = not passed
		if not passed:
			return false
	return true


static func resolve_side(token: Variant, actor: int, target: int = -1) -> int:
	if typeof(token) == TYPE_INT or typeof(token) == TYPE_FLOAT:
		return 0 if int(token) == 0 else 1
	var text: String = str(token).strip_edges().to_lower()
	match text:
		"self", "actor", "me":
			return actor
		"enemy", "opponent", "foe":
			return 1 - actor
		"target":
			return target if target >= 0 else (1 - actor)
	return 1 - actor


static func _evaluate_one(cond: Dictionary, state: Dictionary, actor: int, target: int) -> bool:
	var check: String = str(cond.get("check", "always"))
	var own: Dictionary = _actor(state, actor)
	var foe: Dictionary = _actor(state, target if target >= 0 else 1 - actor)
	match check:
		"always":
			return true
		"cards_played_at_least":
			return int(own.get("cards_played_this_turn", 0)) >= int(cond.get("value", 0))
		"cards_played_equals":
			return int(own.get("cards_played_this_turn", 0)) == int(cond.get("value", 0))
		"tag_played_at_least":
			var counts: Dictionary = own.get("tags_played_this_turn", {}) as Dictionary
			return int(counts.get(str(cond.get("tag", "")), 0)) >= int(cond.get("value", 0))
		"tag_played_equals":
			var counts2: Dictionary = own.get("tags_played_this_turn", {}) as Dictionary
			return int(counts2.get(str(cond.get("tag", "")), 0)) == int(cond.get("value", 0))
		"status_at_least":
			var side: int = resolve_side(cond.get("side", "target"), actor, target)
			var actor_state: Dictionary = _actor(state, side)
			var stacks: Dictionary = actor_state.get("statuses", {}) as Dictionary
			return int(stacks.get(str(cond.get("status", "")), 0)) >= int(cond.get("value", 1))
		"hp_below_percent":
			var side2: int = resolve_side(cond.get("side", "self"), actor, target)
			var s: Dictionary = _actor(state, side2)
			var max_hp: int = maxi(1, int(s.get("max_hp", 1)))
			var threshold: float = float(cond.get("percent", cond.get("value", 0)))
			return float(int(s.get("hp", 0))) * 100.0 <= float(max_hp) * threshold
		"has_block":
			var side3: int = resolve_side(cond.get("side", "target"), actor, target)
			return int(_actor(state, side3).get("block", 0)) >= int(cond.get("value", 1))
		"turn_at_least":
			return int(state.get("round", 0)) >= int(cond.get("value", 1))
		"turn_modulo":
			var modulus: int = int(cond.get("value", 1))
			if modulus <= 0:
				return false
			return int(state.get("round", 0)) % modulus == int(cond.get("remainder", 0))
		_:
			return false


static func _actor(state: Dictionary, side: int) -> Dictionary:
	var actors: Array = state.get("actors", []) as Array
	if side < 0 or side >= actors.size():
		return {}
	if not (actors[side] is Dictionary):
		return {}
	return actors[side] as Dictionary
