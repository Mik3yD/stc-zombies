# Boss drops a Max Ammo when it retreats (2026-11-30)

Mikey asked for the boss to drop a Max Ammo when it retreats.

- `data/boss_rounds.json`: `"retreat_drop": "max_ammo"` (any power-up kind, or `""` for none).
- `scripts/boss.gd`: as it retreats, the boss works out where the drop goes: where it stands if it
  is in, otherwise just inside the window it was coming through (for the projection booth, the top
  of the stair aisle nearer the player).
- `scripts/game.gd`: `on_boss_retreated` spawns the drop there.
- `scripts/game.gd` `spawn_powerup`: drops now float 0.9 m above the floor they drop on. They used
  to float at y 0.9 everywhere, so a drop on the theatre's raised rows was inside the floor and one
  in the pit was out of reach.

`bar_5_retreat_max_ammo.png` (`tests/boss_bar_shots.gd`): the boss retreated while still breaking
in at the east wall window; the Max Ammo is just inside it.

Tests: `tests/boss_round_timer_test.gd` checks both retreats (the main boss in the theatre, and a
later boss still outside its window) leave a Max Ammo on the navmesh, and walking onto it refills
the player's ammo; `DONE fails=0`. `tests/feature_test.gd`: `DONE fails=0`. `tests/smoke_test.gd`:
round 4, 27 kills, no script errors.
