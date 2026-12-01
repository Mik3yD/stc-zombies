# Booth zombie stuck east of the stair aisle (2026-11-30)

`tests/stuck_test.gd` showed it in about half the runs, on the code from both before and after the
Cineplex rebuild: a projection-booth zombie stopped at (4.8, 5.0, 25.8). That is on the top rows'
seats, just east of the east stair aisle (x 3.64). Its next path point was 0.3 m straight above it.

## Cause

The navmesh bake made a tiny walkable scrap on top of row J's seat backs there:
- about 0.25 × 1 m, at y 5.0–5.25;
- connected to nothing.

When a zombie is knocked off the aisle onto those seats, the scrap is the nearest navmesh to it.
So its path started and ended on the scrap and led nowhere. Its stuck recovery (a hop to the next
path point) lifted it 0.3 m onto the scrap, and it dropped back onto the seats.

## Fix

`scripts/main.gd`: `nm.region_min_size = 4.0` (the default is 2).
- The bake now drops any isolated walkable patch smaller than 4 × 4 cells (1 m²).
- Patches connected to the rest of the navmesh are kept.
- Without the scrap, the zombie's nearest navmesh is the aisle beside it, so it walks back down.

## Tests

- **New:** `tests/seat_scrap_test.gd` starts a chasing zombie at the stuck spot, with the player in
  each of 3 places: the top of the west aisle, the bottom of the east aisle and the east exit lobby.
  - Without the fix: the scrap is found at (4.80, 5.24, 25.80), and the zombie stays stuck for
    25 s with the player in the east exit lobby. `DONE fails=2`.
  - With the fix: the scrap is gone, and the zombie reaches the player in 6 s, 2 s and 5 s.
- `tests/nav_test.gd`: no new failures. The 17 from the booth window are the same as before: booth
  zombies crawl, off the navmesh.
- `tests/stuck_test.gd`, 5 runs in a row: stuck=0 every time (176 sent; 113–116 reached the
  player). Before the fix, a booth zombie got stuck in 2 of 3 runs on the old code and 3 of 5 on
  the new.
- `tests/booth_crawl_test.gd`: `DONE fails=0`.
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd`: round 3 cleared, 27 kills, no script errors.
