# Gun fire animations (2026-11-30)

Each shot plays the NZ:P fire frames for that gun (`fire_frames` in `data/weapon_models.json`).
The animation never runs longer than the gun's time between shots. A reload cuts it off.

Captured with `tests/gun_shots.gd`. After the reload shots, it fires one round from each gun and
takes a screenshot at 25% and at 60% of the way through the fire animation.

- `fire_sheet_1.png`: every gun at 25% (recoil kick and muzzle flash), plus the Remington at 60%.
- `fire_sheet_2.png`: the Barrett at 25% and 60%, the SPAS-12 at 60%, and three guns at rest to compare.
- `remington_fire_60.png`: the left hand pumps the slide.
- `barrett_fire_60.png`: the right hand works the bolt.

Tests: `tests/feature_test.gd` ended with `DONE fails=0`. `tests/smoke_test.gd --fixed-fps 60` reached round 4 with 43 kills and no script errors.
