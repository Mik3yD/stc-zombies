# Zombies getting stuck, and the last zombie sprinting (2026-11-30)

Mikey reported zombies stuck at the foot of the stairs by the M14 wall buy (cross aisle, east side).

## Causes

- **Paths cut corners.** The navmesh outline could stray up to 1.3 m from the real edges (Godot's
  default `edge_max_error`). Paths beside the seating block and the hallway walls ran across ledge
  and wall corners, and zombies walked into them.
- **Zombies couldn't climb the seat risers.** The risers are 0.45 m high. A CharacterBody3D can't
  step up a ledge at all, so a zombie whose path ran over a riser edge pushed against it forever.

## Fixes

- `scripts/main.gd`: `edge_max_error = 0.3`, so the navmesh follows the real edges.
- `scripts/zombie.gd`, using the values in `data/zombie_movement.json`:
  - **Step up:** a zombie blocked by a wall steps up onto anything up to 0.5 m high, if there is room.
  - **Sidestep:** a zombie that hasn't moved 0.5 m in 1.5 s (and isn't near the player or
    attacking) walks sideways for 0.6 s and finds a new path.
  - **Hop:** after 5 s stuck, it jumps to the next point on its path (at most 2 m away).
  - **Respawn:** after 10 s stuck, if it is at least 8 m from the player, off screen and not a
    boss, it is removed and the round spawns it again.
  - **Last zombie:** when no zombies are left to spawn and only one is alive, it sprints (4.6 m/s).
    Bosses keep their own speed.

## Results

`tests/stuck_test.gd`: 2 zombies (one runner, one walker) from every open window within 45 m of each
of 12 player spots, 30 s per spot. A zombie counts as stuck if it hasn't moved for 7 s and isn't
within 2.5 m of the player.

| | Sent | Reached the player | Stuck |
|---|---|---|---|
| Before | 176 | 113 | 16 |
| After | 176 | 127 | 0 |

The fixes used: 181 step-ups, 22 sidesteps, 1 hop, 0 respawns. Behind row J, 4 of 16 zombies
reached the player before and 11 of 16 after.

`tests/stuck_spot_shots.gd` puts the player in the pit below the reported spot, looking up at it,
and sends 2 runners from each theatre window. `sheet.png` shows the view at 4, 7, 10, 13, 16 and
19 s (`aisle_*.png` full size). All 6 zombies arrived within 7 s, with no step-ups, sidesteps or
hops needed.

Other tests:
- `tests/last_zombie_test.gd`: with zombies still to spawn, a lone zombie keeps walking; once none
  are left, it sprints at 4.6 m/s. `DONE fails=0`.
- `tests/nav_test.gd`: 28 barriers, 17 spots, 0 failures.
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd --fixed-fps 60`, run 3 times: rounds 3, 4 and 3 with 27 kills each, no
  script errors.

## Cost

The navmesh has 1,277 polygons instead of 416. A bake takes 88 ms instead of 52 ms. The game
re-bakes when a door opens, on a background thread, so this doesn't cause a hitch.
