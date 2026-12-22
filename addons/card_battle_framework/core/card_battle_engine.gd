class_name CardBattleEngine
extends RefCounted

## Turn-based, single-player-vs-enemy card battle engine.
##
## Pure logic: no scene tree, autoload, UI, assets, network, or global state.
## The public surface is intentionally small:
##   start_battle(config) -> CardBattleResult
##   play_card(uid) -> CardBattleResult
##   end_turn() -> CardBattleResult
##   get_state() / get_view(side) / get_legal_actions() / serialize() / deserialize()
##
## All mutations happen through the three actions above. A failed action leaves
## the state untouched. State returned to callers is a deep copy. Content is
## supplied by the consumer via CardBattleContent (the framework ships no
## game-specific cards, enemies, art, audio, UI or progression logic).

signal battle_started(snapshot: Dictionary)
signal state_changed(snapshot: Dictionary)
signal event_emitted(event: Dictionary)
signal battle_ended(winner: int)
signal logged(line: String)

const API_VERSION: int = 1
const STATE_SCHEMA: int = 1
const PLAYER: int = 0
const ENEMY: int = 1
const WINNER_NONE: int = -1

const ERR_NOT_CONFIGURED := "not_configured"
const ERR_INVALID_CONTENT := "invalid_content"
const ERR_INVALID_CONFIG := "invalid_config"
const ERR_NOT_STARTED := "not_started"
const ERR_BATTLE_OVER := "battle_over"
const ERR_NOT_YOUR_TURN := "not_your_turn"
const ERR_CARD_NOT_FOUND := "card_not_found"
const ERR_NOT_ENOUGH_ENERGY := "not_enough_energy"
const ERR_CARD_UNPLAYABLE := "card_unplayable"

var content: CardBattleContent = null

var _state: Dictionary = {}
var _rules: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ended_emitted: bool = false


func _init(p_content: CardBattleContent = null) -> void:
	content = p_content


# ============================================================
# Public API: setup and lifecycle
# ============================================================


## Starts a fresh battle. Existing state (if any) is replaced only on success.
## Required config: player {name?, max_hp, max_energy?, start_deck: [card_id...]},
## enemy_id (from content.enemies). Optional: seed, rules overrides.
func start_battle(config: Dictionary = {}) -> CardBattleResult:
	if content == null:
		return CardBattleResult.failure(ERR_NOT_CONFIGURED, "No CardBattleContent was supplied.")
	var content_errors: Array = content.validate()
	if not content_errors.is_empty():
		return CardBattleResult.failure(ERR_INVALID_CONTENT, "Content validation failed: " + str(content_errors[0]), {"errors": content_errors})

	var errors: Array = []
	var rules: Dictionary = content.rules.duplicate(true)
	var raw_rules: Variant = config.get("rules", {})
	if raw_rules is Dictionary:
		for key in ["draw_per_turn", "hand_limit", "max_energy", "max_log"]:
			if (raw_rules as Dictionary).has(key):
				rules[key] = (raw_rules as Dictionary)[key]
	for key in ["draw_per_turn", "hand_limit", "max_energy", "max_log"]:
		var v: Variant = rules.get(key, null)
		if not (v is int or v is float):
			errors.append("rules.%s must be a number" % key)
		elif key == "hand_limit" and int(v) < 1:
			errors.append("rules.hand_limit must be >= 1")
		elif key == "max_log" and int(v) < 1:
			errors.append("rules.max_log must be >= 1")
		elif int(v) < 0:
			errors.append("rules.%s must be >= 0" % key)

	var raw_player: Variant = config.get("player", null)
	var player: Dictionary = {}
	if not (raw_player is Dictionary):
		errors.append("player must be an object")
	else:
		player = raw_player as Dictionary
		if str(player.get("name", "Player")).strip_edges() == "":
			errors.append("player.name must not be empty")
		var hp_v: Variant = player.get("max_hp", null)
		if not (hp_v is int or hp_v is float) or int(hp_v) < 1:
			errors.append("player.max_hp must be >= 1")
		if player.has("max_energy"):
			var pe: Variant = player.get("max_energy")
			if not (pe is int or pe is float) or int(pe) < 0:
				errors.append("player.max_energy must be >= 0")
		var sd_v: Variant = player.get("start_deck", null)
		if not (sd_v is Array) or (sd_v as Array).is_empty():
			errors.append("player.start_deck must be a non-empty array of card ids")
		else:
			for i in range((sd_v as Array).size()):
				var cid: String = str((sd_v as Array)[i])
				if not content.cards.has(cid):
					errors.append("player.start_deck[%d] references an unknown card: %s" % [i, cid])

	var enemy_id: String = str(config.get("enemy_id", ""))
	if enemy_id == "" or not content.enemies.has(enemy_id):
		errors.append("enemy_id must reference an enemy in content.enemies")

	var seed_value: int = -1
	if config.has("seed") and config.get("seed") != null:
		var sv: Variant = config.get("seed")
		if not (sv is int or sv is float):
			errors.append("seed must be an integer")
		else:
			seed_value = int(sv)

	if not errors.is_empty():
		return CardBattleResult.failure(ERR_INVALID_CONFIG, str(errors[0]), {"errors": errors})

	if seed_value == -1:
		var seeder := RandomNumberGenerator.new()
		seeder.randomize()
		seed_value = int(seeder.seed)

	var new_rng := RandomNumberGenerator.new()
	new_rng.seed = seed_value

	var player_max_hp: int = int(player.get("max_hp", 1))
	var player_max_energy: int = int(player.get("max_energy", rules.get("max_energy", 3)))
	var enemy_def: Dictionary = content.enemies[enemy_id] as Dictionary
	var enemy_max_hp: int = int(enemy_def.get("max_hp", 1))
	var enemy_name: String = str(enemy_def.get("name", enemy_id))

	var new_state: Dictionary = {
		"schema": STATE_SCHEMA,
		"seed": seed_value,
		"round": 0,
		"active_side": PLAYER,
		"winner": WINNER_NONE,
		"enemy_id": enemy_id,
		"actors": [
			_blank_actor(str(player.get("name", "Player")), player_max_hp, player_max_energy),
			_blank_actor(enemy_name, enemy_max_hp, int(rules.get("max_energy", 3))),
		],
		"enemy_intent": {},
		"enemy_pattern_index": -1,
		"enemy_last_intent_id": "",
		"next_uid": 0,
		"log": [],
	}

	var old_state: Dictionary = _state
	var old_rules: Dictionary = _rules
	var old_rng: RandomNumberGenerator = _rng
	var old_ended: bool = _ended_emitted

	_state = new_state
	_rules = rules
	_rng = new_rng
	_ended_emitted = false

	var deck: Array = []
	for raw_cid in (player.get("start_deck", []) as Array):
		deck.append(_new_card_instance(str(raw_cid)))
	_state["actors"][PLAYER]["draw_pile"] = deck
	_shuffle_array(_state["actors"][PLAYER]["draw_pile"])

	_state["enemy_intent"] = CardBattleDirector.choose_initial(enemy_def, _state)

	var events: Array = []
	if not (_state["enemy_intent"] as Dictionary).is_empty():
		events.append({"type": "intent", "side": ENEMY, "intent": (_state["enemy_intent"] as Dictionary).duplicate(true)})

	_begin_turn(PLAYER, events)
	if _state["winner"] != WINNER_NONE:
		_add_log(_game_over_text())

	_emit_events(events)
	state_changed.emit(get_state())
	battle_started.emit(get_state())
	_emit_battle_ended_if_needed()

	# If setup failed part way (it should not) restore the previous battle.
	if _state.is_empty():
		_state = old_state
		_rules = old_rules
		_rng = old_rng
		_ended_emitted = old_ended
		return CardBattleResult.failure(ERR_INVALID_CONFIG, "Battle setup failed.")
	return CardBattleResult.success(events)


## Plays a card from the player's hand. Fails without mutating state when the
## card is not in hand, unaffordable, not playable, or it is not the player turn.
func play_card(card_uid: String) -> CardBattleResult:
	var guard: CardBattleResult = _action_guard()
	if guard != null:
		return guard
	if int(_state["active_side"]) != PLAYER:
		return CardBattleResult.failure(ERR_NOT_YOUR_TURN, "It is not the player's turn.")
	var hand: Array = _state["actors"][PLAYER]["hand"] as Array
	var index: int = _hand_index(hand, card_uid)
	if index < 0:
		return CardBattleResult.failure(ERR_CARD_NOT_FOUND, "Card uid is not in the player's hand.", {"card_uid": card_uid})
	var instance: Dictionary = hand[index] as Dictionary
	var card_id: String = str(instance.get("id", ""))
	var definition: Dictionary = content.cards.get(card_id, {}) as Dictionary
	var cost: int = int(definition.get("cost", 0))
	var energy: int = int(_state["actors"][PLAYER]["energy"])
	if cost > energy:
		return CardBattleResult.failure(ERR_NOT_ENOUGH_ENERGY, "Not enough energy: need %d, have %d." % [cost, energy], {"card_uid": card_uid, "cost": cost, "energy": energy})
	if not CardBattleConditions.evaluate(definition.get("play_conditions", []), _state, PLAYER, ENEMY):
		return CardBattleResult.failure(ERR_CARD_UNPLAYABLE, "The card's play conditions are not met.", {"card_uid": card_uid})

	var events: Array = []
	var actor: Dictionary = _state["actors"][PLAYER] as Dictionary
	actor["energy"] = energy - cost
	hand.remove_at(index)
	actor["cards_played_this_turn"] = int(actor.get("cards_played_this_turn", 0)) + 1
	var tag_counts: Dictionary = actor.get("tags_played_this_turn", {}) as Dictionary
	var tags: Array = []
	if str(definition.get("type", "")) != "":
		tags.append(str(definition.get("type", "")))
	for t in (definition.get("tags", []) as Array):
		if str(t) != "":
			tags.append(str(t))
	for t in tags:
		tag_counts[t] = int(tag_counts.get(t, 0)) + 1
	actor["tags_played_this_turn"] = tag_counts

	var card_name: String = str(definition.get("name", card_id))
	events.append({
		"type": "card_played", "side": PLAYER, "card_uid": card_uid,
		"card_id": card_id, "card_name": card_name, "cost": cost,
		"energy_after": int(actor["energy"]),
	})
	_add_log("%s plays %s." % [str(actor.get("name", "Player")), card_name])
	_apply_effects(definition.get("effects", []) as Array, PLAYER, events, {"source": "card", "card_id": card_id, "card_name": card_name})

	var after: Dictionary = {"uid": card_uid, "id": card_id, "cost": cost}
	if bool(definition.get("exhaust", false)):
		(actor["exhaust_pile"] as Array).append(after)
		events.append({"type": "card_exhausted", "side": PLAYER, "card_uid": card_uid, "card_id": card_id})
	else:
		(actor["discard_pile"] as Array).append(after)
		events.append({"type": "card_discarded", "side": PLAYER, "card_uid": card_uid, "card_id": card_id})

	_finish_action(events)
	return CardBattleResult.success(events)


## Ends the player's turn, discards their hand, resolves the enemy's intent and
## advances the round until it is the player's turn again or the battle ends.
func end_turn() -> CardBattleResult:
	var guard: CardBattleResult = _action_guard()
	if guard != null:
		return guard
	if int(_state["active_side"]) != PLAYER:
		return CardBattleResult.failure(ERR_NOT_YOUR_TURN, "It is not the player's turn.")

	var events: Array = []
	_finish_turn(PLAYER, events)
	if int(_state["winner"]) == WINNER_NONE:
		_run_enemy_phase(events)
	if int(_state["winner"]) != WINNER_NONE:
		_add_log(_game_over_text())
	_finish_action(events)
	return CardBattleResult.success(events)


## Deep-copied authoritative state. Safe for inspection and JSON serialization.
func get_state() -> Dictionary:
	return _state.duplicate(true)


## UI-facing state for one viewer. The opponent's private piles and hand are
## replaced with empty arrays plus counts; intents, statuses and HP stay public.
func get_view(side: int = PLAYER) -> Dictionary:
	var view: Dictionary = get_state()
	if int(side) != PLAYER and int(side) != ENEMY:
		side = PLAYER
	view["viewer"] = int(side)
	var actors: Array = view.get("actors", []) as Array
	for i in range(actors.size()):
		if i == int(side):
			continue
		var actor: Dictionary = actors[i] as Dictionary
		for pile in ["hand", "draw_pile", "discard_pile", "exhaust_pile"]:
			actor["%s_count" % pile] = (actor.get(pile, []) as Array).size()
			actor[pile] = []
	return view


## Convenience for UI: uids of cards that can currently be played.
func get_playable_card_uids() -> Array:
	var out: Array = []
	if _state.is_empty() or int(_state.get("winner", WINNER_NONE)) != WINNER_NONE or int(_state.get("active_side", PLAYER)) != PLAYER:
		return out
	for raw in (_state["actors"][PLAYER]["hand"] as Array):
		var uid: String = str((raw as Dictionary).get("uid", ""))
		if _check_playable(uid) == "":
			out.append(uid)
	return out


## Machine-readable legal actions for UI or external agents.
func get_legal_actions() -> Array:
	var out: Array = []
	if _state.is_empty() or int(_state.get("winner", WINNER_NONE)) != WINNER_NONE or int(_state.get("active_side", PLAYER)) != PLAYER:
		return out
	for raw in (_state["actors"][PLAYER]["hand"] as Array):
		var card: Dictionary = raw as Dictionary
		var uid: String = str(card.get("uid", ""))
		if _check_playable(uid) == "":
			out.append({"action": "play_card", "card_uid": uid, "card_id": str(card.get("id", "")), "cost": int(card.get("cost", 0))})
	out.append({"action": "end_turn"})
	return out


func can_play_card(card_uid: String) -> bool:
	return _check_playable(card_uid) == ""


func is_battle_over() -> bool:
	return not _state.is_empty() and int(_state.get("winner", WINNER_NONE)) != WINNER_NONE


func get_enemy_intent() -> Dictionary:
	return (_state.get("enemy_intent", {}) as Dictionary).duplicate(true)


func get_result() -> Dictionary:
	if _state.is_empty():
		return {"finished": false, "winner": WINNER_NONE, "winner_name": ""}
	var w: int = int(_state.get("winner", WINNER_NONE))
	var wn: String = ""
	if w == PLAYER or w == ENEMY:
		wn = str((_state["actors"] as Array)[w].get("name", ""))
	return {"finished": w != WINNER_NONE, "winner": w, "winner_name": wn, "round": int(_state.get("round", 0))}


## Serializes the complete battle (state + RNG cursor) as a JSON-friendly map.
func serialize() -> Dictionary:
	if _state.is_empty():
		return {}
	return {
		"schema": STATE_SCHEMA,
		"state": _state.duplicate(true),
		"rules": _rules.duplicate(true),
		"rng_state": str(_rng.state),
	}


## Restores a snapshot produced by serialize(). The same content must be set on
## this engine. Returns false without changing state if the shape is invalid.
func deserialize(snapshot: Dictionary) -> bool:
	var raw_state: Variant = snapshot.get("state", null)
	if not (raw_state is Dictionary):
		return false
	var st: Dictionary = raw_state as Dictionary
	if int(st.get("schema", 0)) != STATE_SCHEMA or not (st.get("actors") is Array) or (st.get("actors") as Array).size() != 2:
		return false
	if not (snapshot.get("rng_state", null) is String):
		return false
	var raw_rules: Variant = snapshot.get("rules", null)
	if not (raw_rules is Dictionary):
		return false
	_state = _normalize_numbers(st) as Dictionary
	_rules = _normalize_numbers(raw_rules) as Dictionary
	_rng.state = int(str(snapshot.get("rng_state")))
	_ended_emitted = int(_state.get("winner", WINNER_NONE)) != WINNER_NONE
	return true


# ============================================================
# Validation helpers / state construction
# ============================================================


## JSON.parse turns every number into a float. Restore integer-valued fields
## so a snapshot that travelled through JSON equals the original state.
static func _normalize_numbers(value: Variant) -> Variant:
	if value is float:
		var f: float = float(value)
		if absf(f) <= 9007199254740992.0 and f == floor(f):
			return int(f)
		return value
	if value is Array:
		var out: Array = []
		for item in (value as Array):
			out.append(_normalize_numbers(item))
		return out
	if value is Dictionary:
		var out_dict: Dictionary = {}
		for key in (value as Dictionary).keys():
			out_dict[key] = _normalize_numbers((value as Dictionary)[key])
		return out_dict
	return value


func _blank_actor(display_name: String, max_hp: int, max_energy: int) -> Dictionary:
	return {
		"name": display_name,
		"hp": max_hp,
		"max_hp": max_hp,
		"block": 0,
		"energy": 0,
		"max_energy": max_energy,
		"statuses": CardBattleStatuses.defaults(),
		"hand": [],
		"draw_pile": [],
		"discard_pile": [],
		"exhaust_pile": [],
		"cards_played_this_turn": 0,
		"tags_played_this_turn": {},
	}


func _new_card_instance(card_id: String) -> Dictionary:
	var definition: Dictionary = content.cards.get(card_id, {}) as Dictionary
	var uid: int = int(_state.get("next_uid", 0))
	_state["next_uid"] = uid + 1
	return {"uid": "c%d" % uid, "id": card_id, "cost": int(definition.get("cost", 0))}


func _hand_index(hand: Array, card_uid: String) -> int:
	for i in range(hand.size()):
		if str((hand[i] as Dictionary).get("uid", "")) == card_uid:
			return i
	return -1


func _action_guard() -> CardBattleResult:
	if _state.is_empty():
		return CardBattleResult.failure(ERR_NOT_STARTED, "Call start_battle() first.")
	if int(_state.get("winner", WINNER_NONE)) != WINNER_NONE:
		return CardBattleResult.failure(ERR_BATTLE_OVER, "The battle is already over.")
	return null


func _check_playable(card_uid: String) -> String:
	if _state.is_empty():
		return ERR_NOT_STARTED
	if int(_state.get("winner", WINNER_NONE)) != WINNER_NONE:
		return ERR_BATTLE_OVER
	if int(_state.get("active_side", PLAYER)) != PLAYER:
		return ERR_NOT_YOUR_TURN
	var hand: Array = _state["actors"][PLAYER]["hand"] as Array
	var index: int = _hand_index(hand, card_uid)
	if index < 0:
		return ERR_CARD_NOT_FOUND
	var card: Dictionary = hand[index] as Dictionary
	var definition: Dictionary = content.cards.get(str(card.get("id", "")), {}) as Dictionary
	if int(definition.get("cost", 0)) > int(_state["actors"][PLAYER]["energy"]):
		return ERR_NOT_ENOUGH_ENERGY
	if not CardBattleConditions.evaluate(definition.get("play_conditions", []), _state, PLAYER, ENEMY):
		return ERR_CARD_UNPLAYABLE
	return ""


# ============================================================
# Turn flow
# ============================================================


## Starts a side's turn. Returns false when the side is dead or stunned and its
## turn was skipped automatically. Order: block reset, regen, poison, stun,
## draw, energy reset. The round counter increments only when side 0 begins.
func _begin_turn(side: int, events: Array) -> bool:
	if side == PLAYER:
		_state["round"] = int(_state.get("round", 0)) + 1
	_state["active_side"] = side
	var actor: Dictionary = _state["actors"][side] as Dictionary
	actor["cards_played_this_turn"] = 0
	actor["tags_played_this_turn"] = {}
	events.append({"type": "turn_start", "side": side, "round": int(_state["round"])})
	_add_log("-- Round %d: %s's turn --" % [int(_state["round"]), str(actor.get("name", "?"))])
	actor["block"] = 0

	var statuses: Dictionary = actor["statuses"] as Dictionary
	var regen: int = int(statuses.get(CardBattleStatuses.REGEN, 0))
	if regen > 0:
		_heal(side, regen, events, {"source": "regen"})
		_add_status(side, CardBattleStatuses.REGEN, -1, events)
	var poison: int = int(statuses.get(CardBattleStatuses.POISON, 0))
	if poison > 0:
		_lose_hp_direct(side, poison, events, {"source": "poison"})
		_add_status(side, CardBattleStatuses.POISON, -1, events)
		if int(actor["hp"]) <= 0:
			_declare_winner(1 - side, events)
			return false
	if int(statuses.get(CardBattleStatuses.STUN, 0)) > 0:
		_add_status(side, CardBattleStatuses.STUN, -1, events)
		events.append({"type": "stun_skipped", "side": side})
		_add_log("%s is stunned and skips their turn." % str(actor.get("name", "?")))
		_finish_turn(side, events)
		return false

	_draw_cards(side, int(_rules.get("draw_per_turn", 5)), events)
	var old_energy: int = int(actor.get("energy", 0))
	var new_energy: int = int(actor.get("max_energy", 0))
	actor["energy"] = new_energy
	if old_energy != new_energy:
		events.append({"type": "energy_changed", "side": side, "value": new_energy, "delta": new_energy - old_energy})
	return true


## Ends a side's turn: discards its hand, decays weak/vulnerable, clears the
## per-turn counters. Does NOT choose the next turn; callers drive that.
func _finish_turn(side: int, events: Array) -> void:
	events.append({"type": "turn_end", "side": side})
	var actor: Dictionary = _state["actors"][side] as Dictionary
	var hand: Array = actor["hand"] as Array
	if not hand.is_empty():
		var uids: Array = []
		for raw in hand:
			var c: Dictionary = raw as Dictionary
			uids.append(str(c.get("uid", "")))
			(actor["discard_pile"] as Array).append(c)
		hand.clear()
		events.append({"type": "hand_discarded", "side": side, "card_uids": uids})
	var statuses: Dictionary = actor["statuses"] as Dictionary
	if int(statuses.get(CardBattleStatuses.WEAK, 0)) > 0:
		_add_status(side, CardBattleStatuses.WEAK, -1, events)
	if int(statuses.get(CardBattleStatuses.VULNERABLE, 0)) > 0:
		_add_status(side, CardBattleStatuses.VULNERABLE, -1, events)
	actor["cards_played_this_turn"] = 0
	actor["tags_played_this_turn"] = {}


## Enemy phase: begin enemy turn -> execute intent -> next intent -> player turn.
## Stunned sides are skipped through the loop; the loop stops on any death.
func _run_enemy_phase(events: Array) -> void:
	var next_side: int = ENEMY
	var guard: int = 0
	while int(_state["winner"]) == WINNER_NONE and guard < 64:
		guard += 1
		var can_act: bool = _begin_turn(next_side, events)
		if int(_state["winner"]) != WINNER_NONE:
			return
		if not can_act:
			next_side = 1 - next_side
			continue
		if next_side == ENEMY:
			_execute_enemy_intent(events)
			if int(_state["winner"]) != WINNER_NONE:
				return
			_finish_turn(ENEMY, events)
			_choose_next_intent(events)
			next_side = PLAYER
		else:
			return


func _execute_enemy_intent(events: Array) -> void:
	var intent: Dictionary = (_state.get("enemy_intent", {}) as Dictionary).duplicate(true)
	if intent.is_empty():
		return
	var iid: String = str(intent.get("id", ""))
	_state["enemy_last_intent_id"] = iid
	var iname: String = str(intent.get("name", iid))
	events.append({"type": "enemy_action", "side": ENEMY, "intent_id": iid, "intent_name": iname})
	_add_log("%s uses %s." % [str(_state["actors"][ENEMY].get("name", "Enemy")), iname])
	_apply_effects(intent.get("effects", []) as Array, ENEMY, events, {"source": "intent", "intent_id": iid, "intent_name": iname})


func _choose_next_intent(events: Array) -> void:
	var enemy_def: Dictionary = content.enemies.get(str(_state.get("enemy_id", "")), {}) as Dictionary
	if enemy_def.is_empty():
		return
	var nxt: Dictionary = CardBattleDirector.choose_next(enemy_def, _state)
	_state["enemy_intent"] = nxt
	if not nxt.is_empty():
		events.append({"type": "intent", "side": ENEMY, "intent": nxt.duplicate(true)})


func _declare_winner(winner_side: int, events: Array) -> void:
	if int(_state.get("winner", WINNER_NONE)) != WINNER_NONE:
		return
	_state["winner"] = winner_side
	events.append({"type": "battle_end", "winner": winner_side})


func _game_over_text() -> String:
	var winner: int = int(_state.get("winner", WINNER_NONE))
	if winner == WINNER_NONE:
		return ""
	var actor: Dictionary = _state["actors"][winner] as Dictionary
	if winner == PLAYER:
		return "Victory! %s wins the battle." % str(actor.get("name", "Player"))
	return "Defeat. %s wins the battle." % str(actor.get("name", "Enemy"))


# ============================================================
# Effects, damage, statuses, piles
# ============================================================


func _apply_effects(effects: Array, actor: int, events: Array, ctx: Dictionary) -> void:
	for raw in effects:
		if int(_state["winner"]) != WINNER_NONE:
			return
		if not (raw is Dictionary):
			continue
		var ef: Dictionary = raw as Dictionary
		var target: int = CardBattleConditions.resolve_side(ef.get("target", _default_target_token(str(ef.get("op", "")))), actor, 1 - actor)
		if not CardBattleConditions.evaluate(ef.get("when", []), _state, actor, target):
			continue
		_apply_effect(ef, actor, target, events, ctx)


func _apply_effect(ef: Dictionary, actor: int, target: int, events: Array, ctx: Dictionary) -> void:
	var op: String = str(ef.get("op", ""))
	var value: int = int(ef.get("value", 0))
	match op:
		"damage":
			var hits: int = maxi(1, int(ef.get("hits", 1)))
			var scale_strength: bool = bool(ef.get("scale_with_strength", true))
			var ignore_block: bool = bool(ef.get("ignore_block", false))
			for hit in range(hits):
				if int(_state["winner"]) != WINNER_NONE:
					break
				var dmg: int = _compute_attack_damage(actor, target, value, scale_strength)
				_deal_damage(target, dmg, ignore_block, actor, events, ctx, hit + 1, hits)
		"block":
			_gain_block(target, value, events, actor)
		"heal":
			_heal(target, value, events, ctx)
		"apply_status":
			_add_status(target, str(ef.get("status", "")), int(ef.get("value", 0)), events)
		"draw":
			_draw_cards(actor, value, events)
		"gain_energy":
			var a: Dictionary = _state["actors"][actor] as Dictionary
			a["energy"] = int(a.get("energy", 0)) + value
			events.append({"type": "energy_changed", "side": actor, "value": int(a["energy"]), "delta": value})
			_add_log("%s gains %d energy." % [str(a.get("name", "?")), value])
		"cleanse":
			_cleanse(target, ef.get("statuses", CardBattleStatuses.DEBUFFS), events)
		"lose_hp":
			_lose_hp_direct(target, value, events, ctx)
		"add_card":
			_add_cards_to_owner(actor, str(ef.get("card_id", "")), str(ef.get("destination", "hand")), maxi(1, int(ef.get("count", 1))), events)



## Default target convention: block/heal/cleanse are self-targeted; damage,
## apply_status and lose_hp default to the opponent.
func _default_target_token(op: String) -> String:
	if op in ["block", "heal", "cleanse"]:
		return "self"
	return "enemy"


func _compute_attack_damage(actor: int, target: int, base: int, scale_strength: bool = true) -> int:
	var own: Dictionary = (_state["actors"][actor] as Dictionary).get("statuses", {}) as Dictionary
	var foe: Dictionary = (_state["actors"][target] as Dictionary).get("statuses", {}) as Dictionary
	var value: int = maxi(0, base + (int(own.get(CardBattleStatuses.STRENGTH, 0)) if scale_strength else 0))
	if int(own.get(CardBattleStatuses.WEAK, 0)) > 0:
		value = int(floor(float(value) * 0.75))
	if int(foe.get(CardBattleStatuses.VULNERABLE, 0)) > 0:
		value = int(floor(float(value) * 1.5))
	return maxi(0, value)


func _deal_damage(target: int, amount: int, ignore_block: bool, attacker: int, events: Array, ctx: Dictionary, hit_index: int = 1, hit_count: int = 1) -> void:
	var actor_state: Dictionary = _state["actors"][target] as Dictionary
	var blocked: int = 0
	if not ignore_block:
		blocked = mini(int(actor_state.get("block", 0)), amount)
		actor_state["block"] = int(actor_state.get("block", 0)) - blocked
	var hp_loss: int = mini(int(actor_state.get("hp", 0)), amount - blocked)
	actor_state["hp"] = int(actor_state.get("hp", 0)) - hp_loss
	var ev: Dictionary = {
		"type": "damage", "source": str(ctx.get("source", "")), "actor": attacker, "target": target,
		"amount": amount, "blocked": blocked, "hp_loss": hp_loss,
		"hp_after": int(actor_state["hp"]), "block_after": int(actor_state["block"]),
		"hit_index": hit_index, "hit_count": hit_count, "ignore_block": ignore_block,
	}
	_copy_context(ev, ctx)
	events.append(ev)
	if hp_loss > 0:
		_add_log("%s takes %d damage." % [str(actor_state.get("name", "?")), hp_loss])
	if int(actor_state["hp"]) <= 0:
		_declare_winner(1 - target, events)


func _lose_hp_direct(target: int, amount: int, events: Array, ctx: Dictionary) -> void:
	if amount <= 0:
		return
	var actor_state: Dictionary = _state["actors"][target] as Dictionary
	var hp_loss: int = mini(int(actor_state.get("hp", 0)), amount)
	actor_state["hp"] = int(actor_state.get("hp", 0)) - hp_loss
	var ev: Dictionary = {
		"type": "damage", "source": str(ctx.get("source", "")), "actor": -1, "target": target,
		"amount": amount, "blocked": 0, "hp_loss": hp_loss,
		"hp_after": int(actor_state["hp"]), "block_after": int(actor_state.get("block", 0)),
		"hit_index": 1, "hit_count": 1, "ignore_block": true,
	}
	_copy_context(ev, ctx)
	events.append(ev)
	if hp_loss > 0 and str(ctx.get("source", "")) == "poison":
		_add_log("%s suffers %d poison damage." % [str(actor_state.get("name", "?")), hp_loss])
	if int(actor_state["hp"]) <= 0:
		_declare_winner(1 - target, events)


func _copy_context(ev: Dictionary, ctx: Dictionary) -> void:
	for key in ["card_id", "card_name", "intent_id", "intent_name"]:
		if ctx.has(key):
			ev[key] = ctx[key]


func _gain_block(target: int, amount: int, events: Array, source_side: int) -> void:
	if amount <= 0:
		return
	var actor: Dictionary = _state["actors"][target] as Dictionary
	actor["block"] = int(actor.get("block", 0)) + amount
	events.append({"type": "block_gained", "side": target, "amount": amount, "block_after": int(actor["block"]), "actor": source_side})
	_add_log("%s gains %d block." % [str(actor.get("name", "?")), amount])


func _heal(target: int, amount: int, events: Array, ctx: Dictionary) -> int:
	if amount <= 0:
		return 0
	var actor: Dictionary = _state["actors"][target] as Dictionary
	var before: int = int(actor.get("hp", 0))
	actor["hp"] = mini(int(actor.get("max_hp", before)), before + amount)
	var healed: int = int(actor["hp"]) - before
	var ev: Dictionary = {"type": "heal", "side": target, "amount": amount, "healed": healed, "hp_after": int(actor["hp"]), "source": str(ctx.get("source", ""))}
	events.append(ev)
	if healed > 0:
		_add_log("%s heals %d HP." % [str(actor.get("name", "?")), healed])
	return healed


func _add_status(target: int, status: String, delta: int, events: Array) -> void:
	if status == "":
		return
	var actor: Dictionary = _state["actors"][target] as Dictionary
	var st: Dictionary = actor["statuses"] as Dictionary
	var before: int = int(st.get(status, 0))
	var after: int = maxi(0, before + delta)
	st[status] = after
	events.append({"type": "status_changed", "side": target, "status": status, "delta": delta, "value": after})
	if delta > 0:
		_add_log("%s gains %d %s." % [str(actor.get("name", "?")), delta, CardBattleStatuses.display_name(status)])
	elif delta < 0 and after == 0:
		_add_log("%s's %s fades." % [str(actor.get("name", "?")), CardBattleStatuses.display_name(status)])


func _cleanse(target: int, status_list: Variant, events: Array) -> void:
	var actor: Dictionary = _state["actors"][target] as Dictionary
	var st: Dictionary = actor["statuses"] as Dictionary
	var to_clear: Array = status_list if status_list is Array else CardBattleStatuses.DEBUFFS
	for raw in to_clear:
		var status: String = str(raw)
		if CardBattleStatuses.is_known(status) and int(st.get(status, 0)) > 0:
			st[status] = 0
			events.append({"type": "status_cleared", "side": target, "status": status})
	_add_log("%s is cleansed." % str(actor.get("name", "?")))


func _draw_cards(side: int, count: int, events: Array) -> int:
	if count <= 0:
		return 0
	var actor: Dictionary = _state["actors"][side] as Dictionary
	var hand: Array = actor["hand"] as Array
	var draw_pile: Array = actor["draw_pile"] as Array
	var discard_pile: Array = actor["discard_pile"] as Array
	var limit: int = int(_rules.get("hand_limit", 10))
	var drawn: int = 0
	for _i in range(count):
		if hand.size() >= limit:
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			var recycled: Array = discard_pile.duplicate(true)
			discard_pile.clear()
			_shuffle_array(recycled)
			for c in recycled:
				draw_pile.append(c)
			events.append({"type": "shuffle", "side": side, "count": draw_pile.size(), "from_discard": true})
		var card: Dictionary = draw_pile.pop_back() as Dictionary
		hand.append(card)
		drawn += 1
		events.append({"type": "card_drawn", "side": side, "card_uid": str(card.get("uid", "")), "card_id": str(card.get("id", ""))})
	return drawn


func _add_cards_to_owner(owner: int, card_id: String, destination: String, count: int, events: Array) -> void:
	if not content.cards.has(card_id):
		return
	var actor: Dictionary = _state["actors"][owner] as Dictionary
	var hand: Array = actor["hand"] as Array
	var dest: String = destination
	for _i in range(count):
		var instance: Dictionary = _new_card_instance(card_id)
		if dest == "hand" and hand.size() >= int(_rules.get("hand_limit", 10)):
			dest = "discard"
		if dest == "hand":
			hand.append(instance)
		elif dest == "draw_top":
			(actor["draw_pile"] as Array).append(instance)
		else:
			(actor["discard_pile"] as Array).append(instance)
		events.append({"type": "card_added", "side": owner, "card_uid": str(instance["uid"]), "card_id": card_id, "destination": dest})
	_add_log("%s adds %d %s to the %s." % [str(actor.get("name", "?")), count, str((content.cards[card_id] as Dictionary).get("name", card_id)), dest])


func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# ============================================================
# Effects: notifications / finalization
# ============================================================


func _emit_events(events: Array) -> void:
	for ev in events:
		event_emitted.emit((ev as Dictionary).duplicate(true))


func _finish_action(events: Array) -> void:
	_emit_events(events)
	state_changed.emit(get_state())
	_emit_battle_ended_if_needed()


func _emit_battle_ended_if_needed() -> void:
	if int(_state.get("winner", WINNER_NONE)) != WINNER_NONE and not _ended_emitted:
		_ended_emitted = true
		battle_ended.emit(int(_state["winner"]))


func _add_log(text: String) -> void:
	if _state.is_empty():
		return
	var log: Array = _state["log"] as Array
	log.append(text)
	var max_log: int = int(_rules.get("max_log", 40))
	while log.size() > max_log:
		log.pop_front()
	logged.emit(text)
