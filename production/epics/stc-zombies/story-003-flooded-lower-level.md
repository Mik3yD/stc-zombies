# Story 003: Flooded lower level

> **Epic**: STC Zombies
> **Status**: Complete
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-29

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 8 (the flooded lower level with a horde event; README roadmap item 3)

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7.2 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Check `docs/engine-reference/godot/modules/navigation.md` and `rendering.md` before adding water.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's Features item 8 and the README roadmap:*

- [ ] The lower level exists as a new zone in `level_builder.gd`, with its own barriers, and is locked until it is unlocked (by story 004)
- [ ] The level reads as flooded: the player can see water, and what water does to movement is decided before this story is built (the brief doesn't say)
- [ ] A horde event runs in the lower level; how it starts and how big it is are decided before this story is built (the brief doesn't say)
- [ ] Zombies can reach the player from every window and barrier in the lower level (extend `tests/nav_test.gd`)
- [ ] The player can reach the lower level from the upper level and get back

---

## Implementation Notes

No ADR at this tier. A new zone follows the existing pattern: `open_zone` in `game.gd`, walls and barriers in `level_builder.gd`, navigation re-baked on opening (`rebake_navigation`).

**Decided by the user before building (2026-11-29):**
- Water: knee-deep; slows the player and zombies to 60% speed, and the player can't sprint in it.
- Horde start: every 5th round that starts while the player is in the lower level (boss rounds stay boss rounds).
- Horde size: extra zombies equal to 2× the round's normal count, from the lower level's windows, spawning faster.
- Access: a ramp down the food court's old escalator well, the same way back up; locked until story 004 (F5 unlocks in debug builds).

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 004: the kill counter that unlocks this level for everyone
- Story 002: bosses

---

## Files

- `scripts/level_builder.gd`
- `scripts/game.gd`
- `scripts/door.gd`
- `scripts/player.gd` (water slowdown; outside the original list)
- `scripts/zombie.gd` (water slowdown; outside the original list)
- `tests/nav_test.gd`
- `data/lower_level.json` (new)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**:
- Integration: test waived at `qa.level: minimal` (Test: waived at qa.level minimal). The existing `tests/nav_test.gd` run is still worth doing.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: None
- Unlocks: `production/epics/stc-zombies/story-004-community-kill-counter.md`

## Completion Notes
**Completed**: 2026-11-29
**Criteria**: 5/5 passing (none deferred)
**Deviations**: None. For awareness: `scripts/player.gd` and `scripts/zombie.gd` changed for the water slowdown (added to `## Files` at /dev-story); capture shots teleport the camera and round 5 was forced, while the ramp walk down and back used real movement input.
**Test Evidence**: Integration test waived at qa.level minimal; screenshots 01–05, `run.log` and `nav-test.log` (0 failures) in `production/qa/evidence/story-003-flooded-lower-level/` (stamp: all files UNCHANGED)
**Reviewed by**: self, no independent review (QL-TEST-COVERAGE and LP-CODE-REVIEW skipped — Solo mode)

## Calls beyond the design
- Lower level directly under the food court: floor 5 m down, 4.5 m ceiling, same footprint (`scripts/level_builder.gd`) · kept 2026-11-29
- 12 m × 3 m ramp (~23°) down the old escalator well, glowing handrails, 1.2 m railings round the well (`scripts/level_builder.gd`) · kept 2026-11-29
- 6 boarded windows: 2 north, 2 south, 1 west under a "LOWER LEVEL" sign, 1 east (`scripts/level_builder.gd`) · kept 2026-11-29
- Water 0.6 m deep, see-through teal over tan tile; dim cold lighting (`scripts/level_builder.gd`) · kept 2026-11-29
- Horde spawns twice as fast and allows 32 alive (normally 24); every spawn that round uses lower-level windows (`data/lower_level.json`, `scripts/game.gd`) · kept 2026-11-29
- Horde announced by a "HORDE INCOMING!" message only, no alarm sound; a horde round that is also a boss round stays a boss round (`scripts/game.gd`) · kept 2026-11-29
- Gate sign "ESCALATOR DOWN / FLOODED — LOCKED"; F5 unlocks in debug builds only; the unlock resets on restart (`scripts/door.gd`, `scripts/game.gd`) · kept 2026-11-29
- "In the lower level" means below y −3 inside its footprint (`scripts/level_builder.gd`) · kept 2026-11-29
