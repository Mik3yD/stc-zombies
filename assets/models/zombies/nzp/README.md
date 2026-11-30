# NZ:P zombie

From **Nazi Zombies: Portable** by the NZ:P Team — https://github.com/nzp-team/assets
(`source/models/ai/zfull/`). Licensed under **CC BY-SA 4.0** (see `LICENSE.md`,
https://creativecommons.org/licenses/by-sa/4.0/).

## Changes made for STC Zombies (2026-11-29)

- Converted `mesh.blend` (FullZombie mesh and ZombieRig armature) to `nzp_zombie.glb`.
- Cut the master "Zombie" animation into named clips using the frame ranges in NZ:P's
  `zombie_core.qc`: idle, walk, walk_b, walk_c, jog, run, swipe, rip_board, climb,
  death, death_b, death_c, window_attack. Played at 10 frames a second, as in NZ:P.
- Moved the model so its feet are at the origin.
- Removed the swastika emblem from the armband on six of the seven skins
  (`zombie_skin_0.png` to `zombie_skin_6.png`; skin 4 had none).

These changed files are shared under the same licence, CC BY-SA 4.0.
