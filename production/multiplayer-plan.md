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
| 2 | Wi-Fi play: host and join, the host announcing itself, players' positions and actions sent between devices, zombies and events from the host | In progress |
| 3 | Menu: Solo / Host / Join, the list of games found on the Wi-Fi, ready-up and start | Planned |
| 4 | Mobile: touch controls (on-screen stick, fire, aim, reload, use, swap), phone performance (anti-aliasing and detail settings), Android export (iPhone needs a Mac) | Planned |
| 5 | Playtest on real phones; tune zombie counts, health and lag smoothing for four | Planned |
| 6 | Room codes for friends online (relay server) | Later |

## Tuning

`data/coop_tuning.json` (documented in its `_doc` key): players per game, zombie count multiplier
by player count, bleed-out and revive times, health after a revive, the points floor for a
respawned player, and each slot's colour.

## Open questions

- Does the community kill counter count co-op runs? (Now: the host reports the run's kills, as solo.)
- Should a downed player keep a pistol and crawl (as in the games this draws on), or lie still as now?
