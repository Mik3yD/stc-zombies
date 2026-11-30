# STC Zombies

Round-based zombies survival set in Scarborough Town Centre, built in Godot 4.3+.
The gameplay loop is modelled on NZ:P (nzp.gay). Everything is written from scratch in GDScript, with no NZ:P code or assets.

## Run it
1. Install Godot 4.3 or newer (standard version, not .NET) from godotengine.org.
2. Open Godot, click **Import**, and pick `project.godot` in this folder.
3. Press **F5** (Run Project).

## Controls
| Action | Key |
|---|---|
| Move / sprint / jump | WASD / Shift / Space |
| Shoot / aim | Left mouse / right mouse |
| Reload | R |
| Buy / use (hold to rebuild boards) | E |
| Knife | V |
| Switch gun | Q, 1/2 or mouse wheel |
| Free the mouse | Esc |
| Restart after game over | Enter |

## What's in this version (greybox)
- **Map (based on the real STC upper level):**
  1. **Theatre (start):** Built in Blender from the real reference photos and seat map (`assets/models/theatre/stc_theatre.glb`). You spawn on the cross aisle, level with the Cineplex door. The front block AA–HH sits in a pit 1.6 m lower, and the stadium block A–J climbs to the back wall with two stair aisles. It has detailed seats, torn and broken seats, ripped-out seats lying around, wall panels with star lights, and a curved screen. Zombies come through the boarded emergency exits by the screen and the side exits. **Exit hallways:** a tunnel runs down each side between the wall and the F–J side seats, at cross-aisle height. It opens into the room at row E, goes through the back wall and opens up into an exit lobby with a boarded EXIT door that zombies break through.
  2. **Cineplex lobby (750):** The round lobby with concessions. Zombies break out of Auditoriums 2–6.
  3. **Mall Entrance (1000):** The curved corridor west past the cheesecake shop, into the food court.
  4. **Debris (1250):** The upper-level loop around the central block of stores.
  - Store names are generic stand-ins. Change them in `STORES` in `scripts/level_builder.gd`.
- **Rounds:** Zombie count and health scale each round. Walkers turn into runners, then sprinters by round 10.
- **Barriers:** There are 23 boarded windows, doors and storefronts. Zombies spawn outside, tear the boards off and climb in. Hold E to rebuild a board for +10 points.
- **Points:** +10 for every bullet or knife hit (the killing one too), then a kill bonus of +50, +90 for a headshot or +120 for a knife kill (60, 100 and 130 in all). You start with 500.
- **Wall buys:** M14 (500) and Double Barrel (500) in the theatre, MP5 (1000) in the Cineplex, Remington 870 (1200) in the corridor, and another M14 in the upper loop.
- **Mystery Box:** 950. It starts in the Cineplex, and the teddy bear can move it to the food court or the upper loop.
- **Power switch:** In the food court. Turning it on powers the perks and Pack-a-Punch.
- **Perks:** Second Chance Soda (500, solo self-revive, works without power), Tough Nut Cola (2500, 250 HP), Fast Hands Fizz (3000, faster reloads) and Rapid Fire Root Beer (2000, faster fire rate).
- **Pack-a-Punch:** 5000. Doubles damage and ammo, and gives the gun a Scarborough-themed name.
- **Power-ups:** Max Ammo, Insta-Kill, Double Points, Nuke and Carpenter.

## Project layout
```
scenes/main.tscn          Entry scene (everything is built in code)
scripts/game.gd           Autoload "Game": rounds, spawning, points, power-ups, zones
scripts/level_builder.gd  The map layout: walls, windows, doors, props. Edit this to change the map
scripts/player.gd         FPS controller, guns, knife, perks, downed/revive
scripts/zombie.gd         Zombie AI: approach window → break boards → climb in → chase
scripts/weapons.gd        All weapon stats and Pack-a-Punch names
scripts/barrier.gd, door.gd, wall_buy.gd, mystery_box.gd, perk_machine.gd,
power_switch.gd, pack_a_punch.gd, powerup.gd, hud.gd, geo.gd
assets/models/theatre/    stc_theatre.glb, exported from Blender (don't edit by hand)
art/blender/              Blender source for the theatre (ignored by Godot)
tests/                    Headless tests (see below)
```

## Editing the theatre in Blender
1. Open `art/blender/stc_theatre_blockout.blend` in Blender, or open `stc_theatre_blockout.py` in the Scripting tab.
2. Change the settings at the top of the script (rows, seat counts, damage counts), then **Run Script**.
3. It rebuilds the room and exports `assets/models/theatre/stc_theatre.glb` straight into this project. Godot reimports it the next time you switch to the editor.

Godot import hints in the object names: `-col` adds collision, `-colonly` is an invisible collider (seat rows, slopes over the stairs), and `-convcol` gives the loose seats convex collision. The player and zombies can't climb steps, so the stepped floors are visual only and hidden slopes carry them. Walls, windows, the door, wall-buys and the perk are still built in `scripts/level_builder.gd`.

## Tests
```
godot --headless --path . -s tests/feature_test.gd --fixed-fps 60   # buys everything, checks results
godot --headless --path . -s tests/smoke_test.gd --fixed-fps 60     # plays 3 rounds automatically
godot --headless --path . -s tests/nav_test.gd --fixed-fps 60       # checks zombies can reach every area from every window
```

## Roadmap (from the pitch doc)
1. Swap greybox for real models, sounds and music (zombie groans, gun sounds, round-change jingle).
2. Boss rounds every 10–15 rounds. One recurring main boss that you weaken each fight, then new bosses that get bigger each time.
3. The flooded lower level with a horde event.
4. Community kill counter: a small online backend that every game reports kills to. The lower level unlocks for everyone when it reaches 1,000,000.
5. Co-op multiplayer and a mobile/web export.
