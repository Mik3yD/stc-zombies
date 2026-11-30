# Knife model and sounds (2026-11-30)

Knifing (V) now puts the gun away and shows NZ:P's arm and Bowie knife (`v_bowie`, CC BY-SA 4.0)
doing one of NZ:P's two knife moves, then brings the gun back:

- **Slash** (no zombie in reach): NZ:P frames 0–3 over 0.45 s, a quick sweep across the view.
  It plays `knife_swing`, or `knife_hit_wall` if a wall is within knife reach.
- **Lunge** (a zombie in reach): frames 5–15 over 0.74 s, the arm stabbing forward. It plays
  `knife_hit_body`.

The frames and times are NZ:P's (`MELEE_BOWIE_*` frames and `MELEE_KNIFE_*` times in
`weapon_stats.qc`); they are set in `data/weapon_models.json` under `knife`. You can't shoot or
knife again until the move ends. The knife is NZ:P's `knife.wav`, `knife_hit.wav` and
`knife_hitbod.wav` (see `assets/audio/nzp/README.md`).

Screenshots from `tests/knife_shots.gd`:
- `slash_sheet.png`: the slash at 0, 0.1, 0.2, 0.3 and 0.4 s (`slash_*.png` full size).
- `lunge_sheet.png`: the lunge into a zombie at 0, 0.15, 0.3, 0.45 and 0.6 s (`lunge_*.png`).
  At 0.15 and 0.3 s the arm is drawn back below the view; it comes in from the lower left.
- `v_bowie_all_frames.png`: every frame of the model's animation (from
  `tests/viewmodel_frames.gd`), 10 a second, left to right then top to bottom. 0–3 slash,
  5–15 lunge; the rest is NZ:P's Bowie Knife wall-buy, not used here.

The test log: the slash played `knife_swing`, the lunge played `knife_hit_body`, and after each
the gun was showing and the knife hidden.

Tests: `tests/feature_test.gd` `DONE fails=0`; `tests/gun_sounds_test.gd` `DONE fails=0`;
`tests/smoke_test.gd --fixed-fps 60` reached round 3 with 26 kills, no script errors.
