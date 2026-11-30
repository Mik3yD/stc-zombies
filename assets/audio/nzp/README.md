# NZ:P gun, knife, Mystery Box and perk sounds

Gunshot, reload, knife, Mystery Box and perk machine recordings from **Nazi Zombies: Portable** by the NZ:P Team —
https://github.com/nzp-team/assets — licensed under **CC BY-SA 4.0**
(see `LICENSE.md`, https://creativecommons.org/licenses/by-sa/4.0/).

| File | NZ:P source (`shoot.wav`) | Used for |
|---|---|---|
| `gun_colt.wav` | `pc/nzp/sounds/weapons/colt/` | M1911 |
| `gun_mp5k.wav` | `pc/nzp/sounds/weapons/mp5k/` | MP5 |
| `gun_shotgun.wav` | `common/sounds/weapons/shotgun/` | Double Barrel, Remington 870, SPAS-12 |
| `gun_357.wav` | `common/sounds/weapons/357/` | Python |
| `gun_garand.wav` | `pc/nzp/sounds/weapons/garand/` | M14 |
| `gun_stg.wav` | `common/sounds/weapons/stg/` | AK-47 |
| `gun_bar.wav` | `pc/nzp/sounds/weapons/bar/` | M60 |
| `gun_ptrs.wav` | `pc/nzp/sounds/weapons/ptrs/` | Barrett .50 |
| `gun_raygun.wav` | `pc/nzp/sounds/weapons/raygun/` | Plasma Popper |

## Knife sounds

From `common/sounds/weapons/knife/`: `knife_swing.wav` (`knife.wav`), `knife_hit_wall.wav`
(`knife_hit.wav`) and `knife_hit_body.wav` (`knife_hitbod.wav`). Converted like the rest, with
the peak set to -1.5 dBFS.

## Mystery Box, perk machine and buying sounds

| File | NZ:P source | Plays |
|---|---|---|
| `box_open.wav` | `pc/nzp/sounds/machines/mbox_open.wav` | the box opening, with its jingle |
| `box_close.wav` | `pc/nzp/sounds/machines/mbox_close.wav` | the lid closing |
| `box_teddy_giggle.wav` | `common/sounds/misc/giggle.wav` | the teddy bear turning up |
| `box_bye_bye.wav` | `pc/nzp/sounds/pu/byebye.wav` | the box leaving |
| `deny_buy.wav` | `common/sounds/misc/denybuy.wav` | buying with too few points |
| `perk_vend.wav` | `common/sounds/machines/vend.wav` | a perk machine vending a bottle |
| `perk_drink.wav` | `common/sounds/machines/perk_drink.wav` | drinking a perk |

Converted like the rest, with the peak set to -1.5 dBFS.

## Reload sounds

`reload_<gun>_<part>.wav` come from `pc/nzp/sounds/weapons/<gun>/<part>.wav`, for example
`reload_colt_magout.wav` from `colt/magout.wav`. `reload_bolt_*` come from `boltaction/`.

| Gun | Sounds, in order (NZ:P animation frame) |
|---|---|
| M1911 | colt magout (5), magin (12), slide (18) |
| M14 | garand clipout (5), clipin (13), boltrelease (15) |
| Double Barrel | shotgun open (6), out (12), in (20), close (26) |
| MP5 | mp5k magout (16), magin (31), slap (39) |
| Remington 870, SPAS-12 | shotgun insert (19), once per shell |
| AK-47 | stg magout (15), magin (28), boltback (37), boltrelease (41) |
| Python | 357 open (5), out (9), in (15), close (20) |
| M60 | bar magout (6), magin (19), maghit (23) |
| Barrett .50 | boltaction boltup (15), boltback (16), insert (20), boltforward (25), boltdown (27) |
| Plasma Popper | raygun open (10), out (19), in (33), close (41) |

The frames are the ones NZ:P plays each sound on (`source/shared/weapon_stats.qc` in
https://github.com/nzp-team/quakec), so each sound lands on the matching moment of the gun's
NZ:P reload animation. The Plasma Popper has no NZ:P model, so it uses the Ray Gun's sounds and
frames over its own reload.

## Changes made for STC Zombies (2026-11-30)

With ffmpeg: converted to 16-bit, 44.1 kHz mono; cut the silence before the shot; cut the tail
short with a fade-out (0.45 s for the MP5 up to 1.6 s for the Barrett), so fast fire doesn't
blur; lowered by 3 dB and peak-limited to about -1 dBFS. Reload sounds: converted the same way, with the silence before
each one cut and the peak set to -3 dBFS; garand `clipout` was cut to 0.8 s with a fade-out.
In-game loudness is set in `data/audio.json`.

These changed files are shared under the same licence, CC BY-SA 4.0.
