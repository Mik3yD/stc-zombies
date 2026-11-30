# Mystery Box sounds (2026-11-30)

The Mystery Box plays NZ:P's box sounds (CC BY-SA 4.0, see `assets/audio/nzp/README.md`), where
NZ:P plays them (`mystery_box.qc` in https://github.com/nzp-team/quakec):

- **Paying:** the purchase sound, then the box's music-box jingle (`box_open`) as the lid opens.
  It plays from the box, so it gets quieter with distance.
- **Lid closing** (gun taken, offer timed out, or box landed somewhere new): `box_close`, which
  also cuts off the jingle if it is still playing. The jingle runs about 5.5 s and the box spins
  for 3.5 s, so its last bars play over the offered gun.
- **Teddy bear:** the refund ka-ching and the teddy's giggle from the box, then 2.5 s later, as
  the box leaves, "bye bye" heard everywhere.
- **Too few points**, at the box or any other buy: NZ:P's deny buzz (`deny_buy`), plus the
  existing "Not enough points" message.

`box_sounds_test.log` is the output of `tests/box_sounds_test.gd`, which runs at 4x speed and
records each sound as it starts: deny with 100 points; purchase, then the jingle from the box;
the lid sound on taking the gun; spinning until the teddy bear turns up, then purchase and
giggle; "bye bye", then the lid at the new spot. `DONE fails=0`.

Other tests: `tests/feature_test.gd` `DONE fails=0`; `tests/gun_sounds_test.gd` `DONE fails=0`;
`tests/smoke_test.gd --fixed-fps 60` reached round 3 with 26 kills, no script errors. An earlier
run of the smoke test stalled in round 1 (the test bot took a long time to kill zombies chasing
it). Nothing in this change affects gameplay; the rerun matched earlier runs.
