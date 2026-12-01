# Power-up designs (2026-11-30)

Mikey asked for a nice design for all the power-ups. Before, each one was a glowing cube with its
name above it.

`scripts/powerup.gd` now builds a small 3D object for each kind, from primitive meshes (no art
files):

| Power-up | Object |
|---|---|
| Max Ammo | an olive ammo crate with brass rounds standing on its lid |
| Insta-Kill | a bone-white skull with glowing red eyes |
| Double Points | a spinning gold coin stamped "x2" on both faces |
| Nuke | a finned bomb with a yellow-and-black hazard band and a trefoil |
| Carpenter | a claw hammer resting on a plank |

Each one bobs and turns above a glowing ring on the floor, inside a faint column of its colour,
with sparkles rising around it and its name above. Pick-up, lifetime and the blink before it
expires are unchanged.

Screenshots from `tests/powerup_shots.gd`, in the Cineplex lobby: `powerup_0_all.png` all five in
a row; `powerup_1` to `powerup_5` each up close. `sheet.png` has the five close-ups and the row.

Tests: `tests/feature_test.gd` (power-up pick-ups) and `tests/boss_round_timer_test.gd` (the boss's
retreat Max Ammo) `DONE fails=0`. `tests/smoke_test.gd`: round 4, 27 kills, no script errors.
