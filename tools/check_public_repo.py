#!/usr/bin/env python3
"""Public-repository hygiene and secret scan for the Card Battle Framework.

Run from the repository root (CI does this before tests):

    python3 tools/check_public_repo.py

The script is intentionally dependency-free. It fails (exit code 1) when:
  * game assets, build artefacts, signing material or credential files are found;
  * a private key / common token format / personal email / local workstation path appears;
  * project-specific identifiers from the private game are present;
  * a required public file is missing.

This is defence in depth, not a replacement for GitHub secret scanning or
push protection (which are enabled on the repository as well).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", ".godot", "__pycache__", ".pytest_cache", ".idea", ".vscode"}
FORBIDDEN_SUFFIXES = {
    ".exe", ".apk", ".aab", ".dll", ".so", ".dylib", ".pck",
    ".zip", ".7z", ".rar", ".tar", ".gz",
    ".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp", ".ico",
    ".mp3", ".wav", ".ogg", ".flac", ".opus",
    ".ttf", ".otf", ".woff", ".woff2",
    ".keystore", ".jks", ".p12", ".pfx", ".pem", ".key", ".cer", ".crt",
    ".env", ".sqlite", ".db",
}

SECRET_PATTERNS = [
    ("private key block", re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |DSA |PGP )?PRIVATE KEY-----")),
    ("GitHub legacy token", re.compile(r"gh[pousr]_[A-Za-z0-9]{20,}")),
    ("GitHub fine-grained token", re.compile(r"github_pat_[A-Za-z0-9_]{20,}")),
    ("AWS access key", re.compile(r"AKIA[0-9A-Z]{16}")),
    ("Google API key", re.compile(r"AIza[0-9A-Za-z_-]{30,}")),
    ("Slack token", re.compile(r"xox[baprs]-[A-Za-z0-9-]{10,}")),
    ("generic provider key assignment", re.compile(r"""(?i)(?:api[_-]?key|access[_-]?token|auth[_-]?token|client[_-]?secret)\s*[:=]\s*["']([A-Za-z0-9_./+=-]{20,})["']""")),
]

EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
LOCAL_PATH_PATTERNS = [
    ("Windows drive path", re.compile(r"(?<![A-Za-z0-9])[A-Za-z]:\\")),
    ("macOS home path", re.compile(r"/Users/[^/\s]+/")),
    ("Linux home path", re.compile(r"/home/[^/\s]+/")),
]

PRIVATE_IDENTIFIERS = [
    "一个武侠梦", "wuxia-dream-2026", "wuxia-release.keystore", "release_signing",
    "Mrma_", "DevFolder", "ma_MaZhengyi", "outlook.com",
]

REQUIRED_FILES = [
    "README.md", "README.zh-CN.md", "LICENSE", "SECURITY.md", "CONTRIBUTING.md",
    "CHANGELOG.md", "project.godot",
    "addons/card_battle_framework/core/card_battle_engine.gd",
    "addons/card_battle_framework/core/card_battle_content.gd",
    "docs/ARCHITECTURE.md", "docs/CONTENT_SCHEMA.md", "docs/API_REFERENCE.md",
    "docs/QUICKSTART.md", "docs/SECURITY_AUDIT.md",
    "tests/run_tests.gd", "examples/demo_battle.gd", ".github/workflows/ci.yml",
]

TEXT_SUFFIXES = {".gd", ".md", ".yml", ".yaml", ".py", ".json", ".toml", ".cfg", ".txt", ".gdignore", ""}
ALLOWED_EMAILS = {"noreply@github.com"}


def iter_files():
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.relative_to(ROOT).parts):
            continue
        yield path


def main() -> int:
    problems: list[str] = []
    files = list(iter_files())
    scanned = 0

    for required in REQUIRED_FILES:
        if not (ROOT / required).is_file():
            problems.append(f"missing required public file: {required}")

    for path in files:
        rel = path.relative_to(ROOT).as_posix()
        suffix = path.suffix.lower()
        if suffix in FORBIDDEN_SUFFIXES:
            problems.append(f"forbidden binary/asset/credential file: {rel}")
            continue
        if path.name == ".env" or path.name.startswith(".env."):
            problems.append(f"environment file must not be published: {rel}")
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            problems.append(f"binary/non-UTF-8 file in public tree: {rel}")
            continue
        scanned += 1
        if rel == "tools/check_public_repo.py":
            # The scanner contains the detection patterns themselves.
            continue
        for label, rx in SECRET_PATTERNS:
            for m in rx.finditer(text):
                line = text.count("\n", 0, m.start()) + 1
                problems.append(f"{label} at {rel}:{line}")
        for m in EMAIL_RE.finditer(text):
            addr = m.group(0).lower()
            if addr not in ALLOWED_EMAILS:
                line = text.count("\n", 0, m.start()) + 1
                problems.append(f"personal email at {rel}:{line}: {addr}")
        for label, rx in LOCAL_PATH_PATTERNS:
            for m in rx.finditer(text):
                line = text.count("\n", 0, m.start()) + 1
                problems.append(f"{label} at {rel}:{line}")
        for token in PRIVATE_IDENTIFIERS:
            if token in text:
                line = text.count("\n", 0, text.index(token)) + 1
                problems.append(f"private-game identifier '{token}' at {rel}:{line}")

    if problems:
        print(f"PUBLIC REPO SCAN: FAIL ({len(problems)} problem(s), {scanned} text files scanned)")
        for p in problems:
            print("  -", p)
        return 1
    print(f"PUBLIC REPO SCAN: PASS ({scanned} text files; no forbidden files, local paths, emails or secret patterns)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
