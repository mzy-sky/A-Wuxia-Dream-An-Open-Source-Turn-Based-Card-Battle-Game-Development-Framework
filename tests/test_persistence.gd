extends RefCounted

const Fixture = preload("res://tests/fixture.gd")

var _ended_count: int = 0
var _ended_winner: int = -99

var _deck: Array = ["strike", "guard", "poison_dart", "venom_bolt", "weak_shard", "vuln_mark", "flex", "heavy", "piercer", "bandage", "insight", "surge", "summon", "finisher", "execute", "combo_draw", "follow_up", "self_bleed", "regen_ward", "stun_card", "self_debuff"]


func _on_battle_ended(w: int) -> void:
	_ended_count += 1
	_ended_winner = w


func _new_engine() -> CardBattleEngine:
	return CardBattleEngine.new(Fixture.content())


func _first_playable(engine: CardBattleEngine) -> String:
	var uids: Array = engine.get_playable_card_uids()
	return str(uids[0]) if uids.size() > 0 else ""


func run(t) -> void:
	t.section("persistence: determinism")
	var a := _new_engine()
	var b := _new_engine()
	Fixture.start(a, _deck, "sparring", 12345)
	Fixture.start(b, _deck, "sparring", 12345)
	t.eq(a.get_state(), b.get_state(), "same seed -> identical initial state")
	for step in range(12):
		var uid: String = _first_playable(a)
		if uid != "":
			t.check(a.play_card(uid).ok and b.play_card(uid).ok, "parallel play step %d" % step)
		else:
			t.check(a.end_turn().ok and b.end_turn().ok, "parallel end_turn step %d" % step)
		t.eq(a.get_state(), b.get_state(), "same seed + same action -> identical state at step %d" % step)
	
	t.section("persistence: seeds differ")
	var a1 := _new_engine()
	var a2 := _new_engine()
	Fixture.start(a1, _deck, "sparring", 1)
	Fixture.start(a2, _deck, "sparring", 2)
	var h1: Array = []
	var h2: Array = []
	for raw in a1.get_state()["actors"][0]["hand"]:
		h1.append(raw["id"])
	for raw in a2.get_state()["actors"][0]["hand"]:
		h2.append(raw["id"])
	t.check(h1 != h2, "different seeds give different shuffle order")
	
	t.section("persistence: snapshot and JSON round-trip")
	var engine := _new_engine()
	Fixture.start(engine, _deck, "sparring", 42)
	var first_uid: String = _first_playable(engine)
	engine.play_card(first_uid)
	var snapshot: Dictionary = engine.serialize()
	t.check(snapshot.has("state") and snapshot.has("rng_state") and snapshot.has("rules"), "snapshot shape")
	var json_text: String = JSON.stringify(snapshot)
	var parsed: Variant = JSON.parse_string(json_text)
	t.check(parsed is Dictionary, "snapshot survives JSON.stringify/parse_string")
	var restored := _new_engine()
	t.check(restored.deserialize(parsed as Dictionary), "deserialize accepts JSON-round-tripped snapshot")
	var expected_state: Dictionary = engine.get_state()
	t.eq(restored.get_state(), expected_state, "restored state equals snapshot state")
	# Continue both and verify deterministic RNG continuation.
	var uid_e: String = _first_playable(engine)
	var uid_r: String = _first_playable(restored)
	if uid_e != "":
		t.eq(engine.play_card(uid_e).ok, restored.play_card(uid_r).ok, "continue with play")
	else:
		t.eq(engine.end_turn().ok, restored.end_turn().ok, "continue with end_turn")
	t.eq(engine.get_state(), restored.get_state(), "state matches after post-restore action")
	engine.end_turn()
	restored.end_turn()
	t.eq(engine.get_state(), restored.get_state(), "state matches after post-restore end_turn and reshuffle")
	
	t.section("persistence: malformed snapshots")
	var before: Dictionary = restored.get_state()
	t.check(not restored.deserialize({}), "empty snapshot rejected")
	t.check(not restored.deserialize({"state": {"schema": 999}, "rng_state": "1", "rules": {}}), "wrong schema rejected")
	t.check(not restored.deserialize({"state": before, "rng_state": 123, "rules": {}}), "non-string rng_state rejected")
	t.eq(restored.get_state(), before, "rejected snapshot leaves state unchanged")
	t.eq(_new_engine().serialize(), {}, "serialize before start is empty")
	t.eq(_new_engine().deserialize({}), false, "deserialize before start rejected")
	
	t.section("persistence: victory, defeat and terminal state")
	var v := _new_engine()
	Fixture.start(v, ["strike", "strike", "strike", "strike", "strike"], "conditional", 9)
	v.battle_ended.connect(_on_battle_ended)
	for i in range(3):
		var uid: String = _first_playable(v)
		if uid != "":
			v.play_card(uid)
	t.eq(v.get_state()["actors"][1]["hp"], 2, "three strikes bring enemy 20 -> 2")
	var end_result: CardBattleResult = v.end_turn()
	t.eq(v.get_state()["winner"], -1, "enemy still alive after end_turn")
	var uid_v: String = _first_playable(v)
	var win_result: CardBattleResult = v.play_card(uid_v)
	t.check(win_result.ok, "killing blow succeeds")
	t.eq(v.get_state()["winner"], 0, "winner is player")
	t.check(t.has_event(win_result.events, "battle_end"), "battle_end event on killing blow")
	t.eq(_ended_count, 1, "battle_ended signal emitted once")
	t.eq(_ended_winner, 0, "battle_ended reports player")
	t.eq(v.get_result()["finished"], true, "get_result finished")
	t.eq(v.get_result()["winner_name"], "Tester", "winner name")
	t.eq(v.get_legal_actions(), [], "no legal actions after victory")
	var over: CardBattleResult = v.play_card("anything")
	t.eq(over.code, CardBattleEngine.ERR_BATTLE_OVER, "play after victory -> battle_over")
	over = v.end_turn()
	t.eq(over.code, CardBattleEngine.ERR_BATTLE_OVER, "end_turn after victory -> battle_over")
	t.eq(_ended_count, 1, "battle_ended not re-emitted")
	
	var lose := _new_engine()
	var lose_start := lose.start_battle({"seed": 5, "enemy_id": "poker", "player": {"name": "Tester", "max_hp": 1, "start_deck": ["strike"]}})
	t.check(lose_start.ok, "1 HP test starts")
	var lose_result: CardBattleResult = lose.end_turn()
	t.eq(lose.get_state()["winner"], 1, "enemy wins when player reaches 0")
	t.eq(lose.get_result()["finished"], true, "defeat is terminal")
	t.check(t.has_event(lose_result.events, "battle_end"), "defeat battle_end event")
	t.eq(lose.get_state()["actors"][0]["hp"], 0, "HP clamps at zero")
	
	t.section("persistence: battle log cap")
	var capped := _new_engine()
	Fixture.start(capped, ["strike", "strike", "strike"], "sparring", 1, {"max_log": 3})
	var uid_c: String = _first_playable(capped)
	if uid_c != "":
		capped.play_card(uid_c)
	capped.end_turn()
	t.check((capped.get_state()["log"] as Array).size() <= 3, "log never exceeds max_log")
