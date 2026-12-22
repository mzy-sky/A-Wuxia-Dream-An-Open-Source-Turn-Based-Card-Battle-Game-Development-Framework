# Card Battle Framework

**A focused, data-driven, turn-based card battle core for Godot 4.**

[![CI](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/actions/workflows/ci.yml/badge.svg)](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

> **Reference game:** [A Wuxia Dream](https://github.com/mzy-sky/A-Wuxia-Dream) — the complete open-source pixel wuxia deckbuilder built on the same battle design (Windows & Android, Godot 4, MIT). See its [README](https://github.com/mzy-sky/A-Wuxia-Dream#readme) and [v2.0.0 release](https://github.com/mzy-sky/A-Wuxia-Dream/releases/tag/v2.0.0).

Card Battle Framework is the reusable battle logic layer extracted from the development of a commercial-style deckbuilder, then cleaned up for other game developers. It contains **only the core rules, data schema, validation and engine services** — no game cards, enemies, heroes, story, art, audio, UI screens, economy, progression, save-profile, networking or other game-specific content.

> 中文简介见 [README.zh-CN.md](README.zh-CN.md)。

## Why use it?

- **Pure, testable core.** Every class extends `RefCounted`; there is no scene tree, autoload, singleton or asset dependency. Run battles in a tool script, a server-side simulation or a UI screen.
- **Data-driven.** Cards and enemies are plain Dictionaries you own. A validator reports schema mistakes before a battle starts.
- **Deterministic and resumable.** A seed fully determines shuffles; `serialize()` stores state plus the RNG cursor and round-trips safely through JSON.
- **Encapsulated.** Callers mutate the battle only through `play_card()`, `end_turn()` and `start_battle()`. Failed actions never change state; `get_state()` returns a deep copy; `get_view(side)` hides the opponent's private piles.
- **Expressive card design.** 9 effect operations, declarative conditions, multi-hit attacks, status stacks, conditional play requirements, exhaust and added cards.
- **Enemy intent director.** Cycling intent patterns plus condition-driven specials, with a best-effort damage preview.
- **Signals and structured events.** Every action returns a `CardBattleResult` and emits JSON-friendly events for UI, logging or analytics.
- **MIT licensed, zero dependencies.** Copy one folder; read a handful of small files.

## Requirements

- Godot **4.8** (GDScript 2.0). No editor plugin, autoload, external package or native extension is required.
- The repository includes a minimal `project.godot` only so you can run the tests and demo headlessly.

## Try it in one minute

```bash
git clone https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework.git
cd A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework

godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://examples/demo_battle.gd
```

The demo runs an automated 34-HP Golem encounter with the generic content in `examples/demo_content.gd` and prints a short battle log.

## Use the framework in your project

Copy `addons/card_battle_framework/` into your Godot project, then:

```gdscript
extends Control

const DemoContent = preload("res://examples/demo_content.gd") # your content
var engine: CardBattleEngine

func _ready() -> void:
    var content := CardBattleContent.from_dict(DemoContent.build())
    content.validate() # Array[String] of human-readable errors; empty = valid
    engine = CardBattleEngine.new(content)
    engine.state_changed.connect(_on_state_changed)
    engine.event_emitted.connect(_on_event)
    engine.battle_ended.connect(_on_battle_ended)

    var started := engine.start_battle({
        "seed": 20260101,
        "enemy_id": "cinder_golem",
        "player": {
            "name": "Duelist",
            "max_hp": 48,
            "start_deck": ["strike", "strike", "guard", "venom_cut", "insight"],
        },
    })
    if not started.ok:
        push_error("%s: %s" % [started.code, started.message])
        return
    _on_state_changed(engine.get_state())

func _on_card_clicked(card_uid: String) -> void:
    var result := engine.play_card(card_uid)   # check result.ok / result.code
    if not result.ok:
        push_warning(result.message)

func _on_end_turn_pressed() -> void:
    var result := engine.end_turn()
    if not result.ok:
        push_warning(result.message)

func _on_state_changed(state: Dictionary) -> void:
    var view := engine.get_view(0)             # opponent private piles hidden
    # Render hand from view.actors[0].hand, HP, statuses, enemy_intent, log...

func _on_event(event: Dictionary) -> void:
    pass # e.g. float damage numbers for {"type": "damage", ...}

func _on_battle_ended(winner: int) -> void:
    pass # 0 = player, 1 = enemy
```

Useful calls for a UI: `engine.get_legal_actions()` (array of `{action:"play_card", card_uid, card_id, cost}` and `{action:"end_turn"}`), `engine.get_playable_card_uids()`, `engine.get_enemy_intent()`, `engine.get_result()`, `engine.is_battle_over()`.

## What is in the box

| Module | Responsibility |
|---|---|
| `CardBattleEngine` | Public facade: lifecycle, state machine, effects, statuses, piles, signals, snapshots |
| `CardBattleContent` | Normalized content pack and deterministic validation errors |
| `CardBattleConditions` | Declarative checks for effects and enemy specials |
| `CardBattleDirector` | Enemy intent pattern cursor, conditional specials, damage estimation |
| `CardBattleResult` | `ok`/`code`/`message`/`events`/`data` value object used by every action |
| `CardBattleStatuses` | Built-in status ids, labels, descriptions and defaults |

Content lives in **your** project (`CardBattleContent.from_dict(your_data)`), never in the framework. The repository's demo/test content is generic sample data, not game content.

### Built-in rules at a glance

- 1v1 duel: player side 0 uses a deck; enemy side 1 follows intent patterns.
- Turn start order: reset Block → Regen tick → Poison tick → Stun skip → draw `draw_per_turn` cards → refill Energy.
- Draw pile top is the end of the array; an empty draw pile is refilled from the discard pile and reshuffled with the seeded RNG. Drawing stops at `hand_limit`.
- Attack damage: `max(0, base + Strength)`, then `floor(×0.75)` if attacker is Weak, then `floor(×1.5)` if target is Vulnerable; Block absorbs the result unless `ignore_block` is set.
- Weak and Vulnerable decay by 1 at the end of their owner's turn. Poison/Regen tick and decay at the start of their owner's turn. Stun skips one turn.
- `exhaust` cards go to the exhaust pile after resolving; all other played cards go to discard. `add_card` can put a new card instance into hand, draw pile top or discard.
- See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the exact state machine, event catalogue and invariants.

## Content schema in 30 seconds

```gdscript
{
    "cards": {
        "strike": {"name": "Strike", "type": "attack", "cost": 1,
                    "effects": [{"op": "damage", "value": 6}]},
        "guard":  {"name": "Guard", "type": "skill", "cost": 1,
                    "effects": [{"op": "block", "value": 5}]},
        "venom":  {"name": "Venom Cut", "type": "attack", "cost": 1,
                    "effects": [{"op": "damage", "value": 3},
                                {"op": "apply_status", "status": "poison", "value": 3}]},
    },
    "enemies": {
        "golem": {
            "name": "Cinder Golem", "max_hp": 34,
            "intents": {
                "smash": {"name": "Smash", "effects": [{"op": "damage", "value": 5}]},
                "shell": {"name": "Shell", "effects": [{"op": "block", "value": 5},
                                                          {"op": "apply_status", "status": "strength", "value": 1}]},
                "inferno": {"name": "Inferno", "effects": [{"op": "damage", "value": 8}]},
            },
            "pattern": ["smash", "shell"],
            "specials": [{"intent": "inferno", "when": [{"check": "hp_below_percent", "side": "self", "percent": 50}]}],
        },
    },
}
```

Full semantics for all 9 effect operations and 10 condition checks: [docs/CONTENT_SCHEMA.md](docs/CONTENT_SCHEMA.md).

## Documentation

| Document | Read it for |
|---|---|
| [docs/QUICKSTART.md](docs/QUICKSTART.md) | Build your first content pack and a tiny battle loop |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Module map, state machine, exact ordering and invariants |
| [docs/CONTENT_SCHEMA.md](docs/CONTENT_SCHEMA.md) | Every field, operation, condition and validation rule |
| [docs/API_REFERENCE.md](docs/API_REFERENCE.md) | Classes, methods, signals, result codes, state/event reference |
| [docs/SECURITY_AUDIT.md](docs/SECURITY_AUDIT.md) | What was removed from the private game project and how the public tree is scanned |
| [SECURITY.md](SECURITY.md) | Reporting vulnerabilities privately |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Development workflow and pull request expectations |
| [CHANGELOG.md](CHANGELOG.md) | Version history |

## Testing

The core has **341 assertions** across 6 suites (content validation, conditions, enemy director, setup/turn flow, effects/statuses, persistence/endgame), all running headlessly with the real Godot 4.8 parser and runtime.

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd   # SUMMARY: 341 PASS, 0 FAIL
godot --headless --path . --script res://examples/demo_battle.gd # [demo] OK
```

The CI workflow runs import, the test suite and the demo on every push and pull request. Tests are deterministic (fixed seeds) and need no network, display or audio device.

## Design principles

1. **A battle engine, not a game.** No plot, characters, art, audio, shop, forging, gacha or account state is included.
2. **Callers own content; the engine owns rules.** Content is validated data; rules are fixed and documented so behavior is reproducible.
3. **No partial mutations.** Every public action performs all checks before changing state; a failure returns a `CardBattleResult` with a stable `code` and leaves state untouched.
4. **Copy out, not references.** `get_state()` returns a deep copy; returned states cannot corrupt the engine.
5. **Small surface, clear ownership.** Three actions (`start_battle`, `play_card`, `end_turn`), one result shape, one deterministic RNG stream.
6. **Accessibility of source.** Six small GDScript files, typed signatures, doc comments, no code generation or hidden magic.

## Out of scope / roadmap

This v0.1.0 intentionally ships a **solid core**, not an editor. Natural next steps: a custom effect-operation registry, multi-enemy targeting, localization keys for generated log text, a replay recorder, and sample UI adapters. See [CHANGELOG.md](CHANGELOG.md) and open an issue to discuss priorities.

## Ecosystem

- **[A Wuxia Dream](https://github.com/mzy-sky/A-Wuxia-Dream)** — the complete game: source, original art/audio, full UI and data, plus Windows/Android releases. It is the reference implementation this framework was extracted from.
- **Card Battle Framework** — this repository: the reusable, content-free battle core with 341 tests and docs. Both are MIT-licensed and link to each other.

## License

[MIT](LICENSE) © 2026 MZY. Use it commercially or privately; attribution is appreciated. The framework source is original work and contains no third-party art, audio, fonts, or game-specific content.
