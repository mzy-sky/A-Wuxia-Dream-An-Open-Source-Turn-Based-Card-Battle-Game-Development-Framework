# Content Schema

A content pack is a plain `Dictionary` of cards and enemies, normalised and validated by `CardBattleContent.from_dict()`. Fields not described here are preserved but ignored by the core engine.

## Top level

```gdscript
{
    "id": "my_content",                 # optional string label
    "rules": { ... },                   # optional; overrides sensible defaults
    "cards": { "<card_id>": { ... } },  # required, at least one
    "enemies": { "<enemy_id>": { ... } } # required, at least one
}
```

### Rules

| Key | Default | Meaning |
|---|---:|---|
| `draw_per_turn` | 5 | Cards drawn at the start of each side's turn (subject to hand limit) |
| `hand_limit` | 10 | Maximum hand size for drawing and `add_card` (overflow goes to discard) |
| `max_energy` | 3 | Default energy refilled at the start of each turn; player may override with `player.max_energy` |
| `max_log` | 40 | Maximum entries in `state.log` (oldest dropped) |

Rules may also be overridden per battle with `start_battle({"rules": {...}, ...})`. All four values must be non-negative numbers; `hand_limit` and `max_log` must be at least 1.

## Card definition

| Field | Required | Default | Notes |
|---|---|---|---|
| `id` | implicit | dictionary key | If present it must equal the key |
| `name` | yes | key | Non-empty display name |
| `cost` | no | `0` | Energy cost, number >= 0 |
| `type` | no | `""` | Free-form label; automatically counted as a played tag for the turn |
| `tags` | no | `[]` | Array of strings; also counted in `tags_played_this_turn` |
| `description` | no | `desc` or `""` | Display text only; engine never interprets it |
| `effects` | yes | - | Array of effect objects (may be empty) |
| `play_conditions` | no | `[]` | Condition set checked before paying; evaluated with actor=player, target=enemy |
| `exhaust` | no | `false` | After resolving, the card goes to the exhaust pile instead of discard |

The same card id can appear several times in a starting deck. Each copy becomes its own card instance: `{"uid": "c0", "id": "strike", "cost": 1}`. Uids are opaque strings and stay unique for the battle (new cards get fresh uids). All definition fields remain in `CardBattleContent.cards[id]` for UI lookup.

## Enemy definition

| Field | Required | Default | Notes |
|---|---|---|---|
| `id` | implicit | dictionary key | If present it must equal the key |
| `name` | yes | key | Display name |
| `max_hp` | yes | `hp` or `0` | Number >= 1; the older alias `hp` is accepted |
| `description` | no | `desc` or `""` | Display text only |
| `intents` | yes | - | Non-empty object: `intent_id -> {name?, description?, effects[]}` |
| `pattern` | yes | `[]` | Non-empty array of intent ids; cycled in order |
| `specials` | no | `[]` | Array of `{ "intent": id, "when": condition_set }` priority overrides |

Intent objects may set `id` (defaults to the key), `name` (defaults to id), `description` (fallbacks `desc`) and `effects` (required Array). The current intent snapshot includes a `damage_estimate` (best-effort sum of unconditional attack effects, rounded as the engine would).

### How intents are chosen

1. On battle start the pattern cursor is reset and specials are evaluated first, top to bottom. The first special whose `when` set passes is chosen and the pattern cursor does **not** advance.
2. Otherwise the next valid id in `pattern` is selected (wrapping around) and the cursor advances.
3. A special with the same intent id as the previously executed intent is skipped (prevents an infinite low-HP special loop).
4. If the enemy is Stunned its turn is skipped and the current intent stays pending; it can still execute it after the stun wears off.

## Effects

Every effect is an object with an `op`; optional `target`` and `when` fields are shared across all ops.

```gdscript
{"op": "damage", "value": 4, "hits": 2, "when": [{"check": "tag_played_at_least", "tag": "attack", "value": 2}]}
```

### Targets

Tokens: `self` (the actor), `enemy` / `opponent` (1 - actor), `target` (the already-resolved target; for a top-level effect this is the opponent).

Defaults by op:

| Op | Default target |
|---|---|
| `damage`, `apply_status`, `lose_hp` | `enemy` |
| `block`, `heal`, `cleanse` | `self` |
| `draw`, `gain_energy`, `add_card` | always the acting side; no target used |

`when` is evaluated **at the moment the effect would run**, with `actor` = owning side and `target` = the effect's resolved target. If the check fails, the effect is skipped and the next effect runs. A null/empty condition set is always true.

### Operation reference

| `op` | Fields | Behaviour |
|---|---|---|
| `damage` | `value` (≥0), `hits` (default 1), `ignore_block` (default false), `scale_with_strength` (default true) | For each hit: `max(0, value + Strength)` → `floor(×0.75)` if attacker Weak → `floor(×1.5)` if target Vulnerable. Block absorbs unless `ignore_block`. Stops after a death. |
| `block` | `value` (≥0) | Adds Block to target (block also resets to 0 at the target's turn start). |
| `heal` | `value` (≥0) | Heals target up to `max_hp`; event reports the actual `healed` amount. |
| `apply_status` | `status` (one of the six built-ins), `value` (number) | Adds stacks; a negative value reduces stacks (clamped at 0). Use `negate` or a negative delta for removal. |
| `draw` | `value` (≥0) | Acting side draws cards; stops at `hand_limit`; recycles discard into a shuffled draw pile when needed. |
| `gain_energy` | `value` (≥0) | Adds instantly to the actor's energy; there is no cap. |
| `cleanse` | `statuses` (optional array; default `["weak","vulnerable","poison"]`) | Sets each listed built-in debuff to 0. |
| `lose_hp` | `value` (≥0) | Direct HP loss on target, ignoring Block, Strength, Weak and Vulnerable. Never gains Block. |
| `add_card` | `card_id` (required, existing), `destination` (`hand` default / `draw_top` / `discard`), `count` (default 1) | Creates new card instances for the actor. If the hand is full, new cards fall back to discard. `draw_top` is the top of the draw pile (array end). |

Unknown ops, unknown `status`, unknown `card_id`, unknown target tokens and invalid numbers fail validation and the battle will not start.

## Conditions

A condition set is one condition object or an array of condition objects; all entries must pass (logical AND). Add `"negate": true` to invert one entry. A missing/null `when` is true.

| `check` | Fields | True when |
|---|---|---|
| `always` | — | always |
| `cards_played_at_least` | `value` | actor's cards played this turn ≥ value (current card included) |
| `cards_played_equals` | `value` | exactly value (current card included) |
| `tag_played_at_least` | `tag`, `value` | count of that tag on the actor's cards this turn ≥ value |
| `tag_played_equals` | `tag`, `value` | exactly value |
| `status_at_least` | `side` (default `target`), `status`, `value` (default 1) | chosen side has at least that many stacks |
| `hp_below_percent` | `side` (default `self`), `percent` 0–100 | `hp * 100 <= max_hp * percent` (inclusive) |
| `has_block` | `side` (default `target`), `value` (default 1) | chosen side's Block ≥ value |
| `turn_at_least` | `value` | current round ≥ value |
| `turn_modulo` | `value` (modulus ≥1), `remainder` (default 0) | `round % value == remainder` |

`side` accepts `self`/`actor`, `enemy`/`opponent`, `target` or an integer 0/1. For enemy specials `actor` is 1 (the enemy) and `target` defaults to 0 (the player).

"Tags played this turn" includes each card's `type` plus the strings in its `tags` array. Counters are incremented **before** a played card's effects resolve, so a card can check whether its own tag just reached a threshold.

## Built-in statuses

| Id | Effect | Decay |
|---|---|---|
| `strength` | Add stacks to each hit's damage (per hit) | never decays |
| `weak` | Actor's attacks deal `floor(damage × 0.75)` | −1 at end of actor's turn |
| `vulnerable` | Incoming attacks deal `floor(damage × 1.50)` | −1 at end of owner's turn |
| `poison` | At start of owner's turn: lose stacks HP ignoring Block, then −1 | every turn |
| `regen` | At start of owner's turn: heal stacks HP, then −1 | every turn |
| `stun` | At start of owner's turn: skip that turn once, then −1 | every turn |

There are no custom status ids in v0.1. See [ARCHITECTURE.md](ARCHITECTURE.md#extending) if you need to add one.

## Full validation example

```gdscript
var content := CardBattleContent.from_dict(data)
var errors: Array = content.validate()
if not errors.is_empty():
    for error in errors:
        push_error(error)
    return
```

Example errors: `cards.strike.effects[0].op is not a supported operation: teleport`, `enemies.golem.pattern references unknown intent 'inferno'`, `enemies.golem.specials[0].when[0].percent must be a number in 0..100`.

## Battle setup configuration

Passed to `engine.start_battle(config)`:

| Field | Required | Notes |
|---|---|---|
| `player` | yes | `{ name?: "Player", max_hp: >=1, max_energy?: rules.max_energy, start_deck: [card_id, ...] }`; `start_deck` must be non-empty and every id must exist |
| `enemy_id` | yes | Key in `content.enemies` |
| `seed` | no | Integer seed; omit or `-1` to auto-randomise. The chosen seed is stored in state and snapshots |
| `rules` | no | Partial overrides for `draw_per_turn`, `hand_limit`, `max_energy`, `max_log` |

All validation happens before state is changed. A failure returns `CardBattleResult.ok == false` with `code == "invalid_config"` (or `"invalid_content"`) and `data.errors` holding every message.
