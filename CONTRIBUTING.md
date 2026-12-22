# Contributing to Card Battle Framework

Thank you for your interest in improving the Card Battle Framework, a generic and reusable Godot 4 turn-based card-battle framework. Contributions of code, tests, documentation, and bug reports are welcome.

By participating in this project, you agree to follow our [Code of Conduct](CODE_OF_CONDUCT.md). For security issues, follow [SECURITY.md](SECURITY.md) instead of opening a public issue.

## Project scope

- This repository contains framework code, tests, examples, and documentation only.
- It does not ship game assets, game-specific story, characters, or other game content. Do not submit third-party assets or content you do not have the right to license.
- Keep examples and test fixtures small, original, and generic. The framework must stay usable by any setting or theme.

## Before you start

1. Search [existing issues](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/issues) and pull requests to avoid duplicate work.
2. For a bug, open an issue using the bug report template with a minimal reproduction.
3. For a larger feature or design change, open a feature request first so we can agree on the approach.
4. For security vulnerabilities, do not open an issue. Use [GitHub's private vulnerability reporting](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/security/advisories/new) as described in [SECURITY.md](SECURITY.md).

## Development setup

You need [Godot 4.8](https://godotengine.org/download) (standard build; .NET/Mono is not required) and Git. CI downloads the official Godot 4.8-stable Linux x86_64 build and verifies its SHA-512 checksum before use.

From the repository root, run:

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://examples/demo_battle.gd
```

- The import step must succeed before tests run.
- Tests and the demo should exit with code 0 and report no script errors.
- You can also open `project.godot` in the Godot editor to inspect the project; the commands above are what CI runs.

Further reading: [README](README.md), [Quick start](docs/QUICKSTART.md), [Architecture](docs/ARCHITECTURE.md), [API reference](docs/API_REFERENCE.md), and [Content schema](docs/CONTENT_SCHEMA.md).

## Making changes

1. Fork the repository and create a topic branch from `main` (for example, `fix/turn-order` or `feat/status-effect`).
2. Keep each pull request focused. Separate unrelated refactors from behavior changes.
3. Add or update tests in `tests/` for every behavior change, including edge cases and regressions.
4. Update documentation when you change a public API, the content format, or user-visible behavior.
5. Run the import, test, and demo commands above before opening the pull request.
6. Fill out the pull request template and link the related issue.

### Coding guidelines

- Follow the [GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html): tabs for indentation (4-column display width), `snake_case` for functions and variables, `PascalCase` for classes, and `UPPER_SNAKE_CASE` for constants.
- Prefer explicit types and static typing where they improve clarity and safety.
- Keep the core framework independent of UI code and of any particular game content.
- Use `##` doc comments for public classes, methods, signals, and exported properties.
- Do not commit generated files (`.godot/`), secrets, credentials, personal data, or machine-specific paths.
- Keep code, comments, and documentation in English.
- Do not add game assets. Any test fixture must be original, minimal, and compatible with the repository's MIT License.

### Content and compatibility

- Public APIs and the content schema are documented in the [API reference](docs/API_REFERENCE.md) and [Content schema](docs/CONTENT_SCHEMA.md). Update those documents together with any change.
- Avoid breaking public APIs without prior discussion. Call out breaking changes in the pull request description and add migration notes.
- Do not add a dependency on an external add-on or service unless the change has been discussed in an issue first.
- When you change a GitHub Actions workflow, pin any new or updated action to a full commit SHA and keep Dependabot able to update it.

## Commit messages

Use clear, concise, imperative messages, for example `fix: preserve block at end of turn`. [Conventional Commits](https://www.conventionalcommits.org/) are welcome but not required. Reference the related issue where practical.

## Pull requests and review

- Pull requests run the `CI` workflow (import, tests, and demo). The `test` job is the required status check and must pass before merging.
- A maintainer review is required before merging. Address review comments and resolve conversations before merging.
- Maintainers may ask for changes or push small follow-up commits to your branch.
- By submitting a pull request, you agree that your contribution is licensed under the [MIT License](LICENSE). No CLA or DCO sign-off is required.
- Do not force-push or rewrite history on shared branches once review has started.
- Maintainers may squash-merge pull requests to keep the history clean.

## Reporting bugs and requesting features

Use the [issue templates](https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/issues/new/choose). Include your Godot version, operating system, commit, and a minimal reproduction. For usage questions and support, see [SUPPORT.md](SUPPORT.md).

## License

By contributing, you agree that your contributions are licensed under the MIT License. See [LICENSE](LICENSE).
