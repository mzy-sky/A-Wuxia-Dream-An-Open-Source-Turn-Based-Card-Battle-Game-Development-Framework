extends SceneTree

## Run:  godot --headless --path . --script res://examples/demo_battle.gd
##
## A tiny autonomous demonstration. It shows the recommended integration loop:
## create content -> create engine -> connect signals -> start_battle ->
## call play_card / end_turn -> read the structured result and state.


func _init() -> void:
	var DemoContent := preload("res://examples/demo_content.gd")
	var content := CardBattleContent.from_dict(DemoContent.build())
	var errors: Array = content.validate()
	if not errors.is_empty():
		for err in errors:
			print("[content] ", err)
		quit(1)
		return

	var engine := CardBattleEngine.new(content)
	var event_count := {"value": 0}
	engine.event_emitted.connect(func(_event: Dictionary) -> void: event_count["value"] += 1)
	engine.battle_ended.connect(func(winner: int) -> void: print("[signal] battle_ended winner=", winner))

	var started: CardBattleResult = engine.start_battle(DemoContent.start_config(20260101))
	if not started.ok:
		print("[start] ", started.code, ": ", started.message)
		quit(1)
		return
	print("[start] seed=", engine.get_state().get("seed"), " enemy=", engine.get_enemy_intent().get("name"))

	# Simple greedy bot: play the first affordable card, otherwise end the turn.
	var actions_taken: int = 0
	while not engine.is_battle_over() and actions_taken < 240:
		actions_taken += 1
		var state: Dictionary = engine.get_state()
		if actions_taken <= 8:
			print("[turn %d] HP %d/%d vs %d/%d | energy %d | hand %d" % [
				state["round"], state["actors"][0]["hp"], state["actors"][0]["max_hp"],
				state["actors"][1]["hp"], state["actors"][1]["max_hp"],
				state["actors"][0]["energy"], state["actors"][0]["hand"].size()])
		var playable: Array = engine.get_playable_card_uids()
		if not playable.is_empty():
			var result: CardBattleResult = engine.play_card(str(playable[0]))
			if not result.ok:
				print("[error] play_card ", result.code, ": ", result.message)
		else:
			var ended: CardBattleResult = engine.end_turn()
			if not ended.ok:
				print("[error] end_turn ", ended.code, ": ", ended.message)

	var final_state: Dictionary = engine.get_state()
	print("[end] actions=", actions_taken, " rounds=", final_state["round"], " winner=", final_state["winner"], " events=", event_count["value"])
	for line in final_state["log"].slice(-8):
		print("  | ", line)
	print("[demo] OK")
	quit(0)
