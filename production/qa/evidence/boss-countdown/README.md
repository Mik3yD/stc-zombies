# Boss round countdown (2026-11-30)

Mikey asked for a countdown timer during boss rounds.

- `scripts/game.gd`: `boss_time_left()` is the time until the boss retreats (the full 90 s before it
  has spawned), or -1 outside a boss round. `current_boss` is the round's boss.
- `scripts/hud.gd`: the time left, as m:ss, under the boss health bar. It turns red for the last
  10 seconds and hides with the bar.

Screenshots from `tests/boss_bar_shots.gd` (`sheet.png`, top of the screen only): the round
starting (1:30); full health (1:29); half health (1:28); the last seconds, in red (0:08; the test
cuts the boss's time short to get there).

Tests: `tests/boss_round_timer_test.gd` also checks the countdown starts at 90 s and reads 1:00
thirty seconds in; `DONE fails=0`. `tests/feature_test.gd`: `DONE fails=0`.
`tests/smoke_test.gd`: round 3, 27 kills, no script errors.
