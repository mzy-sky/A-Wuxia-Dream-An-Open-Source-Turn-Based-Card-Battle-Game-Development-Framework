# Security Audit · public framework release

Date: 2026-12-23 · scope: this repository only.

## What this repository is

This public repository is a **clean-room extraction of a battle core** from a private game project. The private project itself (game content, art, audio, UI, economy, progression, saves, build outputs, signing material and release archives) is not included here.

## Deliberately excluded from the public tree

- **Game content:** no game-specific cards, enemies, heroes, story, dialogue, maps, balance data, recipes, shop items or progression state.
- **Assets:** no images, sprites, backgrounds, audio, fonts, videos or third-party asset packs. The demo/test content uses plain text only.
- **Upper layers:** no UI screens, menus, state profiles, save files, economy, forging, secret realms, events, gacha, achievements or network/multiplayer code.
- **Private operations:** no Android keystore, signing passwords, release archives, exported executables, crash logs, QA save files or local editor settings.
- **Local identity:** no personal email addresses, usernames, workstation paths or machine names in tracked files. Commit authorship is configured for this repository's GitHub identity instead of a private mail address.
- **Build and tool output:** no `.godot/</BT> cache, `*.log</BT>, `*.json</BT> save data, `*.import</BT> sidecars from a private project, or release artefacts.

## Files that were newly authored for the framework

Everything under `addons/card_battle_framework/`, `tests/`, `examples/`, `docs/`, the README files, CI/security configuration and this audit were reviewed for accidental project-specific references. The generic demo content (`Cinder Golem</BT>, `Strike</BT>, etc.) is authored sample data, not content from the private game.

## Automated scanning

The repository ships a dependency-free scanner:

```bash
python3 tools/check_public_repo.py
```

It checks every text file in the public tree and fails on:

1. **Forbidden files** — executable/archive/asset/credential suffixes (`.exe .apk .dll .so .pck .zip .png .jpg .mp3 .wav .ttf .keystore .jks .pem .key .env</BT>, …). Binary or non-UTF-8 files are also rejected.
2. **Secret formats** — private-key blocks, legacy/fine-grained GitHub tokens, AWS access keys, Google API keys, Slack tokens, and long generic API-key/token assignments.
3. **Private context** — personal email addresses (a GitHub noreply address is allowed), Windows drive paths, macOS/Linux home paths, and a blocklist of identifiers specific to the private game project.
4. **Required public files** — README, licence, security/contributing guides, core code, docs, tests and CI.

**Result at release:** `PUBLIC REPO SCAN: PASS (all text files; no forbidden files, local paths, emails or secret patterns)`.

The scanner excludes itself from content scanning because it contains the detection patterns. It is defence in depth; GitHub secret scanning + push protection remain the authoritative controls.

Manual checks also performed:

- `git ls-files` reviewed after staging: only text source/docs/config, no binaries or game content.
- `git log --stat` / commit diff reviewed: published history contains no private files (starting from the repository's initial placeholder commit).
- Search for the private game's title/identifiers, local paths, email addresses, tokens, keystore terms and release names: zero hits in tracked files.
- `git status --ignored` reviewed: local caches/logs remain untracked by `.gitignore`.
- `.gitignore` prevents secrets, keys, local env files, build artefacts, logs, saves and Godot cache from being committed.
- `dependabot.yml`, `CODEOWNERS`, issue templates, PR template, `SECURITY.md`, `CONTRIBUTING.md` and `CODE_OF_CONDUCT.md` are in place.

## GitHub repository controls enabled

The following controls are configured in GitHub repository settings (admin scope) in addition to files in this repository:

- Secret scanning: **enabled**; push protection: **enabled**. Non-provider pattern scanning and validity checks are plan-gated and remain disabled for this personal public repository (the repository API silently ignores them); enable them from **Settings → Code security** if your account exposes those switches.
- Dependabot alerts and automated security updates: **enabled**. Weekly GitHub Actions dependency updates are configured in `.github/dependabot.yml`; the Python tools use only the standard library, so there is no pip manifest to monitor.
- CodeQL code scanning (actions language) workflow with read-only content permissions and pinned actions.
- OpenSSF Scorecard workflow (scheduled + branch protection changes) with least-privilege permissions.
- Default workflow permissions: read-only; pull-request approval permission for Actions: disabled.
- `main` branch protection: force pushes and deletion blocked, linear history and conversation resolution required, required status check `test`, and the protection applies to administrators.
- Private vulnerability reporting: enabled (also described in `SECURITY.md`).
- Repository description and topics set; wiki disabled; squash merging enabled; merge commits and rebase merges disabled; branches are deleted after merge.

> Repository settings are not versioned here. Re-verify them through **Settings → Code security and analysis**, **Settings → Branches** and **Settings → Actions**. CodeQL default setup is left **not configured** so the pinned advanced CodeQL workflow owns the actions-language analysis.

## GitHub Actions hardening

- All third-party actions are pinned to full commit SHAs with a version comment.
- Top-level `permissions: contents: read`; jobs request only the additional scopes they need (`security-events: write` / `id-token: write` for CodeQL and Scorecard).
- No `pull_request_target`, no `write-all`, no untrusted event fields inside shell scripts.
- Checkout uses `persist-credentials: false`.
- The Godot CI download is HTTPS with a SHA-512 check before use.
- The hygiene scanner runs before tests so a leaked secret or binary cannot pass CI.
- Dependabot keeps action pins and Python dependencies current.

## Residual risks / non-goals

- This is a game rules library, **not a sandbox**. Content definitions are trusted code-adjacent data supplied by the game developer; a malicious data pack could create very large decks/loops or misleading text. There is no runtime code evaluation, network, file access, scene-tree access or autoload dependency in the core.
- No authentication, accounts, payments, cryptography or network protocols are in scope.
- Repository settings (branch protection, secret scanning etc.) are enforced by GitHub and must be re-checked after ownership or plan changes.
- Automated scans reduce risk but cannot prove absence of secrets; review `git diff` and run the scanner before every release.

## Reporting a vulnerability

Please use GitHub's [private vulnerability reporting](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/security/advisories/new) rather than a public issue. See [SECURITY.md](../SECURITY.md).

## Release checklist

- [ ] `python3 tools/check_public_repo.py` passes.
- [ ] `godot --headless --path . --import`, tests and demo pass (CI).
- [ ] `git diff --cached --stat` reviewed; no game content, assets, local paths or keys.
- [ ] Commit authored with the repository GitHub identity; no private email in commit metadata.
- [ ] CI green on the pushed commit; branch protection and secret scanning still enabled.
- [ ] GitHub release notes/tag created with the same version as `CHANGELOG.md`.
