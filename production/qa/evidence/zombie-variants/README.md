# Zombie variants and the boss variant (2026-12-03)

Mikey asked for a few more zombie variations, with slightly different movements, colours and
textures, and for the bosses to be their own zombie variant.

## Variants

`data/zombie_variants.json` (new) holds the variants. `scripts/zombie_variants.gd` (new) applies
them. Each zombie picks one variant by weight, on top of the 7 skins and 3 walk cycles it already
picked from:

| Variant | Weight | Look | Movement |
|---|---|---|---|
| fresh | 3 | the skin as it is | normal tempo, a slight stoop |
| rotten | 2 | green-tinted, patches of grey-green mould | slow (0.88×), hunched, head cocked and drooping |
| bloody | 2 | dark red blood splatter | fast (1.1×), leaning forward with its chin up |
| pale | 2 | washed out and cold, with dark purple veins | 0.94×, upright and tall, head cocked well over, limping |
| charred | 1 | burnt black, with glowing orange embers in the cracks | 1.05×, hunched, slight limp |

How it works:
- **Look:**
  - The variant's tint and texture treatment are painted over the zombie's skin when the game runs,
    using noise.
  - The result is cached, so zombies with the same skin and variant share one material.
  - Charred and the boss also get a glow texture, so only their cracks glow.
- **Movement:**
  - `tempo` speeds up or slows down the zombie's animations, and its walking speed with them.
  - The posture bends bones on top of every animation frame:
    - `hunch_degrees` bends the upper back;
    - `lean_degrees` bends the lower back;
    - `head_tilt_degrees` cocks the head to a random side;
    - `head_droop_degrees` drops the chin;
    - `limp_degrees` rocks the body side to side while walking.
- **Size:** each variant has a height range (0.93–1.1 × 1.8 m), and the headshot height scales with it.
- **Crawlers:** a zombie whose legs were shot out drops its posture and uses the crawl animation, as
  before.
- **Headshots follow the head:**
  - A hunched or drooping zombie's head is lower, so the headshot height now moves with its neck
    (`current_head_height` in `scripts/zombie.gd`).
  - Before this, a shot at a hunched zombie's lowered head counted as a body shot.

## The boss variant: "brute"

Bosses always use the `"boss"` entry:
- grey hide with molten red cracks that glow;
- a heavy, slow walk (tempo 0.82), hunched forward, chin up, with a slight sway;
- scrap-metal armour fixed to its bones, so it moves with the animation:
  - plates on both shoulders, with rivets and a spike each;
  - a plate strapped across the back, with a row of spikes;
- glowing red eyes, with a small red light on its face.

The boss's health, damage, size and speed type still come from `data/boss_rounds.json`. Its
tempo makes it 0.82× as fast as before.

## Screenshots (`tests/zombie_variant_shots.gd`)

| File | View |
|---|---|
| `variants_line_idle.png`, `variants_line_walk.png`, `variants_line_walk_b.png` | all five variants in a row in the cross aisle, standing then walking |
| `variants_close_left.png` | fresh, rotten and bloody up close |
| `variants_close_right.png` | charred (embers), pale (veins) and bloody up close |
| `variants_boss.png`, `variants_boss_head.png` | the boss: shoulder plates, spikes, red eyes, glowing cracks |
| `variants_boss_back.png` | the boss from behind |

## Tests

`tests/zombie_variants_test.gd` (new): `DONE fails=0`.
- Over 4000 picks, each variant comes up in line with its weight.
- A boss always gets the boss variant.
- Each variant's skin looks different. Zombies with the same skin and variant share a material.
- Charred and the boss glow.
- Tempo 0.8 makes a zombie 0.8× as fast.
- A hunched zombie's head is lower and further forward, and a head tilt turns the head 25°.
- A shot at a hunched zombie's head is a headshot (a chest shot is still a body shot).
  - Checked against the code without the fix: that check fails (`DONE fails=1`).
- The boss wears armour on 4 bones and its eyes glow. An ordinary zombie has no armour.

Regression:
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/crawler_test.gd`: `DONE fails=0`.
- `tests/booth_walk_test.gd`: `DONE fails=0`.
- `tests/boss_reach_test.gd`: 6 cases, `DONE fails=0`.
- `tests/boss_round_timer_test.gd`: `DONE fails=0` (the boss is slower now).
- `tests/stuck_test.gd`: 176 sent, 112 reached the player, stuck=0.
- `tests/smoke_test.gd`: into round 4, 31 kills, no script errors.
  - 24 of the 31 kills were headshots; before the variants, almost all were.
  - The smoke test aims at a fixed 1.62 m above the feet, which goes over the heads of short and
    hunched zombies. A player aims at the head itself, and those shots count (see above).
