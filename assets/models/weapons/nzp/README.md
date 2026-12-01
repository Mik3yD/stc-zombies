# NZ:P first-person guns

Arms-and-gun viewmodels from **Nazi Zombies: Portable** by the NZ:P Team —
https://github.com/nzp-team/assets (`source/models/weapons/`). Licensed under **CC BY-SA 4.0**
(see `LICENSE.md`, https://creativecommons.org/licenses/by-sa/4.0/).

| File | NZ:P source | Used for |
|---|---|---|
| `v_colt.glb` | `m1911/v_colt` | M1911 |
| `v_mp5k.glb` | `mp5k/v_mp5k` | MP5 |
| `v_db.glb` | `db_sawn/v_db` | Double Barrel |
| `v_357.glb` | `357/v_357` | Python |
| `v_trench.glb` | `trench/v_trench` | Remington 870, SPAS-12 |
| `v_garand.glb` | `garand/v_garand` | M14 |
| `v_stg.glb` | `stg/v_stg` | AK-47 |
| `v_bar.glb` | `bar/v_bar` | M60 |
| `v_spring.glb` | `spring/v_spring` | Barrett .50 |
| `v_bowie.glb` | `knife/v_bowie` | The knife (V) |

The Ray Gun has no NZ:P model: it is built from meshes in `scripts/ray_gun_model.gd`.

`g_*.glb` (same sources) are the guns alone, lying on their side, for the Mystery Box: the
arms and loose props (a speedloader, a spare shell) are cut away, and each gun is 1 unit long
with its barrel along +X.

## Changes made for STC Zombies (2026-11-30)

- Exported the arms-and-gun mesh from each `mesh.blend` with its rig and its NZ:P
  animation, sampled at 10 frames a second (frame 0 is the resting pose), with the first
  skin (`texture_0.png`, or `texture.png`) built in. The game plays its fire and reload parts.
  A `Sight` marker in each `v_*.glb` is the front sight in the resting pose. The script is
  `tools/asset-pipeline/nzp_viewmodel_to_glb.py` (flag `anim`).
- Moved each model into the view camera's space (x right, y up, looking down -z) and scaled it by 0.01.
- Left out the spare meshes, rigs and test objects kept in the source files.
- `v_colt`'s texture mapping is flipped top-to-bottom: its mesh was laid out for an
  upside-down copy of `texture.png` (the shipped `v_colt.mdl_0.pcx` is that way up).
- The `*_texture*.png` files next to the models are the built-in skins, which Godot copies
  out on import.

These changed files are shared under the same licence, CC BY-SA 4.0.
