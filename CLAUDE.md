# CLAUDE.md

Rules for this repo; the general ones are in `~/CLAUDE.md`. Descriptions live in `README.md` and `docs/`.

- Never commit games (`*.jar`, `*.jad`), apps (`*.apk`), firmware, device identifiers, saves or screenshots of a handset.
- Scripts on the computer: bash 3.2 (macOS) and Linux; on the phone: `sh`, with `jq`, `unzip`, `dialog` from Termux.
- Settings of games are decided only in `scripts/j2me-set.sh`; the menu and `games.sh set` both call it.
- The installer never flashes, resets, uninstalls apps, turns off a protection, or touches saves.
- The start screen and the shared part of the installer live in https://github.com/morgunovtech/qin-f22pro-toolkit. Change them there, release, then move the commit and the SHA-256 in `config/toolkit.pin`. `tests/run.sh` checks its form.
- The version of J2ME Loader changes only after a check on the phone.
- Keep `README.md` and `README.ru.md`, `docs/ROLLBACK.md` and `docs/ROLLBACK.ru.md` in step.
- Before a push: `shellcheck` and `tests/run.sh`, as in `.github/workflows/ci.yml`.
- What it leaves outside the repo is the table in README, «How it is built»; keep it current.
