# system_map.py — configuration, languages, annotations

Loaded from gd-design-review when setting up `gd.config.json`, mapping a TypeScript game, or when the map misses a writer or reader. `<skill_dir>` is the gd-design-review directory; the script's docstring is the full reference.

## Configuration and languages

Configuration is read from `<design_dir>/gd.config.json` (state_owners, instance_owners…). The language is detected (`project.godot` → GDScript, `package.json`/`tsconfig.json` → TypeScript/JavaScript) or set with `"language"`. For TypeScript, a state owner is an interface, type or class (`{"GameState": "src/core/types.ts"}`); aliases are found from type annotations, `as` casts and imports of an exported state variable; cross-file calls count `call_depth` hops (default 1). `--json` prints the map for other tools. Variables marked ⚠ (≥ 4 writing systems) are **danger zones**: every new writer must agree on meaning and value range with every other writer. The script is a regex-based heuristic: treat its output as evidence to check, not as ground truth. For other languages (C#, C++, Lua…), build the who-writes / who-reads table manually with grep.

## Annotations (`@gd-writes` / `@gd-reads`)

State changed through a signal handler, an event bus or a shared resource has no `GameState.x = …` line for the regex to find, so the map shows no writer and `--impact` misses it. Mark such files by hand, one comment per line, anywhere in the file:

```gdscript
# @gd-writes: GameState.gold, reputation
# @gd-reads: GameState.day
```

```ts
// @gd-writes: GameState.gold
// @gd-reads: day, season
```

- Names are state variables, with or without the owner prefix; separate several with commas.
- The annotation belongs to the whole file: its system becomes a direct writer (or reader) of each name.
- A name that is not a state variable becomes a note `path:line: @gd-writes names …`, so a typo or a renamed variable is caught on the next run.
- Use it only where the code hides the edge. A file whose writes the script already finds needs no annotation, and an annotation that is no longer true is worse than none: delete it with the code it describes.
