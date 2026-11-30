# Hit points popups: evidence (2026-11-29)

Every bullet, pellet or knife hit that lands on a living zombie gives +10 and shows "+10" beside
the points; the killing hit too, followed by the kill bonus (+50 body, +90 headshot, +120 knife).
Totals per kill are unchanged (60 / 100 / 130). Popups made in the same frame stack downwards.

| Run (round 1, cross aisle, zombie 5 m away) | Points events |
|---|---|
| M1911, body shots | +10, +10, +10, +10, +50 → 590 |
| Double Barrel, one blast | +10, +10, +90 (headshot kill) → 610 |

`pistol_kill.png` and `shotgun_kill.png` are taken just after each kill. Feature and smoke tests
pass. Run from the committed files only (no uncommitted zombie-model work).
