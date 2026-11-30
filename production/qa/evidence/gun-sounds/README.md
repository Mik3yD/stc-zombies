# Gun sounds (2026-11-30)

## Reload sounds

Every gun's reload now plays NZ:P's recorded reload sounds (mag out, mag in, slide, bolt,
shells) instead of the synthesized clicks. Each sound plays on the frame of the reload
animation NZ:P plays it on, so it lines up with what the hands are doing, and the timing
stretches with the reload (it stays in sync with Speed Cola too). The pump shotguns play one
shell insert per shell loaded. Switching guns mid-reload stops the rest of the sounds. The
full list is in `assets/audio/nzp/README.md`; the frames are in `data/audio.json`.

`gun_sounds_test.log` is the output of `tests/gun_sounds_test.gd`: every reload sound loads and
falls inside its reload; real reloads of the M1911, Remington (3 shells), Barrett and Plasma
Popper play exactly their sounds in order (3 inserts for 3 shells). `DONE fails=0`. Then
`tests/feature_test.gd` ended `DONE fails=0`, and `tests/smoke_test.gd --fixed-fps 60` reached
round 3 with 27 kills and no script errors or missing-sound warnings.

## Gunshots

Every gun now fires a real recorded gunshot from Nazi Zombies: Portable (CC BY-SA 4.0, see
`assets/audio/nzp/README.md`) instead of the synthesized placeholders. Each gun model has a
sound to match it: M1911 = colt, MP5 = mp5k, M14 = garand, AK-47 = stg, the three shotguns =
shotgun, Python = 357, M60 = bar, Barrett = ptrs, Plasma Popper = raygun.

`waveforms.png`, top to bottom: colt, mp5k, garand, stg, shotgun, 357, bar, ptrs, raygun
(1.6 s wide). Each starts on the shot with no lead-in silence and fades out by its end.

Playback (`scripts/audio.gd`): gunshots have their own 4 voices (`gun_voices` in
`data/audio.json`). When all 4 are busy the oldest shot is cut, so automatic fire never drops
a shot and never uses up the voices for other sounds. Each shot's pitch varies by up to 4%
(`gun_pitch_variation`) so rapid fire doesn't sound identical.

Tests:
- `tests/gun_sounds_test.gd` (new): all 11 weapons' fire sounds load; 20 MP5 shots in a row
  each start playing; the other sound voices stay free. `DONE fails=0`.
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd --fixed-fps 60`: reached round 3 with 25 kills, no script errors and
  no missing-sound warnings.
