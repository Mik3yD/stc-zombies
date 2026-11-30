# Perk machine sounds (2026-11-30)

Perk machines now make sounds, following NZ:P's perk machines (`perk_a_cola.qc` in
https://github.com/nzp-team/quakec):

- **Buying a perk:** the purchase sound, then from the machine the vend clunk (NZ:P
  `vend.wav`) and the machine's jingle, and 0.5 s later the drinking sound (NZ:P
  `perk_drink.wav`).
- **Idle:** every 30–60 s a powered machine has a 15% chance to play its jingle, from the
  machine, so you hear it when you're nearby. Machines that need power stay quiet until it's on;
  Second Chance Soda needs no power, so it can play from the start. These numbers are in
  `data/audio.json` under `perk_jingle`.
- **Too few points:** the deny buzz from the Mystery Box change.

The four jingles are original tunes, made by `tools/generate_sounds.gd` (`_perk_jingle`), one
per perk: Tough Nut Cola is a slow, heavy minor march; Fast Hands Fizz a quick bouncy run;
Rapid Fire Root Beer a driving repeated-note riff; Second Chance Soda a gentle lullaby. Each
ends with a fizz of bubbles. NZ:P's own jingles weren't used: they cover another game's perk
songs. `jingle_waveforms.png` shows them top to bottom in that order (7 s wide).

`perk_sounds_test.log` is the output of `tests/perk_sounds_test.gd` (jingle chance forced to
100%): before the power only Second Chance played; after it each machine played its own
jingle; buying each perk played purchase, vend and its jingle, then the drink. `DONE fails=0`.

Other tests: `tests/feature_test.gd` and `tests/box_sounds_test.gd` `DONE fails=0`;
`tests/smoke_test.gd --fixed-fps 60` reached round 3 with 25 kills, no script errors.
