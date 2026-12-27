# GitHub Copilot instructions · Mage Odyssey

This repository is a **Godot 4.7.2 + GDScript** 2.5D survivor-style RPG ("Mage Odyssey"). The canonical agent manual is [`AGENTS.md`](../AGENTS.md) at the repo root; module-level rules live in `scripts/AGENTS.md`, `scripts/core/AGENTS.md`, `scripts/player/AGENTS.md`, `scripts/enemies/AGENTS.md`, `scripts/world/AGENTS.md`, `scripts/ui/AGENTS.md`, `tests/AGENTS.md`, `tools/AGENTS.md`, `docs/AGENTS.md`, `scenes/AGENTS.md`, `assets/AGENTS.md`, `resources/AGENTS.md`, `data/AGENTS.md`, `ci/AGENTS.md`.

## Commands
- `make check` — terms, docs links, style, GDScript compile check, CI action pins.
- `make test` — full suite (Godot headless suites in `tests/suites/` + Python unittests `tools/*_test.py`).
- `make test-one SUITE=<keyword>` — single suite; `make baseline` after changing assertion counts (`tests/baseline.tsv`).
- `make ci` = check + test. CI workflow copy is `ci/tests.yml` (enable by copying to `.github/workflows/`, needs a token with `workflow` scope).

## Hard rules
- Do not use `git add -A`; stage only files you changed. Commit messages in Chinese, one topic.
- Game code (`scripts/`, `scenes/`) must not reference `res://tests/` or `res://tools/`. Tests must not write repo files (use `user://`).
- Tests: output `TEST PASS  <label>` / `TEST FAIL  <label>`, end with `print("PROBE DONE fails=" + str(_fails))` then `get_tree().quit()`; assert seams via public interfaces (`HeroStats`, `Skills`, `GameState`, `SaveSystem`, `TempleProgress`, `EnemyBase.take_damage`, scenes); keep timing deterministic.
- 2.5D conventions: billboards need `billboard = ENABLED`, `alpha_cut = DISCARD`, `texture_filter = NEAREST`, `offset = (0, height/2)`; ground plane for actors `y ≤ 0.01`; ocean levels use X/Y plane (z=0), other levels X/Z.
- Keybinds live in `project.godot` InputMap and are guarded by `tests/suites/input_map_test.gd`; update README and `docs/design/玩法教学.md` too. Current: N/M/I team skills, O = ultimate/book, K = basic/melee/scroll, J = elemental/manual ranged, Q = hero skill, F interact, Shift dodge, B bag, R rotate book, Tab guardian.
- Docs: every `.md` under `docs/` must be reachable from `docs/README.md` (or list its parent folder); relative links must exist; use terms from `GLOSSARY.md`; files must be UTF-8/LF with exactly one trailing newline.
- Security: no secrets/tokens in the repo; only `https://` in tools networking; no `OS.execute`/`Expression.execute`/`str_to_var` on external data; Python deps pinned in `tools/requirements.txt` (Pillow, art tools only).
- Review standards: see `review/README.md` (load only the standard matching your change). Reusable procedures: `skills/*/SKILL.md`.
