# Cineplex: the second level (2026-11-30)

Mikey asked for stage 2 to be rebuilt after the real Scarborough cinema (5 reference photos). You
leave the theatre onto the second level, which looks down into the ground-floor lobby.

Mikey's choices:
- Ground floor: **later stage.** The lobby is built but can't be reached yet. The escalators are
  closed at the top.
- Signs: **generic names**, like the mall's stores.
- Sculptures: **original look-alikes**, not real characters.

## What changed

`scripts/level_builder.gd` `_cineplex()`:
- The round room is now a **ring walkway round an open atrium**. The outer wall is 11 m high and
  purple, with a cream band and a gold line.
- **Auditoriums 1 to 12** go round the ring. 1 is the theatre, through the corridor. Each one has a
  big glowing white number in a dark box with a light strip under it.
  - Zombies still break in through the boarded windows of 2, 3, 5, 6 and 8. These are the same 5
    wall segments as before.
  - 4, 7, 9, 10, 11 and 12 are closed double doors.
- The mall entrance, Mystery Box, Tough Nut perk and MP5 wall buy are in the same places. The
  concession island is gone, because the atrium is where it stood.

`scripts/cineplex_atrium.gd` (new):
- **Upper floor:** a ring (atrium opening 8.5 m in radius) with speckled cinema carpet, on the
  navmesh. The balcony edge is purple with a cream stripe.
- **Railing:** gold, with posts, rails and dark mesh panels. Behind it is an invisible 2.2 m wall,
  so nobody can fall or jump in.
- **Columns and ceiling:**
  - White round columns from the lobby floor to the ceiling, and clusters of steel tubes.
  - A dark blue ceiling with silver ducts, lighting trusses and hanging blue panels.
- **Hanging sculptures:** a retro rocket with a lit exhaust, a floating astronaut, a flying caped
  hero and a robot.
- **Ground-floor lobby** (scenery only for now):
  - A round **SODA FOUNTAIN** island with red dispensers.
  - A **SNACK BAR** with menu boards and a **COFFEE** corner.
  - A **SNACKS & DRINKS** counter with a blue sign and fridges.
  - An **ARCADE** with a row of cabinets, and two **PARTY ROOM** doors.
  - Ticket kiosks, queue posts with belts, and wet-floor cones.
  - A checkered floor at the foot of the escalators.
- **Escalators:** two, from the lobby up to the atrium edge, with glass sides and black handrails.
  A grille and an **ESCALATOR CLOSED** sign block the top.

## Screenshots (`tests/cineplex_shots.gd`)

| File | View |
|---|---|
| `cineplex_1_from_corridor.png` | coming out of the theatre corridor: auditorium numbers, railings, sculptures |
| `cineplex_2_down_into_lobby.png` | over the railing, down to the soda fountain |
| `cineplex_3_escalator_top.png` | the closed escalator |
| `cineplex_4_sculptures.png` | the rocket, astronaut, hero and robot |
| `cineplex_5_auditorium_doors.png` | the walkway, boarded windows and doors, the MP5 wall buy |
| `cineplex_6_lobby_floor.png` | the lobby: the escalators and the checkered floor |
| `cineplex_7_lobby_up.png` | looking up from the lobby |
| `cineplex_8_lobby_shops.png` | the snack bar, coffee and convenience counter |
| `cineplex_9_arcade_side.png` | the soda fountain and the numbered doors above |

## Tests

- `tests/nav_test.gd`:
  - Every Cineplex, corridor and food-court spot is reachable.
  - The only failures are the 17 from the projection booth window. The code before this change
    fails the same 17: booth zombies crawl along row L, off the navmesh.
  - The "cineplex" spot moved to (-24, 0, 25.5), because the old one is now in the atrium.
- `tests/layout_shots.gd`: the "cineplex_to_corridor" camera moved out of the atrium.
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd`: round 4, 27 kills, no script errors.
- `tests/stuck_test.gd`:
  - The test now lands booth zombies on row L and starts them crawling, as the game does. Before,
    it put them straight into a chase.
  - Each stuck report now names the window the zombie came from.
  - No zombie from a Cineplex window got stuck in any run.
  - The only stuck zombie is a projection-booth zombie east of the east stair aisle, at
    (4.8, 5.0, 25.8). It turns up in about half the runs, with and without this change (old code:
    stuck in 2 of 3 runs; new code: in 3 of 5). The theatre navmesh is identical before and after.
    The test's randomness varies from run to run, so earlier clean runs were luck. This is a
    separate theatre bug, now fixed: see `../booth-stuck-fix/`. After that fix, 5 runs in a row
    had stuck=0.
- `tests/booth_crawl_test.gd`: `DONE fails=0`.
- `tests/powerup_shots.gd` still puts its row at (-24, 0, 8.5), which is now over the atrium. It
  needs a new spot before it is run again.
