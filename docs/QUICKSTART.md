# Quickstart

This walkthrough takes about ten minutes: run the bundle, make a small content pack, start a battle and drive it from GDScript. It assumes Godot 4.8 is on your PATH as `godot` (on Windows use the full path to `godot.windows.opt.tools.64.exe`).

## 1. Run the shipped demo

```bash
git clone https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework.git
cd A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://examples/demo_battle.gd
```

Expected: `SUMMARY: 341 PASS, 0 FAIL` / `RESULT: ALL PASS`, then a short log ending in `[demo] OK`. Read `examples/demo_content.gd` (a 34-HP Cinder Golem and ten generic cards) and `examples/demo_battle.gd` (greedy bot loop).

The demo project lives at the repository root only for convenience. In your own project you only need the `addons/card_battle_framework/` folder.

## 2. Copy the library into your project

Copy `addons/card_battle_framework/` into your game's `addons/` directory (or keep it directly at `res://addons/card_battle_framework/`). Then let Godot rescan scripts (Project → Reload Current Project or `--import`). The classes become globals:

`CardBattleContent`, `CardBattleEngine`, `CardBattleConditions`, `CardBattleDirector`, `CardBattleResult`, `CardBattleStatuses`.

No autoload and no editor plugin is needed. If you prefer explicit preloads, `preload("res://addons/card_battle_framework/core/card_battle_engine.gd")` works too.

## 3. Write a content pack

A content pack is a Dictionary. Here is a complete two-card, one-enemy example:

```gdscript
extends RefCounted

static func build() -> Dictionary:
    return {
        "id": "tutorial_pack",
        "rules": {"draw_per_turn": 5, "hand_limit": 10, "max_energy": 3, "max_log": 40},
        "cards": {
            "strike": {"name": "Strike", "type": "attack", "cost": 1,
                        "effects": [{"op": "damage", "value": 6}]},
            "guard":  {"name": "Guard", "type": "skill", "cost": 1,
                        "effects": [{"op": "block", "value": 5}]},
            "jab":    {"name": "Jab", "type": "attack", "cost": 0,
                        "effects": [{"op": "damage", "value": 2, "hits": 2}]},
            "hex":    {"name": "Hex", "type": "skill", "cost": 1,
                        "effects": [{"op": "apply_status", "status": "weak", "value": 2}]},
        },
        "enemies": {
            "training_guard": {
                "name": "Training Guard", "max_hp": 24,
                "intents": {
                    "swing": {"name": "Swing", "effects": [{"op": "damage", "value": 5}]},
                    "brace": {"name": "Brace", "effects": [{"op": "block", "value": 4}]},
                    "slam":  {"name": "Slam", "effects": [{"op": "damage", "value": 9}]},
                },
                "pattern": ["swing", "brace"],
                "specials": [
                    {"intent": "slam", "when": [{"check": "hp_below_percent", "side": "self", "percent": 40}]},
                ],
            },
        },
    }
```

Rules reference: [CONTENT_SCHEMA.md](CONTENT_SCHEMA.md). The most common mistake is putting statuses/ops in the wrong place: `effects` is always an Array; `when` is evaluated per effect (not per card); `play_conditions` is a card-level condition set checked before paying.

## 4. Create the engine and start a battle

```gdscript
var TutorialContent = preload("res://my_content.gd")  # the file above

func make_battle() -> void:
    var content := CardBattleContent.from_dict(TutorialContent.build())
    var errors := content.validate()
    if not errors.is_empty():
        for e in errors:
            push_error(e)
        return

    var engine := CardBattleEngine.new(content)
    engine.state_changed.connect(_on_state_changed)
    engine.event_emitted.connect(_on_event)
    engine.battle_ended.connect(_on_battle_ended)

    var result := engine.start_battle({
        "seed": 42,
        "enemy_id": "training_guard",
        "player": {
            "name": "Apprentice",
            "max_hp": 40,
            "start_deck": ["strike", "strike", "strike", "guard", "guard", "jab", "jab", "hex"],
        },
    })
    if not result.ok:
        push_error("%s: %s" % [result.code, result.message])
        return
    _on_state_changed(engine.get_state())
```

`start_battle()` accepts the config dictionary described above. Seeded battles are fully reproducible; omit `seed` for a randomised battle (the chosen seed is written to `state.seed`).

## 5. Render the state and respond to clicks

```gdscript
func _on_state_changed(state: Dictionary) -> void:
    var view := engine.get_view(0)        # opponent piles hidden, counts exposed
    var me: Dictionary = view["actors"][0]
    var foe: Dictionary = view["actors"][1]
    hp_label.text = "%d / %d" % [me["hp"], me["max_hp"]]
    enemy_hp_label.text = "%d / %d" % [foe["hp"], foe["max_hp"]]
    energy_label.text = str(me["energy"])
    intent_label.text = "%s — about %d damage" % [view["enemy_intent"]["name"], view["enemy_intent"]["damage_estimate"]]

    # Rebuild the hand UI. Each item has uid/id/cost; description is in content.get_card(id).
    for card in me["hand"]:
        var definition := engine.content.get_card(card["id"])
        add_card_button(card["uid"], definition["name"], card["cost"], definition["description"])

    # Optional: only show playable cards as enabled.
    var playable := engine.get_playable_card_uids()
    for uid in playable:
        set_card_enabled(uid, true)

func _on_card_pressed(card_uid: String) -> void:
    var result := engine.play_card(card_uid)
    if not result.ok:
        match result.code:
            "not_enough_energy": toast("Not enough energy.")
            "card_unplayable": toast("This card's play condition is not met.")
            _: toast(result.message)

func _on_end_turn_button() -> void:
    var result := engine.end_turn()
    if not result.ok:
        toast(result.message)
```

You never mutate the state dictionary returned by `get_state()`/`get_view()` — every change goes through an action. After each action, `state_changed` fires again with the new snapshot.

## 6. React to events

`event_emitted` receives every fact in order. The most useful ones for juice/UX:

```gdscript
func _on_event(event: Dictionary) -> void:
    match event["type"]:
        "damage":
            show_damage_float(event["target"], event["hp_loss"], event["blocked"])
        "block_gained":
            show_block_float(event["side"], event["amount"])
        "status_changed":
            flash_status(event["side"], event["status"])
        "card_played":
            show_card_rip(event["card_name"])
        "battle_end":
            show_victory_or_defeat(event["winner"])
```

The full event field table is in [API_REFERENCE.md](API_REFERENCE.md#events). The same events are also on `result.events` for the action call.

## 7. Save and resume

```gdscript
var snapshot: Dictionary = engine.serialize()
var json: String = JSON.stringify(snapshot)

# later...
var restored := CardBattleEngine.new(content)  # same content
if restored.deserialize(JSON.parse_string(json)):
    restored.state_changed.connect(_on_state_changed)
    _on_state_changed(restored.get_state())
```

The snapshot includes the RNG cursor, so subsequent shuffles are identical to the uninterrupted run. `deserialize()` is silent by design: connect your signals and refresh the UI yourself. Malformed snapshots return `false` without changing existing state.

## 8. Tests and CI

Run the tests after every rule/content change:

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

To add your own content to a test, use `CardBattleContent.from_dict(your_data).validate()` and assert it is empty before testing the engine with known seeds/decks. The bundled tests are deterministic; their deck/draw conventions make it easy to construct a known hand (a deck of exactly 5 cards drawn with `draw_per_turn = 5` puts every card in hand regardless of shuffle order).

## Where to go next

- [CONTENT_SCHEMA.md](CONTENT_SCHEMA.md) — all effect ops, conditions and status rules.
- [ARCHITECTURE.md](ARCHITECTURE.md) — turn ordering, invariants, extension points.
- [API_REFERENCE.md](API_REFERENCE.md) — every method, signal and event field.
- [examples/demo_content.gd](../examples/demo_content.gd) / [examples/demo_battle.gd](../examples/demo_battle.gd) — a complete working example.
