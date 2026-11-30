# Boss size cap (2026-11-30)

Mikey asked what happened to the bosses. They still spawned every 15th round, but often never
reached the player.

## Cause

The main boss was size 2.0, which makes it 3.6 m tall. The theatre's exit hallways have a 3.2 m
ceiling and the doors are 3.0 m high. Since the theatre layout change, 2 of the theatre's 3 zombie
windows (the east exit door and the projection booth) lead in through tight spaces, and a boss
from the east exit door got stuck in the lobby under the hallway ceiling. Later bosses grow 1.15×
each, so they got stuck from more windows.

## Fix

- `data/boss_rounds.json`: the main boss is size 1.6 (2.9 m tall), and the new `max_size` of 1.6
  caps every later boss. Later bosses still get more health and damage.
- `scripts/boss.gd`: `stats_for` applies `max_size`.
- `production/epics/stc-zombies/story-002-boss-rounds.md`: the recorded size updated.

## Tests

`tests/boss_reach_test.gd` sends the main boss and the 5th later boss from each theatre window, one
at a time, and checks each gets within 3.5 m of the player in 60 s.

| | Passed |
|---|---|
| Old config (size 2.0, no cap) | 2 of 6 |
| New config | 6 of 6 |

Other tests: `feature_test` `DONE fails=0`, `nav_test` 0 failures, `last_zombie_test` `DONE fails=0`.

`tests/boss_hall_shots.gd` takes `sheet.png`: the main boss coming in through the east exit door,
out of the east hallway and up to the player, at 22, 25, 28 and 31 s (`boss_hall_*.png` full size).
