## Technical Debt Register

Last updated: 2026-11-29
Total items: 5 (0 open) | Estimated open effort: none

| ID | Category | Description | Files | Effort | Impact | Priority | Status | Added | Sprint |
|----|----------|-------------|-------|--------|--------|----------|--------|-------|--------|
| TD-001 | Code Quality | Headshot height threshold (1.42) is not scaled by boss body size, so boss headshots register at the wrong height — from production/epics/stc-zombies/story-002-boss-rounds.md | scripts/player.gd | S | Med | — | Resolved 2026-11-29 (production/qa/evidence/tech-debt-td-001-td-002/) | 2026-11-29 | Backlog |
| TD-002 | Code Quality | `interval` in boss_rounds.json is not validated; 0 (or a missing key) crashes the game with a modulo/division by zero — from production/epics/stc-zombies/story-002-boss-rounds.md | data/boss_rounds.json, scripts/game.gd, scripts/boss.gd | S | Low | — | Resolved 2026-11-29 (production/qa/evidence/tech-debt-td-001-td-002/) | 2026-11-29 | Backlog |
| TD-003 | Test | AC-4 (later boss bigger) evidence was staged by spawning bosses directly; not yet seen by playing through to a later boss round — from production/epics/stc-zombies/story-002-boss-rounds.md | production/qa/evidence/story-002-boss-rounds/ | S | Low | — | Resolved 2026-11-29 (production/qa/evidence/tech-debt-td-003/) | 2026-11-29 | Backlog |
| TD-004 | Dependency | Kill counter server is not hosted: it runs on 127.0.0.1, so only games on this PC count toward the community total. Deploy tools/kill_counter_server.py to a public host and point server_url at it (use HTTPS) — from production/epics/stc-zombies/story-004-community-kill-counter.md | tools/kill_counter_server.py, data/kill_counter.json | M | High | — | Resolved 2026-11-29: https://stc-zombies-kills.fly.dev (production/qa/evidence/tech-debt-td-004/) | 2026-11-29 | Backlog |
| TD-005 | Code Quality | On the game-over screen the dimmed points counter shows through behind the end of the community kills line — from production/epics/stc-zombies/story-004-community-kill-counter.md | scripts/hud.gd | S | Low | — | Resolved 2026-11-29 (production/qa/evidence/tech-debt-td-005/) | 2026-11-29 | Backlog |
