# Architecture

Card Battle Framework is a small, pure-logic Godot 4 library. This document explains the modules, state machine, ordering rules and invariants that implement the content schema in [CONTENT_SCHEMA.md](CONTENT_SCHEMA.md).

## Goals and non-goals

**Goals**

- A reliable battle core that can be embedded in any UI: scene-based, canvas, terminal or headless test.
- Deterministic, serializable battles (seeded RNG plus RNG cursor in the snapshot).
- Data-driven card/enemy definitions with validation and zero game-specific content.
- Failure-safe public actions: check first, mutate only on success.
- A readable codebase a developer can clone and extend for their own card game.

**Non-goals (v0.1.0)** — deliberately not included: art/audio, UI scenes, localization, account/profile or save files, deck building/meta progression, shop/forge/events, multiplayer protocol, multiple simultaneous enemies, custom status or effect plugins. These are game-layer concerns and belong outside this core.

## Module map

````
addons/card_battle_framework/core/
  card_battle_engine.gd      Public facade and state machine: turn flow, effects, damage, statuses, piles, snapshots, signals
  card_battle_content.gd     Normalized content pack + validator
  card_battle_conditions.gd  Declarative condition evaluator shared by effects and specials
  card_battle_director.gd    Deterministic enemy intent selector
  card_battle_result.gd      Result value object for every public action
  card_battle_statuses.gd    Built-in status ids, labels, descriptions, defaults
````

Dependencies point one way: Engine → (Content, Conditions, Director, Statuses, Result); Director → Conditions; Content → Statuses + Conditions; no module reaches into another's private fields, and nothing references the scene tree. Every class is `RefCounted`.

## State model

`engine.get_state()` returns a deep copy of a JSON-friendly Dictionary:

```text
{
  schema: 1,                 # state schema version
  seed: <int>,               # seed chosen for this battle (also stored when auto-randomised)
  round: <int>,              # starts at 1; increments when the player's turn begins
  active_side: 0|1,          # actor allowed to act when it is the player's turn (0)
  winner: -1|0|1,            # -1 while the battle is running
  enemy_id: "<id>",
  actors: [player_state, enemy_state],
  enemy_intent: {id, name, description, effects, damage_estimate},
  enemy_pattern_index: <int>,
  enemy_last_intent_id: "<id>",
  next_uid: <int>,           # next card uid suffix
  log: ["...", ...],         # newest last; capped at rules.max_log
}
```

Each actor:

```text
{
  name, hp, max_hp, block, energy, max_energy,
  statuses: {strength, weak, vulnerable, poison, regen, stun},   # non-negative ints
  hand: [card_instance, ...], draw_pile: [...], discard_pile: [...], exhaust_pile: [...],
  cards_played_this_turn: <int>, tags_played_this_turn: {tag: count},
}
```

A card instance is `{uid: "c0", id: "strike", cost: 1}`. `uid` is opaque, unique for the battle, and used by `play_card(uid)`. Definitions live in `content.cards[id]`.

The enemy side has the same actor shape (HP, block, statuses, empty piles) so UI code can iterate both sides uniformly. Enemies use intents, not a deck.

`get_view(side = 0)` returns a deep copy of the state with `viewer` set. For every other actor it replaces the four piles with empty arrays and adds `hand_count`, `draw_pile_count`, `discard_pile_count`, `exhaust_pile_count`. HP, Block, statuses and `enemy_intent` stay public. This is a presentation convenience, not a security boundary (the process owns all data); use the authoritative state for tests/analysis.

## Turn flow

### Starting a battle

1. Validate content (`content.validate()`) and config. On any error return `invalid_content` / `invalid_config` with `data.errors`; state is not touched.
2. Choose a seed (given, or random if omitted / −1); create a fresh `RandomNumberGenerator` and seed it.
3. Build both actors. Give each an empty hand/pile and six status counters set to zero.
4. Create card instances for `player.start_deck`, assign sequential uids `c0..cN`, shuffle the draw pile using the seeded RNG.
5. Choose the enemy's opening intent: specials first, otherwise pattern[0]. Append an `intent` event.
6. Begin turn 1 for the player (see below): reset block, tick statuses, draw, refill energy.
7. Emit events in order, then `state_changed`, `battle_started`, and (if somehow already over) `battle_ended``. Return `CardBattleResult.success(events)`.

### Beginning a turn (side S)

In exactly this order:

1. If S is the player: `round += 1`. Set `active_side = S`.
2. Reset S's `cards_played_this_turn` and `tags_played_this_turn`. Emit `turn_start` and write the round header to the log.
3. Set S's Block to 0.
4. Regen tick: if `regen > 0`, heal up to max HP, then `regen −= 1`.
5. Poison tick: if `poison > 0`, lose `poison` HP ignoring Block, decrement by 1; if HP reaches 0 declare the other side the winner and stop.
6. Stun: if `stun > 0`, decrement by 1, emit `stun_skipped`, run the turn end steps for S, and return `false` (S does not act).
7. Draw `draw_per_turn` cards for S (limited by `hand_limit`).
8. Set energy to `max_energy`; emit `energy_changed` if it changed.

### Playing a card (public action)

The player may only play on their turn with no winner. Checks run before any mutation: hand membership, energy cost, `play_conditions` (actor=0, target=1).

On success, in order:

1. Subtract cost, remove the card from hand.
2. Increment `cards_played_this_turn` and the tag counts for the card's `type` and `tags`. (Counters therefore already include the current card when its effects evaluate conditions.)
3. Emit `card_played`; write "X plays Y.".
4. Resolve `effects` in order, each after evaluating its `when`.
5. Move the card instance to `exhaust_pile` if `exhaust`, otherwise `discard_pile`; emit `card_exhausted` / `card_discarded`.
6. Emit events, `state_changed`, and (once) `battle_ended`` when a winner exists.

If any check fails, return a failure `CardBattleResult` with no events and no state change.

### Ending the player's turn

1. Discard the hand to `discard_pile` (event `hand_discarded` with uids).
2. Decay the ending side's Weak by 1, then Vulnerable by 1 (if > 0); clear per-turn counters; emit `turn_end`.
3. Run the enemy phase loop: for `next_side = enemy`, call begin-turn.
   - If the enemy died from poison or is stunned, the loop advances to the other side (player) without an enemy action. Stun is consumed in begin-turn.
   - If the enemy can act: execute the current intent (set `enemy_last_intent_id`; emit `enemy_action`; apply its effects), then end the enemy turn, then choose the next intent (emit `intent`), then begin the player's next turn (round increments).
   - If the player is stunned when their turn begins, the loop skips their turn and returns to the enemy turn; repeat until someone dies or the player gets an actionable turn.
4. If a winner exists, write the game-over line and return. Otherwise `active_side` is 0 and the player can act.

The loop has a defensive iteration guard; under normal content it ends because every skipped turn consumes one Stun stack or ends the battle.

### Damage resolution

For each hit of a `damage` effect, with attacker A and target T:

```text
raw = max(0, base + (Strength[A] if scale_with_strength else 0))
if Weak[A] > 0:        raw = floor(raw * 0.75)
if Vulnerable[T] > 0:  raw = floor(raw * 1.50)
```

Then, unless `ignore_block` is true: `blocked = min(Block[T], raw)`, `Block[T] -= blocked`, `hp_loss = min(HP[T], raw - blocked)`; otherwise `blocked = 0`, `hp_loss = min(HP[T], raw)`. HP is never negative. `lose_hp` bypasses all modifiers and Block: it removes up to `value` HP. Poison also uses this direct path.

A `damage` event is emitted for every hit with `amount` (post-mitigation raw), `blocked`, `hp_loss`, `hp_after`, `block_after`, `hit_index`/`hit_count`, `ignore_block`, `source`, `actor`, `target`, and context fields (`card_id`, `intent_id`, ...). If HP hits 0, a single `battle_end` event is appended and `winner` is set. Later effects/hits stop.

### Block, heal and statuses

- Block does not expire at the end of a turn; it is set to 0 at the start of its owner's next turn.
- Healing is capped at `max_hp`; the event reports actual `healed`.
- `apply_status` adds a delta to a stack (clamped at 0). `cleanse` sets listed built-in debuffs to 0 (defaults: weak, vulnerable, poison).
- Weak and Vulnerable decay by 1 at the end of their owner's turn (before the opponent acts). Poison, Regen and Stun tick/decay at the start of the owner's turn (order: Regen heal, Poison damage, Stun skip).
- Stun skips the whole turn: no draw, no energy refill, no action. It is consumed in begin-turn.

### Drawing and shuffling

- The top of the draw pile is the **last element** of `draw_pile` (`pop_back()`).
- Draw up to `count`; stop early at `hand_limit` or when both draw and discard are empty.
- If the draw pile is empty and discard is not, discard (deep copy) is shuffled into the draw pile by Fisher–Yates (i from n−1 down to 1, `j = rng.randi_range(0, i)`), then drawing continues. Emit `shuffle`.
- `add_card` creates new instances (fresh uid) into hand, draw-pile top (array end) or discard. If destination is hand and the hand is at the limit, those cards go to discard instead.

## Enemy director

`CardBattleDirector.choose_initial(enemy, state)` resets `enemy_pattern_index = -1` and clears `enemy_last_intent_id`, then chooses. `choose_next` continues.

- Specials are checked first in array order. A special is skipped if its intent equals `enemy_last_intent_id` or its `when` set fails. The context is actor = enemy (1), target = player (0) — `side:"self"` means the enemy, `side:"target"` means the player.
- Choosing a special does not move `enemy_pattern_index`.
- Otherwise the next existing pattern intent is selected with wraparound; the cursor is advanced.
- `build_intent` returns a deep snapshot (modifying it cannot modify content). `damage_estimate` is a best-effort total: for each damage effect it adds `floor</BT> values after the same Strength/Weak/Vulnerable formula using the current state, times `hits`. It ignores effect `when` conditions and current Block (Block is applied at execution time). It is documentation/UI candy; the authoritative result is the actual damage event.
- The current intent is always public in `state.enemy_intent`; `enemy_last_intent_id`` is only updated when the intent is actually executed.

## Determinism, serialization and replay

All randomness in the core comes from one `RandomNumberGenerator` owned by the engine (initial shuffle, discard reshuffles, nothing else). No wall clock, no hash-order iteration, no global RNG. With the same content, seed and action sequence, state and events are identical.

`engine.serialize()` returns `{"schema": 1, "state": ..., "rules": ..., "rng_state": "<decimal>"}`. `rng_state` is a string so 64-bit state survives JSON exactly. Use the same content instance (or equivalent content) on the destination engine, call `deserialize(snapshot)`, and continue. JSON turns all numbers into floats; `deserialize` restores integer-valued numbers so the restored state equals the original. `deserialize` rejects malformed schema/rng/rules shapes without touching existing state; it does not emit signals (connect before calling if you need initial UI refresh). `serialize()` before `start_battle` returns `{}`.

A replay can be built from the returned `events` or by recording the sequence of successful `play_card(uid)`/`end_turn` calls; because uids and shuffles are deterministic, re-running the recorded calls on the same seed/content reproduces the battle. A built-in replay recorder is a roadmap item.

## Signals, events and logging

The engine emits:

| Signal | Argument | When |
|---|---|---|
| `battle_started` | snapshot | after a successful setup (after `state_changed`) |
| `state_changed` | snapshot | after every successful action, including start (deep copy) |
| `event_emitted` | event | once for each event in the same order as `result.events` |
| `battle_ended` | winner (0 or 1) | exactly once when the winner is first decided |
| `logged` | line | whenever a line is appended to `state.log` (may occur before `state_changed`) |

A `CardBattleResult` has `ok`, `code`, `message`, `events`, `data`. On failure, `events` is empty and no state changes. `data.errors` holds validation details for `invalid_config`/`invalid_content`. Stable failure codes: `not_configured`, `invalid_content`, `invalid_config`, `not_started`, `battle_over`, `not_your_turn`, `card_not_found`, `not_enough_energy`, `card_unplayable`.

The event catalogue and per-event fields are listed in [API_REFERENCE.md](API_REFERENCE.md#events). Events are JSON-friendly dictionaries describing facts that already happened; they are not commands.

## Invariants

After any successful action (and in every snapshot):

- `0 <= hp <= max_hp`; `block >= 0`; `energy >= 0`; every status >= 0; `max_hp >= 1`.
- `winner` is −1 unless one actor's HP is 0; once a winner exists no public action can succeed.
- `active_side` is 0 after any successful player action (start / play_card / end_turn); `round >= 1`.
- Each card uid is unique among all piles; a card is in exactly one zone (hand, draw, discard, exhaust). `next_uid` is greater than every existing uid suffix.
- `enemy_intent` references an intent id that exists unless a malformed snapshot was deserialized.
- A failed action returns `ok == false` and leaves every field of `get_state()` byte-for-byte equal (i.e. `state == before`).
- `get_state()` / `get_view()` return fresh deep copies: callers can mutate them without affecting the engine.
- `state.log` length never exceeds `rules.max_log`; the newest line is last.

## Extending

Good ways to build on the core without touching it:

- **New cards/enemies/patterns/specials** — pure data. See the schema and demo.
- **New presentation** — subscribe to `state_changed` / `event_emitted`; render from `get_view(0)`; map `result.code` to your own error text/localization.
- **New rules via content** — compose existing effects/conditions; most roguelike deckbuilder cards can be expressed with damage/block/heal/status/draw/energy/cleanse/lose_hp/add_card + when.
- **New effect operation** — add the op string to `CardBattleContent.EFFECT_OPS` and its field validation in `_validate_effect`, add the handler branch in `CardBattleEngine._apply_effect`, then add tests. Ops receive `(ef, actor, target, events, ctx)` and use `_deal_damage`/`_lose_hp_direct`/`_add_status`/`_draw_cards` helpers.
- **New condition** — add to `CardBattleConditions.SUPPORTED_CHECKS` and `_evaluate_one`, plus `CardBattleContent._validate_conditions` and tests.
- **New status** — add to `CardBattleStatuses.ORDER`/labels/descriptions, initialize in `defaults()`, then implement its tick in `_begin_turn`/`_finish_turn` or damage calculation. Update validator tests.

For these code-level extensions, fork or vendor the six files; the API surface is deliberately small and there is no dynamic plugin registry yet.

## Complexity

With `N` cards in a deck, `H` cards in hand and `E` effects per card: `start_battle` is O(N); `play_card` is O(H + E + hits); `end_turn` is O(N + E) depending on draws/recycles. Snapshots deep-copy state and are O(total cards + logs). Everything fits comfortably in a few hundred KB of memory for a typical 10–50 card deck.

## License

MIT — see [LICENSE](../LICENSE).
