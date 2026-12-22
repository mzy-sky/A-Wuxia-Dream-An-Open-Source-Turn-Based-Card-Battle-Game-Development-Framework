# card_battle_framework

Godot 4 library for data-driven turn-based card battles.

**Install:** copy this folder into your project's `addons/` directory and let Godot rescan. No autoload or editor plugin is required. Global classes:

- `CardBattleEngine` — public battle facade
- `CardBattleContent` — validated content pack
- `CardBattleResult` — action result value object
- `CardBattleConditions`, `CardBattleDirector`, `CardBattleStatuses` — rules helpers

Minimal usage:

```gdscript
var content := CardBattleContent.from_dict(data)
var engine := CardBattleEngine.new(content)
engine.state_changed.connect(_on_state)
engine.start_battle({"seed": 42, "enemy_id": "golem", "player": {"max_hp": 40, "start_deck": ["strike", "guard"]}})
engine.play_card(uid)
engine.end_turn()
```

See the repository `README.md` and `docs/` for the full guide, content schema and API reference.

License: MIT.
