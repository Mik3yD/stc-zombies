# Ray Gun (2026-11-30)

Mikey asked for the Plasma Popper to be renamed the Ray Gun and to look futuristic. Before, it had
no model: a plain green box in the hand and a green block in the Mystery Box.

## Rename

- The weapon id is now `ray_gun` everywhere: `scripts/weapons.gd` (including the Mystery Box
  pool), `data/audio.json`, `data/weapon_models.json`, `tests/gun_shots.gd` and
  `tests/gun_sounds_test.gd`.
- Its name is "Ray Gun". The Pack-a-Punch name (Popcorn Apocalypse) and its stats are unchanged.

## Look

`scripts/ray_gun_model.gd` (new) builds an original sci-fi pistol from primitive meshes:
- a white shell over a graphite frame, with glowing green vent slits and small swept fins;
- a glass plasma cell on the spine, with a glowing core and metal end caps;
- a raked grip with a glowing strip, and a trigger in a guard;
- three glowing coil rings round the barrel, brighter toward the muzzle;
- a forked emitter tip holding a glowing charge;
- a holographic green sight on a tall post, so the barrel sits under the line of sight when aiming.

How it's wired in:
- `data/weapon_models.json`: `"builder": "ray_gun"` tells `scripts/player.gd` (in the hand) and
  `scripts/mystery_box.gd` (over the box) to build it in code instead of loading a model.
- Its `"Sight"` marker is where aiming lines up.
- `muzzle_color` (new, any weapon) makes its muzzle flash green.
- Pack-a-Punch gives it the same purple glow as the other guns.
- It has no reload animation: while reloading it tilts down out of view, as the old box gun did.

## Screenshots

| File | View |
|---|---|
| `ray_gun.png` | held at the hip |
| `ray_gun_aim.png` | aiming down the holo sight |
| `ray_gun_pap.png` | Pack-a-Punched |
| `ray_gun_fire_25.png` | firing: the green flash lights the theatre |
| `ray_gun_reload_30.png` | reloading: the gun is tilted down out of view |
| `box_ray_gun.png` | offered by the Mystery Box |

## Tests

- `tests/gun_sounds_test.gd`: `DONE fails=0`. The Ray Gun reload sounds all play.
- `tests/feature_test.gd`: `DONE fails=0`.
