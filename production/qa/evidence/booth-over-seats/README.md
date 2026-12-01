# Seats to the back wall, booth above them (2026-11-30)

Mikey asked for the projection booth to sit higher above the seats, with no walkway behind the
back row: the seats run to the back wall, and zombies from the booth crawl along the row to an
aisle and walk down.

## Changes

- `art/blender/stc_theatre_blockout.py`: two more seat rows, K and L, with the same seats as J.
  Row L backs onto the back wall, where the walkway behind row J used to be. The top floor is now
  y 4.95 (was 4.05). The stair aisles run up to row L. The model was rebuilt and re-exported to
  `assets/models/theatre/stc_theatre.glb`.
- `scripts/level_builder.gd`: the booth floor is 0.9 m above row L (y 5.85, was 4.05), so its
  window sits above the seat backs. Rows K and L are in the beam and cast no shadow, like F–J.
- `scripts/barrier.gd`: a window can have a `landing` and `crawl_exits`. The booth window lands
  zombies on row L's seat cushions, and its exits are the tops of the two stair aisles.
- `scripts/zombie.gd`: a new CRAWLING state. After climbing out of the booth window a zombie drops
  onto row L's seats and clambers along them (0.9 m/s, `crawl_speed` in
  `data/zombie_movement.json`) to the aisle on the player's side, steps down and starts chasing.
  It can be shot while it crawls. The NZ:P model has no crawl clip, so the crawl loops the climb
  animation (`data/zombie_models.json`).
- Tests: the spot behind row J in `nav_test`, `stuck_test` and `screenshots` is now the top of the
  west stair aisle.

## Screenshots (`tests/booth_crawl_shots.gd`)

- `stills.png`: the back of the theatre from the cross aisle; from the west aisle (also
  `back_wall_side.png`); the projector's beam on the screen.
- `crawl_sheet.png`: from the top of the west aisle, a zombie at the booth window, climbing out,
  then clambering along row L toward the camera (`crawl_*.png`, every 0.8 s).

## Tests

- `tests/booth_crawl_test.gd` (new): a zombie through the booth window, with the player east, west
  and in the middle of the cross aisle, as a walker and a runner. Each one crawled along the seats
  (never lower than the seat cushions), took the aisle on the player's side and reached the player
  in 15–16 s. `DONE fails=0`.
- `tests/nav_test.gd`: 28 barriers, 17 spots, 0 failures.
- `tests/stuck_test.gd`, 30 s per spot: 176 sent, 131 reached the player, 0 stuck (before this
  change: 127 reached, 0 stuck). At the top of the stair aisle (row L), 11 of 16 reached the player.
- `tests/feature_test.gd`, `tests/boss_reach_test.gd`, `tests/last_zombie_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd --fixed-fps 60`, run twice: round 4 with 27 and 28 kills, no script errors.
