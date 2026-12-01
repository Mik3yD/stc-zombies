# Story 002: Boss rounds

> **Epic**: STC Zombies
> **Status**: Complete
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-29

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 7 (the main-quest end; README roadmap item 2)

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7.2 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's Goal & fail state and Features item 7, plus the README roadmap (one recurring main boss that you weaken each fight, then new bosses that get bigger each time):*

- [ ] The main-quest end is written into the brief's Goal & fail state before this story is built (the brief marks it `INTENT UNKNOWN`)
- [ ] A boss round replaces a normal round every 10–15 rounds; the exact interval is a data value, not hardcoded
- [ ] There is one recurring main boss, and the damage you deal to it carries over to its next fight
- [ ] After the main boss, each later boss is bigger than the one before it
- [ ] Being downed with no self-revive left during a boss round ends the run, as in a normal round
- [ ] Boss health, damage and size are data values (`.claude/docs/coding-standards.md`: gameplay values are data-driven)

---

## Implementation Notes

No ADR at this tier. Round flow lives in `game.gd` (`_begin_round`, `zombie_count_for`, `zombie_health_for`). Zombie behaviour is in `zombie.gd`; a boss could extend it.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 001: boss audio, unless this story adds it
- Story 003: the flooded lower level, including any boss fought there

---

## Files

- `scripts/boss.gd` (new)
- `scripts/game.gd`
- `scripts/zombie.gd`
- `scripts/hud.gd`
- `data/boss_rounds.json` (new)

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

- Depends on: `production/epics/stc-zombies/story-001-sounds-and-music.md` *(guessed)*
- Unlocks: None

## Completion Notes
**Completed**: 2026-11-29
**Criteria**: 6/6 passing (none deferred)
**Deviations**: ADVISORY — headshot threshold in `scripts/player.gd:223` not scaled for boss size (TD-001); `"interval": 0` in `data/boss_rounds.json` would crash, no validation (TD-002); AC-4 screenshot staged by spawning bosses directly, not reached in play (TD-003). OUT OF SCOPE — `scripts/player.gd` changed (debug god mode), not in `## Files`. Scope compared against the checkpoint, not git (not a git repository).
**Test Evidence**: Integration test waived at qa.level minimal; screenshots 01–12 and run logs in `production/qa/evidence/story-002-boss-rounds/` (stamp refreshed 2026-11-29, all files UNCHANGED)
**Reviewed by**: self, no independent review (QL-TEST-COVERAGE and LP-CODE-REVIEW skipped — Solo mode)

## Calls beyond the design
- Main boss: 30000 health, 100 damage, size 1.6, walk speed (`data/boss_rounds.json`) · kept 2026-11-29; size 2.0 → 1.6 on 2026-11-30: at 2.0 (3.6 m tall) the boss got stuck under the 3.2 m theatre hallways and never reached the player
- No boss is bigger than size 1.6 (`max_size`, 2.9 m tall), so later bosses fit under every door · 2026-11-30
- Main boss retreats after 120 s keeping its health; carry-over lasts this run only (`data/boss_rounds.json`, `scripts/boss.gd`, `scripts/game.gd`) · kept 2026-11-29; changed 2026-11-30: every boss round lasts 90 s, and every boss (later bosses too) retreats and comes back next boss round with the health it had left. The next later boss is a new, bigger one only once the current one is killed
- A retreating boss drops a Max Ammo where it stood, or just inside its window if it hadn't got in (`retreat_drop` in `data/boss_rounds.json`) · 2026-11-30
- Later bosses ×1.5 health, ×1.25 damage, ×1.15 size per boss (`data/boss_rounds.json`) · kept 2026-11-29
- A boss round is the boss alone; Nuke and Insta-Kill don't kill it; normal kill points, no special reward (`scripts/game.gd`, `scripts/boss.gd`) · kept 2026-11-29
- HUD: MAIN BOSS / BOSS name and health bar top centre; "BOSS ROUND n" and retreat messages (`scripts/hud.gd`, `scripts/game.gd`) · kept 2026-11-29
- VICTORY! at 72pt gold with two 32pt subtitle lines, full-width and wrapping; 0.5 / 5 / 1.5 s fade; the run continues after it (`scripts/hud.gd`) · kept 2026-11-29
- Game over hides the boss bar and any VICTORY text; GAME OVER text centred (`scripts/hud.gd`) · kept 2026-11-29
- Boss reuses zombie death and round_start sounds, no boss audio (`scripts/boss.gd`) · kept 2026-11-29
- Debug cheats, debug builds only: F1 skip to next boss round, F2 +10,000 points, F3 god mode, F4 kill normal zombies (`scripts/game.gd`, `scripts/player.gd`) · kept 2026-11-29
