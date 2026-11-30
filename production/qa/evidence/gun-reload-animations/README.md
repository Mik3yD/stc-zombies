# Gun reload animations: evidence (2026-11-30)

Every NZ:P gun now plays NZ:P's own reload animation instead of the old dip-and-tilt. The
frames are NZ:P's reload range for that gun (`reload_frames` in `data/weapon_models.json`,
from NZ:P's `weapon_stats.qc`), stretched to the gun's reload time, so Fast Hands speeds the
animation up too. The trench gun (Remington 870, SPAS-12) loops its shell-insert frames once
per shell loaded, up to four. Switching guns mid-reload returns to the resting pose. The
Plasma Popper has no model and keeps the dip-and-tilt.

`<gun>_reload_30.png` / `<gun>_reload_60.png`: 30% and 60% through a reload from an empty
magazine. The ammo counter in these shots is stale (the test empties the magazine without
refreshing the HUD). `overview_*.png` put them side by side.

Taken with `tests/gun_shots.gd` (windowed, 1280x720). The smoke and feature tests pass.
