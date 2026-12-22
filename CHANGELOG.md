# Changelog

All notable changes to this project are documented here. The format loosely follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); this project uses [Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-12-23

### Added

- Core battle engine: 1v1 turn-based, deterministic seeded battles, draw/discard/exhaust piles, energy, Block, HP, statuses and snapshots.
- Data-driven content pack (<BT>CardBattleContent<BT>) with normalisation and deterministic validation errors.
- Declarative effect system with 9 operations: damage, block, heal, apply_status, draw, gain_energy, cleanse, lose_hp, add_card.
- Ten condition checks, including per-turn card/tag counters, status checks, HP thresholds and turn modulo.
- Six built-in statuses: strength, weak, vulnerable, poison, regen, stun.
- Enemy intent director with cycling patterns, condition-driven specials and damage estimates.
- Public engine facade: <BT>start_battle<BT>, <BT>play_card<BT>, <BT>end_turn<BT>, <BT>get_state<BT>, <BT>get_view<BT>, <BT>get_legal_actions<BT>, <BT>get_result<BT>, <BT>serialize<BT>/<BT>deserialize<BT>; structured <BT>CardBattleResult<BT> and five signals.
- Deterministic persistence: JSON-safe snapshot with RNG cursor and integer-number restoration.
- Tests: 341 assertions in six suites, all passing on Godot 4.8.
- Generic demo content and an autonomous demo script (<BT>examples/<BT>).
- Documentation: quickstart, architecture, content schema, API reference, security audit.
- Repository security baseline: CI, CodeQL (actions), OpenSSF Scorecard, Dependabot, issue/PR templates, private vulnerability reporting policy, hardened GitHub Actions permissions, a private-prefix secret scanner and repository hygiene scripts.
- MIT license.

### Notes

- v0.1.0 is pre-1.0: public APIs may change in minor releases until 1.0.
- No game content, art, audio, UI, progression, networking or assets are included. The repository contains only generic sample/test content.

[0.1.0]: https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/releases/tag/v0.1.0
