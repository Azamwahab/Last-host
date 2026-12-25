---
name: last-host-environment-builder
description: "Build or revise fixed urban environments, collision-safe modular geometry and reusable map assets; not a generator."
disable-model-invocation: true
---

# last-host-environment-builder

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read `MAP_DESIGN.md` §§1–5, `ART_DIRECTION.md` palette and construction sections, and reference `04_slice_plan.png`. P0 is neutral fixture only; P2 is the fixed slice in `tools/world`: edit that code and regenerate, never the JSON. Important landmarks are enterable, with several floors and a roof where suitable. No city generation until P3.
- Establish grid, consistent dimensions/pivots, road/sidewalk/door clearances and simple collision boundaries. Separate structural, decorative, navigation and spawn-marker layers; reuse templates rather than hand-copy hundreds of parts. Preserve safe paths for the widest intended R15 agent.
- Build street first, then landmark façades and accessible shop interior, then props and lighting. Give buildings recognizable storefronts, doors, windows, readable entrances and original signage. Place shelving, checkout and fridge fixtures without blocking routes. Keep secondary buildings closed when interiors are out of scope.
- Keep vehicles and furniture out of required corridors; use simplified anchored collisions, disabled unnecessary touch/query where appropriate, no invisible obstruction. Non-colliding visual details should not become cover for gameplay.
- Document module bounds, pivots, intended connectors and markers for reuse; implement generator metadata only when authorized. Use available geometry/build checks; record actual in-engine route/door/camera tests as pending. Never present a graph-only check as proof of physical navigation.
- Performance conventions: `OPTIMIZATION_STRATEGY.md` C, E, F, G. No giant merged buildings; keep collision and routes unchanged. Environmental mechanics (I) are proposed P5 work.
