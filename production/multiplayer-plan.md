# STC Zombies: 4-player co-op on mobile

Mikey's call (2026-12-06): **same Wi-Fi first; friends online with a room code later.** No
matchmaking with strangers for now.

## How it works

One device **hosts**: it runs the zombies, rounds, spawning, points, doors, the box, power-ups and
game over. Up to three others **join** it over the Wi-Fi.

Each device runs **its own player**: it moves, aims and shoots, so controls feel instant. It sends
the host where its player is and what it hit; the host decides the damage and the points, and
sends everyone the zombies, points and events. Teammates show up as coloured figures (P1 blue, P2
red, P3 green, P4 yellow).

Godot's own networking (ENet over UDP) carries it: no plugin or outside service. On the Wi-Fi,
joiners find the host automatically (the host announces itself on the network), so nobody types
an IP address.

**Room codes later:** the same game code runs; only how devices find each other changes. A small
server (like the kill counter's) relays the traffic, and a room code stands in for the Wi-Fi
announcement. Nothing in stages 1-3 needs redoing for it.

## Stages

| # | Stage | Status |
|---|-------|--------|
| 1 | Up to 4 players in the game: each with their own points, guns and perks; zombies go for the nearest player standing; downed players bleed out over 30 s unless a teammate holds interact on them for 4 s; bled-out players come back next round with a pistol; game over once nobody is standing; more zombies per round with more players (data/coop_tuning.json); the box gun belongs to whoever paid. tests/coop_test.gd | Done |
| 2 | Wi-Fi play: host and join, the host announcing itself, players' positions and actions sent between devices, zombies and events from the host. scripts/net.gd; tests/net_test.gd run by tools/run_net_test.sh (two copies of the game, host and joiner) | Done |
| 3 | Menu: Solo / Host / Join, the list of games found on the Wi-Fi (or type the host's address), lobby and Start. scenes/menu.tscn is now the game's first screen. Game over: Enter plays again (host: everyone), M back to the menu | Done |
| 4 | Mobile: touch controls (on-screen stick, fire, aim, reload, use, swap), phone performance (anti-aliasing and detail settings), Android export (iPhone needs a Mac) | Touch controls done (`scripts/touch_controls.gd`, tuning in `data/touch_controls.json`, test `tests/touch_test.gd`, shots in `production/qa/evidence/touch/`); Android export preset set up (`export_presets.cfg`: arm64, landscape, Wi-Fi permissions, phones use the Compatibility renderer); debug APK builds (`sh tools/build_android.sh <godot>` → `build/android/stc-zombies.apk`, 32 MB, target SDK 36); performance pass done (batching, escalator steps, Low/Medium/High presets, FPS counter: 16 → 43 fps on Medium on the test PC; `production/qa/perf-2026-12-06.md`); next: measure on real phones |
| 5 | Playtest on real phones; tune zombie counts, health and lag smoothing for four | Planned |
| 6 | Room codes for friends online (relay server) | Live (deployed 2026-12-06, wss://stc-zombies-relay.fly.dev; two copies pass the full co-op test through it): relay server `tools/relay/relay_server.py` (WebSocket, standard-library Python; Fly.io app `stc-zombies-relay` in `tools/relay/fly.toml`); game side `scripts/relay_peer.gd` + `net.host_online()` / `join_online(code)`; menu → Play Online → Create a Room / Join with Code (4-letter codes, consonants only). Two copies pass the full co-op test through a local relay (`sh tools/run_net_test.sh relay <godot>`), and a wrong code says so. Next: try two phones on mobile data (needs a new APK) |

## What's sent (scripts/net.gd)

- Joiner to host, 20 a second: its player (position, aim, guns and ammo, perks, health, downed).
- Host to joiners, 20 a second: every player, every zombie's position and pose, power-up timers, kills.
- Host to joiners when they happen: zombies and power-ups appearing and going, deaths, crawlers,
  points, rounds, messages, power, the boss bar, game over; window boards, doors, the box and the
  power switch (checked 6 times a second).
- Joiner to host when they happen: hits on zombies, buys and rebuilds, revives.
- Host to one joiner: their player being hit, given a gun, ammo, a perk, Pack-a-Punch, or respawned.

Not yet: joining a game already playing; a joiner who drops can't come back into that game; perk
and Pack-a-Punch sounds play only on the device that bought; Windows asks to allow the game
through its firewall the first time it hosts.

## Tuning

`data/coop_tuning.json` (documented in its `_doc` key): players per game, zombie count multiplier
by player count, bleed-out and revive times, health after a revive, the points floor for a
respawned player, and each slot's colour.

## Open questions

- Does the community kill counter count co-op runs? (Now: the host reports the run's kills, as solo.) The counter is switched off for now (`data/kill_counter.json` `"enabled": false`, Mikey 2026-12-06); it returns in a later phase.
- Should a downed player keep a pistol and crawl (as in the games this draws on), or lie still as now?
