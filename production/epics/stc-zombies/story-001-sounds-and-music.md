# Story 001: Sounds and music

> **Epic**: STC Zombies
> **Status**: Complete
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-29

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 6 (README roadmap item 1: zombie groans, gun sounds, round-change jingle, music)

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7.2 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Check `docs/engine-reference/godot/modules/audio.md` before using audio APIs.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's Goal & fail state and Features item 6 (sounds and music), plus the README roadmap:*

- [ ] Every one of the 11 weapons in `scripts/weapons.gd` plays a fire sound when it shoots, and a reload sound when it reloads
- [ ] Zombies play a groan while alive, and a death sound when killed
- [ ] A round-change jingle plays at the start of each round
- [ ] Music plays during a run and stops or changes on game over
- [ ] The knife swing, a bought item and a power-up pickup each play a sound
- [ ] With 24 zombies alive (the `MAX_ALIVE` cap) the game still holds 60 fps (`.claude/docs/technical-preferences.md`, Performance Budgets)
- [ ] Sound files live under `assets/audio/`, and volumes are set in data, not hardcoded in the scripts

---

## Implementation Notes

No ADR at this tier. Existing hooks to attach sounds to: `player.gd` `_try_fire` and `start_reload`, `zombie.gd` `die` and its state changes, `game.gd` `_begin_round`, `round_ended` and `game_over` signals.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 002: boss audio, if a boss needs its own cues

---

## Files

- `scripts/audio.gd`
- `scripts/game.gd`
- `scripts/player.gd`
- `scripts/zombie.gd`
- `tools/generate_sounds.gd`
- `data/audio.json`
- `assets/audio/ (23 generated .wav files and their .import files)`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**:
- Visual/Feel: a retained screenshot in `production/qa/evidence/` + sign-off in `production/qa/evidence/sounds-and-music-evidence.md`. At `qa.level: minimal` tests are waived, but the screenshot is not.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: None
- Unlocks: `production/epics/stc-zombies/story-002-boss-rounds.md` *(guessed)*

## Completion Notes
**Completed**: 2026-11-29
**Criteria**: 7/7 passing (none deferred; AC-6 60 fps by playtester report, not measured)
**Deviations**: ADVISORY — `data/audio.json` breaks the `[system]_[name].json` naming rule and has no schema doc (`.claude/rules/data-files.md`); ADVISORY — fallback values in `scripts/audio.gd:17-20` (overridden by `data/audio.json`); ADVISORY — Test Evidence names `sounds-and-music-evidence.md`, written as `production/qa/evidence/story-001-sounds-and-music-evidence.md`
**Test Evidence**: `production/qa/evidence/story-001-sounds-and-music/` (screenshots, `run-audio.wav`) + sign-off `production/qa/evidence/story-001-sounds-and-music-evidence.md`; tests waived at qa.level minimal
**Reviewed by**: self, no independent review

## Calls beyond the design
- Purchase sound plays in `Game.spend` for every buy; taking the box weapon is silent (`scripts/game.gd`) · kept 2026-11-29
- Guns share sounds by family, e.g. all shotguns one sound (`data/audio.json`) · kept 2026-11-29
- Groans: at most one per 0.6–1.6 s, within 30 m, 3 voices (`data/audio.json`) · kept 2026-11-29
- Death sounds: 6 voices, so a Nuke plays 6 of 24 (`data/audio.json`) · kept 2026-11-29
- All volumes guessed, music at -16 dB (`data/audio.json`) · kept 2026-11-29
- Game-over sting added (`scripts/game.gd`, `assets/audio/`) · kept 2026-11-29
- Everything on the Master bus, no separate music/SFX buses (`scripts/audio.gd`) · kept 2026-11-29
- One looping music track for the whole run, same jingle every round (`data/audio.json`) · kept 2026-11-29
