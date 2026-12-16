# Lakeside Cottage — Multi-Agent Development Guide

This repository is structured for parallel, multi-agent development with clear module boundaries.

## Tech Stack
- **Build**: Vite + Vanilla TypeScript (`strict: true`, ES2022)
- **3D Engine**: Three.js (100% procedural geometry, materials, and Web Audio synthesis — zero external binary assets)
- **Commands**:
  - `npm run dev` — start local dev server
  - `npm run typecheck` — TypeScript check (`tsc --noEmit`)
  - `npm run build` — typecheck + production bundle

## Module Ownership Boundaries
| Directory / File | Responsibility |
| --- | --- |
| `src/main.ts` | Entry point, game loop, state coordination, `localStorage` persistence |
| `src/core/SceneManager.ts` | Renderer (`PCFSoftShadowMap`), camera, `FogExp2`, base lighting rig |
| `src/core/TimeWeather.ts` | Day/night cycle (`T` toggle), rain toggle (`R`), slanted rain particle system (masked over roofed cabin) |
| `src/core/InputCollision.ts` | PointerLock FPS movement, head bobbing, AABB collision + water boundary |
| `src/world/BiomeConfig.ts` | Biome pack definitions (`lakeside`, `snowy_mountain`, `autumn_valley`) & 4 weather types (`clear`, `rain`, `snow`, `mist`) |
| `src/world/ProceduralTextures.ts` | Procedural Canvas textures (wood planks, floor, roof shingles, stone masonry, bark, ground detail) |
| `src/world/TerrainLake.ts` | Biome-aware terrain, animated lake or flowing mountain stream + arched wooden bridge, mountains, snow-capped firs & maple trees |
| `src/world/Cabin.ts` | Staged cabin (0 skeleton -> 1 walls/roof -> 2 lakeside panoramic window), hinged door, warm interior light, workbench |
| `src/world/ScavengePoints.ts` | 4 outdoor scavenging landmarks with glowing rings and material drops |
| `src/world/PlacementSystem.ts` | Raycast surface placement, 0.25m grid snap, 45° Q/E rotation, translucent green preview |
| `src/audio/AmbientAudio.ts` | Web Audio procedural wind, rain, door creak, pickup/build SFX, indoor low-pass shelter filter |
| `src/ai-craft/types.ts` | Shared `MaterialId`, `CraftBlueprint`, and save-state contracts |
| `src/ai-craft/CraftApi.ts` | OpenAI-compatible LLM request + offline Mock fallback blueprints |
| `src/ai-craft/MeshBuilder.ts` | Procedural `CraftBlueprint` -> `THREE.Group` builder (shadows + `y=0` grounding + PointLight) |
| `src/ui/Hud.ts` | Crosshair, interaction prompt, status/inventory bar, quest card, controls & toast |
| `src/ui/WishUI.ts` | `Tab` frosted-glass AI wish modal |

## Multi-Agent Conventions
1. **Contract-first**: Keep `src/ai-craft/types.ts` as the single source of truth for `MaterialId` and `CraftBlueprint`. Avoid breaking exported class method signatures without updating callers.
2. **Coordinate System**:
   - Right-handed Y-up (`1 unit = 1 meter`).
   - Cabin center at `(0, 0, 0)`, floor surface at `y = 0.35`, interior spans `x ∈ [-3.2, 3.2]`, `z ∈ [-2.6, 2.6]`.
   - Lake lies toward `-Z` (`z < -7.5`), shore transitions smoothly, pine forest and scavenge landmarks lie around `+Z`, `-X`, `+X`, and shoreline.
3. **No external assets**: Do not commit `.glb`, `.obj`, `.png`, `.mp3`, or binary media files.
4. **Verification**: Always run `npm run build` before committing or merging a branch.
