# Story 004: Community kill counter

> **Epic**: STC Zombies
> **Status**: Complete
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-29

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 9 (README roadmap item 4: a small online backend every game reports kills to; the lower level unlocks for everyone at 1,000,000)

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7.2 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Check `docs/engine-reference/godot/modules/networking.md` before using HTTP or multiplayer APIs.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's Features item 9 and the README roadmap:*

- [ ] Every game reports its kills (`Game.kills` in `game.gd`) to the backend; when and how often is decided before this story is built
- [ ] The player can see the community's running kill total
- [ ] When the total reaches 1,000,000 the lower level (story 003) unlocks for every player
- [ ] Which backend to use, and what to do when a game can't reach it, is decided and written down before this story is built (the brief doesn't say)

---

## Implementation Notes

No ADR at this tier. `Game.kills` and `on_zombie_killed` in `game.gd` already count kills. Never put secrets or credentials in the repo (`.gitignore` already excludes `.env` and `secrets.json`).

**Decided by the user before building (2026-11-29):**
- Backend: a tiny HTTP server in the repo, `tools/kill_counter_server.py` (Python standard library, no accounts or keys). `GET /total` → `{"total": n}`; `POST /kills` with `{"runs": [{"kills": k, "round": r}]}` → `{"total", "accepted", "rejected"}`. The total is stored in a JSON file next to the server. Run it with `python tools/kill_counter_server.py` (add `--host 0.0.0.0` for other machines); the game's server address is `server_url` in `data/kill_counter.json`.
- When: each game reports its kills once, at game over. Runs where a debug cheat (F1–F5) was used are not reported.
- Can't reach the server: the run is saved on the player's PC (`user://kill_counter_pending.json`) and sent with the next report or the next start; the HUD shows OFFLINE and how many kills are waiting; the game plays normally.
- Unlock: the game reads the total at start and after each report; at `unlock_total` (1,000,000) it calls `Game.unlock_lower_level()` (story 003).

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 003: building the lower level itself

---

## Files

- `scripts/kill_counter.gd` (new)
- `scripts/game.gd`
- `scripts/hud.gd`
- `tools/kill_counter_server.py` (new; the backend — outside the original list)
- `data/kill_counter.json` (new)
- `.gitignore` (ignores the server's `tools/kill_counter_total.json` — outside the original list)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**:
- Integration: test waived at `qa.level: minimal` (Test: waived at qa.level minimal). A playtest note is still welcome.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `production/epics/stc-zombies/story-003-flooded-lower-level.md`
- Unlocks: None

## Completion Notes
**Completed**: 2026-11-29
**Criteria**: 4/4 passing (none deferred)
**Deviations**: ADVISORY — the server is not hosted yet, so only games on this PC count (TD-004); on the game-over screen the dimmed points counter shows through behind the community line (TD-005). For awareness: `tools/kill_counter_server.py`, `data/kill_counter.json` and `.gitignore` were outside the original Files list (added at /dev-story).
**Test Evidence**: Integration test waived at qa.level minimal; screenshots 01–03, `run-offline.log`, `run-online.log`, `server-online.log` and `server-checks.log` in `production/qa/evidence/story-004-community-kill-counter/` (stamp: all files UNCHANGED)
**Reviewed by**: self, no independent review (QL-TEST-COVERAGE and LP-CODE-REVIEW skipped — Solo mode)

## Calls beyond the design
- Server address 127.0.0.1:8787; a request over 5 s counts as offline (`data/kill_counter.json`) · kept 2026-11-29
- A run is rejected as faked if its kills exceed every round full ×3 (horde) plus one boss per round; rounds 1–1000; at most 50 runs per send; rejected runs are dropped, not retried (`tools/kill_counter_server.py`) · kept 2026-11-29
- Runs that used a debug cheat (F1–F5) are not reported (`scripts/game.gd`) · kept 2026-11-29
- An unlock found at game start is silent; one reached mid-run shows "THE COMMUNITY HIT 1000000 KILLS — THE LOWER LEVEL IS OPEN" (`scripts/game.gd`) · kept 2026-11-29
- Community total top-right in small light-blue text, or OFFLINE with kills waiting; the same line on the game-over screen (`scripts/hud.gd`) · kept 2026-11-29
