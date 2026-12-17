# GCU Smash

2D Smash-style platform fighter in **Godot 4.8 (GDScript)**.

## Goals

- **Couch play, 2–8 players**, local only for now.
- **Targets:** Steam Deck (Linux x86_64 export) and Windows. Base resolution 1280x800 (Deck native), stretch `canvas_items` / `expand`.
- **Controllers only.** No keyboard/mouse gameplay or menus. Every screen must be fully usable from a gamepad.
- **"Press A to join"** character select. Controllers can connect/disconnect at any time, including mid-match.
- **Fixed 60 Hz timestep, deterministic game logic**, so **rollback netcode** can be added later without rewriting gameplay.

## Architecture

```
sim/     Deterministic game rules. Pure RefCounted classes, no nodes, no engine input/time.
lobby/   LobbyModel: controller -> player slot rules (pure, unit-tested).
game/    Engine-facing layer: Lobby autoload, PadReader, scenes, rendering, camera, HUD.
tests/   Headless test runner + tests (excluded from exports).
tools/   run_tests.sh / run_tests.ps1
```

- `Simulation.step(state: MatchState, inputs: PackedInt32Array)` advances exactly one frame. It is the **only** thing that mutates `MatchState`.
- `MatchState` (+ `FighterState`) holds **all** mutable match state. `serialize()` / `deserialize()` / `clone()` / `checksum()` exist for rollback snapshots and desync detection.
- `StageData`, `FighterParams`, `AttackData` are immutable config, not part of the snapshot.
- Inputs: one int per player per frame (`SimInput`: 8 button bits + quantized stick X/Y in -100..100). `PadReader` is the float -> int boundary.
- `game/match_view.gd` calls `sim.step` from `_physics_process` (60 ticks/s, `physics_jitter_fix=0`) and renders from state. Rendering may use floats; it must never write sim state.

### Determinism rules (enforced by `tests/test_determinism.gd`)

1. **Integer math only in `sim/`.** No `float`, decimal literals, `Vector2`/`Rect2`, `sin`/`cos`/`sqrt`/`pow`/`lerp`. Use `Fx` (1 px = 1000 units; integer sine table). A lint test greps `sim/*.gd` for these.
2. **No outside state in `sim/`:** no `Input`, `Time`, `OS`, `Engine`, `randi`/`randf`. Randomness, if needed, must be a seeded PRNG stored in `MatchState`.
3. **Every `FighterState` field is an `int` and listed in `FIELDS`** (serialization order). A test fails if a field is missing. New `MatchState` fields must be added to `serialize`/`deserialize` and bump `FORMAT_VERSION`.
4. **Iterate players in index order;** collect-then-apply for interactions (see `_resolve_hits`) so results don't depend on update order.
5. Integer division truncates toward zero — be deliberate with negatives.

## Gameplay (current)

- Stage: **Proving Grounds** — solid main platform + 3 soft (drop-through) platforms, blast zones on all sides.
- Placeholder fighter: walk, jump + 1 air jump, fast-fall, drop-through, jab, nair, strong side attack.
- Damage % (stored as tenths), Smash-style knockback (`Knockback.milli_kb`), hitstun = 0.4 × KB, launch speed decay, stocks (default 3), respawn with invulnerability, match ends when ≤1 player remains.
- Controls: **A** attack · **B** strong (special) · **X/Y** jump · stick/D-pad move · down = fast-fall / drop through · **Start** pause / start match · **Select/View** (while paused) quit to select.
- Character select: **A** join, **B** leave, **Start** begin (≥2 players; ≥1 in debug builds).
- Hotplug: unplugging in select frees the slot. Unplugging mid-match orphans the slot and pauses; the same controller reconnecting reclaims automatically, otherwise **A** on any free controller takes over the lowest orphaned slot.

## Commands

```sh
tools/run_tests.sh          # Git Bash / Steam Deck
tools\run_tests.ps1         # PowerShell
```

The scripts find Godot (Steam install, PATH, or `$GODOT`), run `--import`, then `godot --headless --path . -s res://tests/run_tests.gd`. They fail on any test failure **or** any `SCRIPT ERROR` in the log (GDScript runtime errors don't fail a test on their own). Run tests after every change to `sim/` or `lobby/`.

Adding tests: create `tests/test_<area>.gd` extending `TestCase`; every `test_*` method runs. Use `check` / `check_eq` and `SimFixture` helpers.

Exports: presets in `export_presets.cfg` ("Steam Deck (Linux)", "Windows Desktop"); output to `build/` (gitignored). Requires export templates installed in the editor.

## Next steps / known gaps

- Recovery move (up-special) and ledge grabs — currently anything launched off-stage usually falls to the bottom blast zone.
- Shield (`BTN_SHIELD` is read but unused), grabs, dodges, landing lag, hitlag, DI.
- Rollback layer: input delay + prediction, per-frame snapshot ring buffer, resimulate on late input; compare `checksum()` across peers.
- Real art/animation driven from `act` / `act_frame`; render interpolation between ticks.
- Stage select, more fighters (roster index = `FighterState.character`).
