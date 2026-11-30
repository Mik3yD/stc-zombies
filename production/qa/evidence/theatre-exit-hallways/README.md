# Theatre exit hallways: evidence (2026-11-29)

Ported from the `Documents/stc-zombies` copy, where the hallways were built: the new
`stc_theatre.glb`, `stc_theatre_blockout.py`, and the theatre section of `scripts/level_builder.gd`.

| Check | Result |
|---|---|
| `tests/nav_test.gd` | barriers=31 (29 before + 2 lobby EXIT doors), spots=16, failures=0 |
| `tests/smoke_test.gd` (run with cheats_used set) | 4 rounds, no script errors |
| `tests/feature_test.gd` (run with cheats_used set) | DONE fails=0 |
| Player walk, cross aisle → tunnel → exit lobby | west OK in 4.6 s, east OK in 4.7 s |

Screenshots (1280x720, Compatibility renderer): `cross_aisle`, `west_mouth`, `west_in_hallway`,
`east_mouth`, `east_exit_lobby`, `west_lobby_door`.

Test runs were marked `cheats_used`, so nothing was reported to the live kill counter
(pending file still `[]` afterwards).
