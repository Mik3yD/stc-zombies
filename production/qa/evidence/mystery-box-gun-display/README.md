# Mystery Box gun display: evidence (2026-11-30)

The box now shows the gun as well as its name. While it rolls, the gun rises from the box to
just under the open lid and changes with the name every 0.12 s; then it shows the offered gun
until it is taken or the box closes. The teddy bear hides it. The guns are the NZ:P models with
the arms cut away (`assets/models/weapons/nzp/g_*.glb`), self-lit, sized by `box_length` in
`data/weapon_models.json`. The Plasma Popper has no model and shows a block in its colour.

- `box_rolling.png`: mid-roll. `box_offer.png`: the real offer after the roll.
- `box_<weapon>.png`: each weapon the box can give, set directly so all of them are covered
  (the prompt still names the real offer).
- `overview.png`: close-ups of nine of them.

The M1911's texture was fixed at the same time: see
`production/qa/evidence/nzp-gun-models/m1911*.png`.

Taken with `tests/box_shots.gd` (windowed, 1280x720). The smoke and feature tests pass.
