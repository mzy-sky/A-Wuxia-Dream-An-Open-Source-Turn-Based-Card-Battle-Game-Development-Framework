class_name CardBattleDirector
extends RefCounted

## Deterministic enemy intent director.
##
## Intents are picked from an enemy definition:
##   intents   Dictionary of intent id -> { name, description, effects }
##   pattern   ordered Array of intent ids, cycled with a persistent cursor
##   specials  optional Array of { intent, when } priority overrides
##
## A special is considered before the pattern, highest priority first, and the
## same intent id is never selected twice in a row. Choosing a special does not
## advance the pattern cursor.


## Resets the cursor and returns the opening intent snapshot.
static func choose_initial(enemy: Dictionary, state: Dictionary) -> Dictionary:
	state["enemy_pattern_index"] = -1
	state["enemy_last_intent_id"] = ""
	return _choose(enemy, state)


## Chooses the next intent after the current one has resolved.
static func choose_next(enemy: Dictionary, state: Dictionary) -> Dictionary:
	return _choose(enemy, state)


static func _choose(enemy: Dictionary, state: Dictionary) -> Dictionary:
	var intents: Dictionary = enemy.get("intents", {}) as Dictionary
	var last_id: String = str(state.get("enemy_last_intent_id", ""))
	var specials: Array = enemy.get("specials", []) as Array
	for raw_sp in specials:
		if not (raw_sp is Dictionary):
			continue
		var sp: Dictionary = raw_sp as Dictionary
		var sid: String = str(sp.get("intent", ""))
		if sid == "" or sid == last_id or not intents.has(sid):
			continue
		if CardBattleConditions.evaluate(sp.get("when", []), state, 1, 0):
			return build_intent(sid, enemy, state)
	var pattern: Array = enemy.get("pattern", []) as Array
	var n: int = pattern.size()
	if n <= 0:
		return {}
	var idx: int = int(state.get("enemy_pattern_index", -1))
	for _i in range(n):
		idx = (idx + 1) % n
		var iid: String = str(pattern[idx])
		if intents.has(iid):
			state["enemy_pattern_index"] = idx
			return build_intent(iid, enemy, state)
	return {}


## Builds a JSON-friendly intent snapshot stored in state.enemy_intent.
static func build_intent(intent_id: String, enemy: Dictionary, state: Dictionary) -> Dictionary:
	var intents: Dictionary = enemy.get("intents", {}) as Dictionary
	if not intents.has(intent_id):
		return {}
	var raw: Dictionary = intents[intent_id] as Dictionary
	var out: Dictionary = {
		"id": str(raw.get("id", intent_id)),
		"name": str(raw.get("name", intent_id)),
		"description": str(raw.get("description", raw.get("desc", ""))),
		"effects": (raw.get("effects", []) as Array).duplicate(true),
	}
	out["damage_estimate"] = estimate_damage(out, state, 1)
	return out


## Best-effort incoming attack estimate for UI previews. Conditional effects are
## included as-is (condition evaluation would require the actual effect target).
static func estimate_damage(intent: Dictionary, state: Dictionary, actor: int = 1) -> int:
	var total: int = 0
	var own: Dictionary = _actor(state, actor)
	var foe: Dictionary = _actor(state, 1 - actor)
	var own_status: Dictionary = own.get("statuses", {}) as Dictionary
	var foe_status: Dictionary = foe.get("statuses", {}) as Dictionary
	for raw_ef in (intent.get("effects", []) as Array):
		if not (raw_ef is Dictionary):
			continue
		var ef: Dictionary = raw_ef as Dictionary
		if str(ef.get("op", "")) != "damage":
			continue
		var target: int = CardBattleConditions.resolve_side(ef.get("target", "enemy"), actor, 1 - actor)
		var ts: Dictionary = _actor(state, target).get("statuses", {}) as Dictionary
		var base: int = _estimate_hit(int(ef.get("value", 0)), own_status, ts)
		total += base * maxi(1, int(ef.get("hits", 1)))
	return total


static func _estimate_hit(base: int, own_status: Dictionary, target_status: Dictionary) -> int:
	var value: int = maxi(0, base + int(own_status.get("strength", 0)))
	if int(own_status.get("weak", 0)) > 0:
		value = int(floor(float(value) * 0.75))
	if int(target_status.get("vulnerable", 0)) > 0:
		value = int(floor(float(value) * 1.5))
	return maxi(0, value)


static func _actor(state: Dictionary, side: int) -> Dictionary:
	var actors: Array = state.get("actors", []) as Array
	if side < 0 or side >= actors.size() or not (actors[side] is Dictionary):
		return {}
	return actors[side] as Dictionary
