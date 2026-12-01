# Boss health bar (2026-11-30)

Mikey asked for the boss health bar to show during boss rounds.

Before: the bar only appeared once the boss had spawned, and it was a faint grey strip with no
visible fill, so it was easy to miss.

Changes:
- `scripts/hud.gd`: the bar has a dark, outlined track and a red fill, and is a little taller.
- `scripts/game.gd`: the bar appears as soon as a boss round starts, with the boss's name and its
  health (carried over from its last round, or full), before the boss has spawned.

Screenshots from `tests/boss_bar_shots.gd` (`sheet.png`, top of the screen only): the round
starting, with the bar already up; the boss at full health; at half; at a quarter.

Tests: `tests/boss_round_timer_test.gd` now also checks the bar shows the carried health before the
boss spawns; `DONE fails=0`. `tests/feature_test.gd`: `DONE fails=0`.
