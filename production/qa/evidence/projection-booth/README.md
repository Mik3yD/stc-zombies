# Theatre projection booth (2026-11-30)

There is a projection booth behind the theatre's back wall, above the top row (J). Its window is
a boarded barrier, so zombies spawn in the booth, tear the boards off and climb through onto row J.
The projector shines through the window onto the screen. The window frames the beam, so it lands on
the screen as a lit rectangle. Any zombie walking up to the window, tearing at the boards or
climbing through stands in the beam, and its shadow shows on the screen.

Captured with `tests/booth_shots.gd`. The test clears the round's zombies and sends one zombie in
through the booth window.

- `sheet.png`, left to right and top to bottom: the beam on the empty screen; the booth window up
  close; the zombie walking up to the window (00, 01); tearing at the boards (03); climbing through
  (06); the screen empty again once it is through (07, 09); the view from the front row.
- `screen_beam.png`, `booth_close.png`, `booth_from_front.png`, `zombie_00_screen.png`,
  `zombie_01_screen.png`, `zombie_06_screen.png`, `zombie_07_screen.png`: full-size copies.

Changes that let the shadows show:
- `project.godot`: 32-bit shadow maps (`atlas_16_bits=false`). With 16-bit shadow maps over the
  38 m throw, the screen was shaded by the wall just behind it.
- The screen, the "NOW SHOWING" title, the booth window's boards and the seats in rows F–J don't
  cast shadows. Without that, the screen shades itself, the title blacks out the middle, the boards
  block the light, and the back rows block the lower half.

Tests: `tests/feature_test.gd` ended with `DONE fails=0`. `tests/nav_test.gd` checked 32 barriers,
the booth window included, with 0 failures. `tests/smoke_test.gd --fixed-fps 60` reached round 4
with 43 kills and no script errors.
