# API Reference

All public classes live in `addons/card_battle_framework/core/` and are globals via `class_name`. Types are Godot 4.8 GDScript types. The `CardBattle` prefix is intentional and avoids collisions with game classes.

## CardBattleEngine

`class_name CardBattleEngine extends RefCounted`

### Construction

`CardBattleEngine.new(content: CardBattleContent = null) -> CardBattleEngine`

Pass a validated content pack, or assign `engine.content` before calling `start_battle()`. The engine owns private state; it has no scene-tree dependencies and can be used in a command-line tool script.

### Signals

| Signal | Payload | When |
|---|---|---|
| `battle_started(snapshot)` | state copy | after successful setup; emitted after `state_changed` |
| `state_changed(snapshot)` | state copy | after every successful start/play/end action |
| `event_emitted(event)` | event copy | once per event in the order of `CardBattleResult.events` |
| `battle_ended(winner)` | 0 or 1 | exactly once when a winner is first decided |
| `logged(line)` | String | whenever a line is appended to `state.log` |

### Actions

#### `start_battle(config: Dictionary = {}) -> CardBattleResult`

Validates content and config, builds the player's deck, shuffles with the battle seed, chooses the opening enemy intent and starts round 1. Existing state is replaced only when the start succeeds. Required config: `player {max_hp, start_deck, name?, max_energy?}` and `enemy_id`; optional `seed` and `rules`. See [CONTENT_SCHEMA.md](CONTENT_SCHEMA.md#battle-setup-configuration).

Common failures: `not_configured`, `invalid_content`, `invalid_config`. For validation failures `result.data.errors` is an Array of messages.

#### `play_card(card_uid: String) -> CardBattleResult`

Plays a card from the player's hand. Requires: battle started, no winner, `active_side == 0` (i.e. `CardBattleEngine.PLAYER`), uid present, enough energy and `play_conditions` passing.

Success emits `card_played` followed by effect events and a discard/exhaust event. Failure codes: `not_started`, `battle_over`, `not_your_turn`, `card_not_found`, `not_enough_energy`, `card_unplayable`. No mutation happens on failure.

#### `end_turn() -> CardBattleResult`

Discards the player's hand, decays Weak/Vulnerable, resolves the enemy's intent and loops to the player's next actionable turn (or ends the battle). Same initial guard failures as `play_card`. Even when a stunned player skips a turn, the call eventually returns with `active_side == 0` or a winner.

### Queries

| Method | Notes |
|---|---|
| `get_state() -> Dictionary` | Deep copy of the authoritative state; safe to mutate/JSON-serialize |
| `get_view(side: int = PLAYER) -> Dictionary` | UI copy; hides the other side's piles and adds `*_count` fields |
| `get_playable_card_uids() -> Array` | Uids that would pass play checks right now |
| `get_legal_actions() -> Array` | `[{"action": "play_card", "card_uid", "card_id", "cost"}, ..., {"action": "end_turn"}]`; empty when it is not the player's turn or the battle is over |
| `can_play_card(card_uid: String) -> bool` | Convenience wrapper around the same check |
| `is_battle_over() -> bool` | `winner != -1` |
| `get_enemy_intent() -> Dictionary` | Deep copy of the current intent snapshot (includes `damage_estimate`) |
| `get_result() -> Dictionary` | `{finished: bool, winner: -1/0/1, winner_name: String, round: int}` |

### Persistence

`serialize() -> Dictionary` returns `{}` before a battle starts; otherwise `{"schema": 1, "state": ..., "rules": ..., "rng_state": "<decimal string>"}`. `deserialize(snapshot: Dictionary) -> bool` validates the shape, restores state and the RNG cursor, and returns false without changes if malformed. Use the same content as the source; no content hash is checked. Does not emit signals. Integer-valued JSON numbers are normalised back to int. See [ARCHITECTURE.md](ARCHITECTURE.md#determinism-serialization-and-replay).

### Constants

`API_VERSION = 1`, `STATE_SCHEMA = 1`, `PLAYER = 0`, `ENEMY = 1`, `WINNER_NONE = -1`.

Result codes:

| Constant | Value | Meaning |
|---|---|---|
| `ERR_NOT_CONFIGURED` | `not_configured` | No content supplied |
| `ERR_INVALID_CONTENT` | `invalid_content` | `content.validate()` returned errors |
| `ERR_INVALID_CONFIG` | `invalid_config` | Bad player/enemy/seed/rules |
| `ERR_NOT_STARTED` | `not_started` | Play/end before `start_battle` |
| `ERR_BATTLE_OVER` | `battle_over` | Winner already decided |
| `ERR_NOT_YOUR_TURN` | `not_your_turn` | Not the player's action window |
| `ERR_CARD_NOT_FOUND` | `card_not_found` | Uid not in the player's hand |
| `ERR_NOT_ENOUGH_ENERGY` | `not_enough_energy` | Card cost exceeds current energy |
| `ERR_CARD_UNPLAYABLE` | `card_unplayable` | `play_conditions` not met |

## CardBattleResult

`class_name CardBattleResult extends RefCounted`

| Member | Type | Meaning |
|---|---|---|
| `ok` | bool | Action succeeded |
| `code` | String | Stable failure code (empty on success) |
| `message` | String | Human-readable diagnostic (English; UI may map `code` to local text) |
| `events` | Array | Ordered JSON-friendly events for this action |
| `data` | Dictionary | Extra data; validation failures put `errors: Array` here |

Static constructors `CardBattleResult.success(events = [], data = {})` / `failure(code, message, data = {})`; `to_dict()` returns a deep, JSON-friendly copy.

## CardBattleContent

`class_name CardBattleContent extends RefCounted`

| Member | Default | Notes |
|---|---|---|
| `content_id: String` | `""` | From top-level `id` / `content_id` |
| `cards: Dictionary` | `{}</BT> | Normalized card definitions by id |
| `enemies: Dictionary` | `{}</BT> | Normalized enemy definitions by id |
| `rules: Dictionary` | defaults | draw_per_turn 5, hand_limit 10, max_energy 3, max_log 40 |

`CardBattleContent.from_dict(raw: Dictionary) -> CardBattleContent` normalizes keys and defaults without hiding invalid shapes. `validate() -> Array` returns all human-readable schema errors (empty = valid); `is_valid() -> bool`; `get_card(id)`/`get_enemy(id)` return deep copies (or `{}`). Constants: `SCHEMA_VERSION`, `DEFAULT_RULES`, `EFFECT_OPS`, `TARGET_TOKENS`, `ADD_CARD_DESTINATIONS`.

## CardBattleConditions

`class_name CardBattleConditions extends RefCounted` (all static)

- `evaluate(when: Variant, state: Dictionary, actor: int, target: int = -1) -> bool` — evaluates null/dict/array condition sets; invalid shapes return false.
- `normalize(when) -> Array` — null → `[]`, Dictionary → `[d]`, Array → as-is.
- `resolve_side(token, actor, target = -1) -> int` — `self/actor` → actor; `enemy/opponent` → 1−actor; `target` → target if valid else opponent; numeric 0/1 (any nonzero → 1).
- `SUPPORTED_CHECKS` — the 10 built-in check names.

See [CONTENT_SCHEMA.md](CONTENT_SCHEMA.md#conditions) for every check.

## CardBattleDirector

`class_name CardBattleDirector extends RefCounted` (all static)

- `choose_initial(enemy, state) -> Dictionary` — resets cursor/last id and chooses the opening intent.
- `choose_next(enemy, state) -> Dictionary` — specials first (skipping `enemy_last_intent_id`), then next pattern id; advances `enemy_pattern_index` only on a pattern pick.
- `build_intent(intent_id, enemy, state) -> Dictionary` — deep snapshot `{id, name, description, effects, damage_estimate}`; `{}</BT> for unknown id.
- `estimate_damage(intent, state, actor = 1) -> int` — best-effort attack total after Strength/Weak/Vulnerable and `hits`; ignores `when` and Block.

## CardBattleStatuses

`class_name CardBattleStatuses extends RefCounted` (all static)

Constants: `STRENGTH`, `WEAK`, `VULNERABLE`, `POISON`, `REGEN`, `STUN`, `ORDER`, `DEBUFFS`, `LABELS`, `DESCRIPTIONS`. Methods: `defaults() -> Dictionary` (all zeroes), `is_known(id)`, `display_name(id)`, `description(id)`. Rules and decay schedule: [CONTENT_SCHEMA.md](CONTENT_SCHEMA.md#built-in-statuses).

## State reference

`get_state()` top level:

| Key | Type | Meaning |
|---|---|---|
| `schema` | int | 1 |
| `seed` | int | Battle seed |
| `round` | int | Starts 1; player-turn counter |
| `active_side` | int | 0 when the player may act |
| `winner` | int | −1, 0 or 1 |
| `enemy_id` | String | Key in `content.enemies` |
| `actors` | Array[2] | `[player, enemy]`, same shape |
| `enemy_intent` | Dictionary | Current intent snapshot; may be empty for a custom/intent-less snapshot |
| `enemy_pattern_index` | int | Cursor into `pattern` (starts −1) |
| `enemy_last_intent_id` | String | Last executed intent id |
| `next_uid` | int | Counter for new card instance uids |
| `log` | Array[String] | Newest last; capped at `rules.max_log` |

Actor fields: `name, hp, max_hp, block, energy, max_energy, statuses, hand, draw_pile, discard_pile, exhaust_pile, cards_played_this_turn, tags_played_this_turn`. Card instance: `{uid, id, cost}`. `get_view(side)` additionally sets `viewer`; hidden opponent actors have all four piles emptied and `*_count` fields added.

## Events

Every event has `type`. Additional fields:

| `type` | Fields |
|---|---|
| `turn_start` | `side, round` |
| `turn_end` | `side` |
| `stun_skipped` | `side` |
| `card_drawn` | `side, card_uid, card_id` |
| `shuffle` | `side, count, from_discard: true` |
| `energy_changed` | `side, value, delta` |
| `card_played` | `side, card_uid, card_id, card_name, cost, energy_after` |
| `damage` | `source, actor, target, amount, blocked, hp_loss, hp_after, block_after, hit_index, hit_count, ignore_block`; optional `card_id, card_name, intent_id, intent_name` |
| `block_gained` | `side, amount, block_after, actor` |
| `heal` | `side, amount, healed, hp_after, source` |
| `status_changed` | `side, status, delta, value` |
| `status_cleared` | `side, status` |
| `card_discarded` / `card_exhausted` | `side, card_uid, card_id` |
| `card_added` | `side, card_uid, card_id, destination` |
| `hand_discarded` | `side, card_uids` (only if the hand was non-empty) |
| `enemy_action` | `side: 1, intent_id, intent_name` |
| `intent` | `side: 1, intent` (snapshot copy) |
| `battle_end` | `winner` |

`damage.source` is `"card"`, `"intent"`, `"poison"` or another context source; direct HP loss (lose_hp / poison) has `ignore_block: true` and `actor: -1`; direct HP loss also records `amount` and `blocked: 0`. `block_gained.actor` is the side that caused the gain (normally same as `side`). `heal.source` is `"regen"` for a regen tick, otherwise `""` or the context source.

## Call patterns

```gdscript
# A UI turn
for action in engine.get_legal_actions():
    if action["action"] == "play_card":
        var r: CardBattleResult = engine.play_card(action["card_uid"])
        if not r.ok:
            show_toast(r.code, r.message)
            break
        for ev in r.events:
            play_animation_for(ev)
    else:
        var r2: CardBattleResult = engine.end_turn()
        ...
```

Events are facts after the fact. If you need to show intent damage before acting, use `engine.get_enemy_intent().damage_estimate`. To drive your own AI, inspect `get_state()` and call only public actions.

## Versioning

The framework follows semantic versioning. v0.1.0 is pre-1.0; minor releases may adjust the API. `STATE_SCHEMA` version bumps whenever the snapshot state shape changes incompatibly; `API_VERSION` tracks the public surface.
