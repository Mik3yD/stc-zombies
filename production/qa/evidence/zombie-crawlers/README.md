# Zombie crawlers (2026-12-03)

Mikey asked for zombies that drop and crawl when their legs take a lot of damage without killing
them.

## How it works

- **Leg hits:** a bullet that hits a standing zombie below `leg_height` (0.8 m above its feet)
  counts as a leg hit. It still does normal body damage.
- **Dropping:** once its legs have taken `leg_damage_fraction` (60%) of the health it spawned
  with, and it is still alive, it drops and crawls. With an M1911 on a round-1 zombie (150 health)
  that's the 3rd leg shot.
- **Not affected:** bosses never crawl. Body shots, head shots, the knife and explosions don't
  count toward the legs.
- **Crawling:**
  - It moves at 0.8 m/s and still chases and attacks the player.
  - It isn't counted as the "last zombie" that runs to the player at the end of a round.
- **Hitbox:** a crawler lies on the floor. Bullets hit a capsule lying along its body, on its own
  physics layer (128) so nobody walks into it. A shot within 0.3 m of its head bone is a headshot.
- **Death:** a crawler that dies stays lying where it fell.

All the values are in `data/zombie_movement.json` under `"crawler"`.

## Animation

The model has no crawl clip, so `scripts/zombie.gd` builds one from the skeleton (`_make_crawler_clip`):
- the body is pitched face down (`pitch_degrees` 80) and laid along the floor (`model_offset`);
- the arms reach out ahead and pull back in turns, about once every 1.3 s;
- the head is raised to look ahead, and the spine twists a little with each pull;
- the legs trail straight behind.

## Code

- `scripts/zombie.gd`:
  - Adds `hit_region`, `head_position`, `leg_hit`, `become_crawler`, the crawler clip and the
    lying hitbox.
- `scripts/player.gd` `_shoot_ray`:
  - Asks the zombie which region was hit, and passes leg hits on to `leg_hit`.
  - Bullets can also hit a crawler's lying hitbox.

## Screenshots (`tests/crawler_shots.gd`)

| File | View |
|---|---|
| `crawler_1_side.png` | from the side, reaching with one arm |
| `crawler_2_side_later.png` | from the side, later in the stroke |
| `crawler_3_front.png` | from the front: head up, arms planted |
| `crawler_4_above.png` | from above: lying flat, legs trailing |
| `crawler_5_player_view.png` | what the player sees as it crawls toward them |

## Tests

`tests/crawler_test.gd` (new): `DONE fails=0`.
- Leg shots made it crawl after 3 shots (120 leg damage; it needs 90), and it was still alive.
- Its head stays low but above the floor (0.39 m up).
- It crawls toward the player at 0.8 m/s, reaches them and attacks.
- A shot at its head is a headshot and kills it.
- 3 body shots don't make it crawl.
- A boss shot in the legs keeps walking.

Regression:
- `tests/feature_test.gd`: `DONE fails=0`.
- `tests/smoke_test.gd`: round 4, 27 kills, no script errors.
- `tests/booth_crawl_test.gd`: `DONE fails=0`.
- `tests/stuck_test.gd`: 176 sent, 113 reached the player, stuck=0.
- `tests/gun_sounds_test.gd`: `DONE fails=0`.
- `tests/boss_reach_test.gd`: 6 cases, `DONE fails=0`.
