# Security Policy

## Supported versions

Card Battle Framework is under active development. Security fixes are provided on a best-effort basis for the latest revision of `main` and the latest tagged release.

| Version | Supported |
| --- | --- |
| `main` (latest commit) | Yes |
| Latest tagged release | Yes |
| Older releases, forks, and modified copies | No |

## Reporting a vulnerability

**Do not report security vulnerabilities in public issues, discussions, or pull requests.**

Use GitHub's private vulnerability reporting form:

https://github.com/mzy-sky/A-Wuxia-Dream-An-Open-Source-Turn-Based-Card-Battle-Game-Development-Framework/security/advisories/new

If the form is unavailable, contact the maintainer [@mzy-sky](https://github.com/mzy-sky) through the contact options on their GitHub profile and ask for a private channel. Do not include exploit details in a public message.

Please include as much of the following as you can:

- A description of the vulnerability and its potential impact.
- The affected component, file, workflow, or commit.
- Steps to reproduce, or a minimal proof of concept.
- Your environment (operating system, Godot version, and any other relevant details).
- Any suggested fix or mitigation.

Remove credentials, tokens, personal data, and other sensitive information from reports and logs.

## What to expect

- We aim to acknowledge reports within 3 business days and give an initial assessment within 7 business days.
- We will keep you informed of progress and coordinate a disclosure timeline with you.
- We ask that you allow us reasonable time to investigate and release a fix before public disclosure. Where possible, we aim to resolve reports within 90 days.
- If a report is confirmed, we will publish a GitHub Security Advisory and credit you unless you ask us not to.
- This is a volunteer-maintained project, so these timelines are targets, not guarantees.

## Scope

In scope:

- Framework code in this repository, including unsafe handling of content or resources and denial-of-service issues reachable from untrusted input.
- Repository automation and supply-chain configuration (for example, `.github/workflows/`, dependency update configuration, and pinned actions).
- Packaging or release mistakes that could put users at risk.

Out of scope:

- Vulnerabilities in Godot Engine or its official binaries. Report them to the Godot project: https://github.com/godotengine/godot/security/policy.
- Vulnerabilities in third-party projects, add-ons, or services. Report them to the relevant upstream project.
- Bugs in games or content built with the framework; those are the responsibility of their authors.
- Spam, social engineering, or attacks that require physical access or a compromised account.

## Safe harbor

We welcome good-faith security research. Please:

- avoid privacy violations, data destruction, and disruption of services;
- only test systems and accounts you own or have explicit permission to test; and
- give us a reasonable opportunity to fix the issue before disclosing it publicly.

If you follow this policy, we will not pursue legal action against you or ask GitHub to remove your research. This policy does not authorize testing of third-party systems.

## Preferred language

Please write your report in English.
