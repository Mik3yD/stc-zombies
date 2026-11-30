# NZ:P gun models: evidence (2026-11-30)

The box gun is replaced by NZ:P arms-and-gun models (CC BY-SA 4.0, see
`assets/models/weapons/nzp/README.md`) for every weapon except the Plasma Popper, which
keeps its box. Model, size and field-of-view fit per weapon are in `data/weapon_models.json`.

- `<gun>.png`: held normally.
- `<gun>_pap.png`: Pack-a-Punched (light purple glow over arms and gun).
- `<gun>_aim.png`: aiming down sights. The front sight sits on the crosshair. Barrett and
  Plasma Popper aim shots are upgraded because the run Pack-a-Punches before aiming.

Taken with `tests/gun_shots.gd` (windowed, 1280x720) in the theatre cross aisle. The smoke and
feature tests pass. The "leaked at exit" warnings show up on the unchanged code too.
