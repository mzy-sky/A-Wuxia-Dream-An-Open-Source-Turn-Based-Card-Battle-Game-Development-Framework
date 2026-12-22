# tools

- `check_public_repo.py` — dependency-free public-tree hygiene and secret scanner. Run before every push:```bash
python3 tools/check_public_repo.py
```CI runs it before importing Godot. It fails on forbidden binaries/assets/credential files, common secret formats, personal emails, local workstation paths and private-game identifiers.
