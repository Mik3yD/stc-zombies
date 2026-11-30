# Theatre layout changes (2026-11-30)

These changes follow Mikey's marked-up layout map.

- **Zombie windows:** removed both emergency exits beside the screen, the second east wall window
  and the west exit lobby door. The theatre now has 3: the east wall window (pit), the east exit
  lobby door, and the projection booth.
- **Second Chance Soda** moved from the pit to the east exit lobby, on its outer wall.
- **Rubble** (permanent, solid) fills the inner end of the east exit lobby: a fallen slab, broken
  chunks and a ceiling beam. The lobby's exit door window moved 1.3 m east, to the middle of the
  floor the rubble leaves. In its old spot, zombies heading for the hallway sometimes got stuck
  on the corner where the hallway meets the lobby.
- **Cinema Exit** (750) moved from the cross aisle to the west exit lobby's outer wall. It opens
  into a new corridor that runs west along the back of the theatre, then north into the Cineplex
  through wall segment 3. The cross aisle's west wall is now solid.
- **Cineplex:** Auditorium 2's boarded door moved one wall segment north (segment 4 → 5). In
  its old spot, the area outside it, where zombies spawn, overlapped the new corridor.

Screenshots from `tests/layout_shots.gd` (`sheet.png` has all nine, in order): the screen wall
with no windows; the east wall; the cross aisle's west wall; the Cinema Exit in the west lobby;
the rubble and the exit window; the soda machine and the exit window; the corridor from the door;
the corridor's north leg; the corridor opening seen from the Cineplex.

Tests:
- `tests/nav_test.gd`: 28 barriers, 17 spots (new: the corridor; the east lobby spot moved
  clear of the rubble), 0 failures.
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd --fixed-fps 60`, run 3 times: rounds 3, 3 and 4 with 27 kills each, no
  stuck zombies. Before these changes it reached round 4 with 43 kills. With fewer windows,
  zombies arrive more slowly.
