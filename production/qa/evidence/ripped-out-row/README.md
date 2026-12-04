# Row L ripped out, lobby blocked with seats (2026-12-03)

Mikey asked for the seats under the projection booth window to look ripped out, for two reasons:
- zombies falling out of the window should walk normally to get out of the seat area;
- players should be able to run through the row from either side.

Mikey also asked for the rubble in the east exit lobby to become a pile of those ripped-out seats,
as if someone had blocked the area off with them.

## Row L

`art/blender/stc_theatre_blockout.py`, re-exported to `assets/models/theatre/stc_theatre.glb`.

The middle run of the top row (L, the 10 seats between the two stair aisles, x -2.8..2.8) is gone,
along with its arm standards and its collider. What's left shows there were seats there:
- torn bolt plates where each seat was bolted down;
- snapped-off arm standards, some bent over;
- scraps of seat fabric and foam on the floor;
- three of the ripped-out seats thrown onto row K's seats: one upside down, one on its side, one
  face down.

None of the leftovers have collision, and they're all under 0.2 m tall, so the row is clear floor
from one stair aisle to the other.

The rest of the theatre is unchanged: the same seed gives the same torn and broken seats.

## Booth zombies walk out

`scripts/zombie.gd`, `scripts/level_builder.gd`:
- Zombies through the booth window now drop onto row L's floor. Before, they landed on the seat
  cushions.
- They walk upright along the row to the stair aisle on the player's side, at their own speed
  (walkers walk, runners run). Before, they clambered along the seats at 0.9 m/s.
- If the player is up on the row, the zombie comes along the row to them and attacks there.
- The row is too narrow for the navmesh (1 m between the row K seat backs and the back wall), so
  zombies on it walk straight along it, as before.

Renames:
- The state `CRAWLING` is now `ROW_WALK`.
- `crawl_exits` is now `row_exits`.
- `crawl_speed` is gone from `data/zombie_movement.json`.

These renames keep "crawl" for the legless crawlers only.

## The seat blockade

`scripts/level_builder.gd` `_seat_blockade` replaces `_lobby_rubble`:
- It fills the same spot, the inner end of the east exit lobby, with about 60 theatre seats heaped
  up to about 2.3 m.
- The seats are a mix of intact, torn, broken and ripped-out (with a standard still on). They reuse
  the theatre model's own seat meshes.
- One invisible box, the same footprint as the old rubble, makes it solid. It's too tall to stand
  on, and zombies path around it as before.

## Screenshots (`tests/booth_walk_shots.gd`)

| File | View |
|---|---|
| `row_from_west_aisle.png` | along row L from the top of the west stair aisle: plates, stubs, scraps |
| `row_from_east_aisle.png` | the same from the east aisle |
| `row_from_below.png` | from row H: the gap under the booth window, seats thrown onto row K |
| `seat_pile.png` | the east exit lobby blocked by the heap of seats |
| `seat_pile_from_door.png` | the heap from beside the exit door |
| `walk_04.png` – `walk_06.png` | a zombie through the booth window, landing and walking along the row |

## Tests

`tests/booth_walk_test.gd` (was `booth_crawl_test.gd`): `DONE fails=0`.
- Row L is clear from aisle to aisle: a player-sized capsule swept along it hits nothing.
- With the player on the east side, the west side and in the middle of the cross aisle, as a
  walker and as a runner:
  - the zombie walks along row L on its floor (y 5.00), at its own speed;
  - it takes the aisle on the player's side and reaches the player.
- With the player standing on row L, the zombie walks along the row to them and attacks.

Regression:
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd`: round 3 cleared, 27 kills, no script errors.
- `tests/stuck_test.gd`: 176 sent, 112 reached the player, stuck=0.
- `tests/boss_reach_test.gd`: 6 cases, `DONE fails=0`.
- `tests/crawler_test.gd`: `DONE fails=0`.
- `tests/nav_test.gd`: the same 17 failures as before, all from the booth window. Booth zombies
  walk along row L, off the navmesh, until they reach a stair aisle.
