# Test Evidence: Sounds and music

> **Story**: `production/epics/stc-zombies/story-001-sounds-and-music.md`
> **Story Type**: Visual/Feel
> **Date**: 2026-11-29
> **Tester**: solo developer (playtest), plus a recorded Movie Maker run
> **Build / Commit**: no commit (project is not a git repository); content stamp in `story-001-sounds-and-music/stamp.txt`

---

## What Was Tested

Every sound the story adds: weapon fire and reload, zombie groans and deaths,
the round-change jingle, the run music and its game-over stop, the knife,
purchase and power-up sounds, and frame rate with a full round alive.

**Acceptance criteria covered**: AC-1 to AC-7

---

## Acceptance Criteria Results

| # | Criterion (from story) | Result | Notes |
|---|----------------------|--------|-------|
| AC-1 | Every one of the 11 weapons plays a fire sound when it shoots, and a reload sound when it reloads | PASS | Playtest |
| AC-2 | Zombies play a groan while alive, and a death sound when killed | PASS | Playtest |
| AC-3 | A round-change jingle plays at the start of each round | PASS | Playtest; also in `run-audio.wav` at 3.0–4.5 s. Same jingle every round, kept |
| AC-4 | Music plays during a run and stops or changes on game over | PASS | Playtest; one looping song for the whole run (kept); music stops and the sting plays on game over |
| AC-5 | The knife swing, a bought item and a power-up pickup each play a sound | PASS | Playtest |
| AC-6 | With 24 zombies alive the game still holds 60 fps | PASS | Playtester's report; no frame counter was recorded |
| AC-7 | Sound files live under `assets/audio/`, and volumes are set in data | PASS | 23 files in `assets/audio/`; volumes in `data/audio.json` |

---

## Screenshots / Video

| # | Filename | What It Shows | Acceptance Criterion |
|---|----------|--------------|----------------------|
| 1 | `story-001-sounds-and-music/01-round1-theatre.png` | Round 1 in the theatre with the HUD (500 points, M1911 8/80) | AC-3, AC-4 |
| 2 | `story-001-sounds-and-music/00-round-start.png` | The run at its start, before round 1 | AC-4 |
| 3 | `story-001-sounds-and-music/run-audio.wav` | Recorded audio: music from 0 s, round-start jingle at 3.0–4.5 s | AC-3, AC-4 |

---

## Test Conditions

- **Game state at start**: new run, round 1, 500 points, M1911
- **Platform / hardware**: Windows 10 Pro; Godot 4.7.2 fell back to OpenGL via ANGLE (Vulkan and D3D12 unavailable)
- **Framerate during test**: about 60 fps with a full round, by the playtester's report
- **Any special setup required**: none; sounds are code-generated placeholders (`tools/generate_sounds.gd`)

---

## Observations

- All sounds are generated placeholders; real audio is later work.
- The music is a single looping track for the whole run.
- 60 fps is a playtest impression, not a measurement, on the OpenGL fallback renderer.

---

## Sign-Off

| Role | Name | Date | Signature |
|------|------|------|-----------|
| Lead (designer) | solo developer | 2026-11-29 | [x] Approved |

---

*Template: `.claude/docs/templates/test-evidence.md`*
