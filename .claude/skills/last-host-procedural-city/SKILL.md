---
name: last-host-procedural-city
description: "P3+ only: design or implement deterministic modular city generation, connectivity and session-persistent geography."
disable-model-invocation: true
---

# last-host-procedural-city

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

LOCKED until P2 Studio gameplay/visual approval and explicit P3 authorization. Before then only consult documented module contracts; do not implement a generator. Read master §04, `MAP_DESIGN.md` §§5–7, technical/session contracts and connectivity video reference.
- Use explicit seed + generator/config version, deterministic random stream and stable iteration ordering. Reserve mandatory landmarks and extraction, connect roads/blocks, place modules with pivots/connectors/clearances, then obstacles/props within valid bounds.
- Validate graph reachability plus physical navigation for mandatory routes, doors, sidewalks and representative agents. Reject or repair obstructing vehicles/props; bound retries and use a known-valid fallback. Record seed/version/rejection cause, preserve reproducibility. No mandatory route requires possession.
- Generate accepted geometry once per run; waves, bosses, relocation, streaming and revisits must not regenerate it. Persist deaths, depleted loot and damage independently of streamed instances; clean all run-owned entities/listeners/tasks on end.
- Batch representative seeds in cloud for deterministic graph/overlap/fallback logic, but physical route checks require engine. Keep obstacle-heavy regression seeds and normal Studio playthroughs. Do not expand multiplayer, decorative art or full content ahead of assigned phase.
- From P3: streaming, population sectors, shared routes and persistence as in `OPTIMIZATION_STRATEGY.md` A, C, E.
