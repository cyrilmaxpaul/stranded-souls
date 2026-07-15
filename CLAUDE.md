# CLAUDE.md — Stranded Souls

Guidance for AI assistants (and humans) working in this repo.

## What this is

A 3D island-survival action-adventure for **iOS/Android**, built in **Godot 4.3+**
with **GDScript only** (no C#). This repo currently contains the **Phase 1
foundation**: all core systems working against placeholder primitives (colored
boxes/capsules). Island content, the boss fight, real cutscenes/lip-sync, and
art/audio assets are **later phases** and are intentionally NOT here yet.

The full design/spec lives in [Stranded_Souls_Game_Prompt.md](Stranded_Souls_Game_Prompt.md).
Read it before adding gameplay content — it is the source of truth for stats,
items, recipes, enemies, camera modes, and the story beats.

## Engine

- **Godot 4.3+, standard build** (NOT the ".NET" build — no C# is used).
- Renderer: **Mobile** (`renderer/rendering_method="mobile"` in `project.godot`).
- Main scene: `scenes/main.tscn`.
- Cannot be run headlessly for full verification without a Godot binary installed;
  when Godot is available, `godot --headless --quit --path .` catches parse errors.

## Architecture (how the pieces fit)

Everything is coordinated by **8 autoload singletons** in `autoload/`, registered in
`project.godot`. They communicate by **signals**, not hard references, so content
(islands) stays decoupled from core systems.

| Autoload | Responsibility |
|----------|----------------|
| `GameManager` | Game state (BOOT/PLAYING/PAUSED/CUTSCENE/MENU), pause, active character + per-character `PlayerStats`, level transitions |
| `SaveManager` | Encrypted JSON save/load (security-critical — see below) |
| `InventoryManager` | Shared inventory, weight, quick slots, item database (`items/data/*.tres`) |
| `QuestManager` | Objectives, unlocked recipes, watched cutscenes, unlocked islands |
| `AudioManager` | Music crossfade + pooled SFX (no assets yet; calls are guarded no-ops) |
| `CameraManager` | 5 camera modes + tweened transitions; owns the registered camera rig |
| `DialogueManager` | Subtitle/voice line queue |
| `UIManager` | Thin coordinator over `ui/ui_root.gd` (open/close screens, cinematic bars, notices) |

**Important:** autoload scripts have **no `class_name`** (a `class_name` matching an
autoload name is an error in Godot 4). Reference them by their singleton name
(`GameManager`, `SaveManager`, …) from anywhere, including static functions.

### Data-driven content (Resources with `class_name`)

- `player/player_stats.gd` → `PlayerStats` — `player/data/kael_stats.tres`, `mira_stats.tres`
- `items/item_data.gd` → `ItemData` — `items/data/*.tres`
- `combat/weapon.gd` → `Weapon` — `combat/data/weapons/*.tres`
- `crafting/recipe.gd` → `Recipe` — `crafting/data/recipes/*.tres`

Add new items/weapons/recipes by dropping a new `.tres` in the matching `data/` dir —
`InventoryManager` and `CraftingSystem` auto-scan those directories at startup. No
code change needed for new content of an existing type.

### Scene composition

- `scenes/main.tscn` — root: `WorldManager` (holds the level) + `PlayerManager`
  (holds `player/player.tscn`) + `ui/ui_root.tscn`.
- `player/player.tscn` — `CharacterBody3D` with camera rig (CameraPivot → SpringArm3D
  → Camera3D), `InteractZone`, `AttackHitbox` (`Hitbox`), `Hurtbox`.
- `combat/enemy.tscn` — `CharacterBody3D` (`enemy_ai.gd`) with NavAgent, Hurtbox, AttackHitbox.
- `world/test_level.tscn` — placeholder playground (ground, items, one enemy, workbench,
  camera-mode zones). Real islands will be separate scenes swapped in via
  `GameManager.change_level()` (hook in `scenes/main.gd::_on_level_changed`).

## Combat damage flow

`Hitbox` (Area3D, always `monitoring`) → on `activate(dmg)` scans + listens for
`Hurtbox` overlaps → calls `Hurtbox.receive_damage()` → Hurtbox emits
`damage_received` → the owning character (`player_controller`/`enemy_ai`) applies it.
DOT effects use `combat/damage_over_time.gd`, attached to the target's Hurtbox.

## Collision layers (see `project.godot [layer_names]`)

1 world · 2 player(body) · 3 enemy(body) · 4 player_hitbox(=player Hurtbox) ·
5 enemy_hitbox(=enemy Hurtbox) · 6 interactable.
Attack hitboxes have layer 0 and a mask matching the opposing hurtbox layer.
`InteractZone` masks layer 6; interactables (`items/world_item.tscn`,
`world/workbench.tscn`) live on layer 6.

## Camera

`CameraManager` holds per-mode presets (height/pitch/yaw-offset/distance/FOV/shake +
a control profile). The player registers its rig in `_ready` via `register_rig()`.
The camera **always `look_at`s the player**, so only position differs per mode — this
sidesteps SpringArm direction ambiguity. Trigger camera changes with
`world/camera_zone.tscn` (Area3D) or `CameraManager.switch_camera_mode()`.
Offset values are placeholders; tune them live in the editor.

## Security (do not regress)

- **No secrets in the repo, ever.** Signing material is `.gitignore`d
  (`export_presets.cfg`, `*.keystore`, `*.jks`, certs, provisioning profiles).
  Copy `export_presets.cfg.example` → local `export_presets.cfg` and fill signing
  fields there. See [SECURITY.md](SECURITY.md).
- **Save encryption key is derived at runtime, never hardcoded** (`SaveManager`).
  Don't introduce a literal password.
- **No network calls / telemetry.** If networking is ever added, keep secrets
  server-side and re-review SECURITY.md.

## Conventions

- GDScript, tabs for indentation, `snake_case` funcs/vars, `PascalCase` `class_name`.
- Static typing where practical (`-> void`, typed vars).
- **Don't use `:=` on values whose type the parser can't infer** — untyped
  `Dictionary` lookups (`some_dict[key]`), `.get()`, and functions without a
  return type all yield `Variant` and cause "Cannot infer the type" errors. Use an
  explicit type there: `var node: Control = _screens[key]`. (Typed-array element
  access like `patrol_points[i]` on `Array[Vector3]` IS inferable and fine.)

## UI (code-built) gotchas

- **Use `set_anchors_and_offsets_preset()`, NOT `set_anchors_preset()`.** The latter
  sets anchors only and leaves offsets, so a freshly-`.new()`'d Control ends up
  0×0 (offsets = −parent_size) and renders nothing / off-screen. This exact bug
  hid the whole menu once.
- **A `Control` directly under a `CanvasLayer` does not stretch to the viewport.**
  `ui/ui_root.gd` hosts everything under `_layer_root`, a Control sized to the
  viewport (and re-synced on `size_changed`). Add new UI under `_layer_root`, not
  the CanvasLayer.
- Headless (`./check.sh`) catches parse errors but NOT layout bugs like the above —
  those need a real window or a deferred size/print check.
- Prefer signals over polling; prefer data `.tres` over hardcoded values.
- Keep systems decoupled: island/content code depends on autoloads + Resources, not
  the reverse.
- Placeholder-first: use primitives + `StandardMaterial3D` colors; don't block on art.
- `AudioManager`/`play_sfx` calls are safe even with missing assets (guarded by
  `ResourceLoader.exists`). Drop real files under `res://audio/` to enable sound.

## Running & verifying

1. Install Godot 4.3+ (standard), Import `project.godot`, press Play.
2. **Flush all parse/load errors at once:** run `./check.sh` (headless load; finds
   the Godot binary automatically, or pass `GODOT=/path/to/Godot ./check.sh`).
   Exit 0 = clean. Do this after any batch of script edits — it's faster than
   discovering parse errors one Play at a time.
3. Manual gameplay checklist in [README.md](README.md).
4. Prefer verifying gameplay by actually driving it in-editor; there is no automated
   test suite yet.

## Roadmap (from the design doc's milestones)

- **Phase 1 (done):** core systems + placeholders.
- **Phase 2 (done):** Island 1 (Kael) — survival, snakes, store/trading, boat-repair
  quest, opening cutscene, weapons, autosave/campfires, labels, map.
- **Phase 3 (done):** Island 2 (Mira) — stealth (crouch shrinks enemy detection),
  3-lever temple puzzle (Mira-only), escape raft.
- **Phase 4 (done):** Island 3 "island_final" — reunion cutscene, free character
  switching (T), terrorist grunts, and the Terrorist Leader boss (500 HP, 3 HP-gated
  phases that buff speed/damage) → Yacht Key → ending cutscene → main menu.
- **Remaining polish (future):** real 3D/audio assets, lip-sync, enemy navmesh
  pathfinding, ranged enemy attacks, mobile export/signing, difficulty tuning.

Level flow: `GameManager.change_level(id)` → `scenes/main.gd` frees the current
level under WorldManager and instances `LEVELS[id]`, then respawns the persistent
player at `level.get_spawn_point()`. Add a new island by dropping its `.tscn`/`.gd`
under `world/` and registering it in `main.gd::LEVELS`. An id NOT in LEVELS shows a
"demo complete" message. Full arc: island_01 → island_02 → island_final.

Boss phases are polled in `island_final.gd::_check_boss_phases` off the boss's
`health` (a plain enemy_ai instance scaled up); it engages only after the player
trips the arena Area3D trigger (`detection_radius` starts at 1, set to 45 on entry).

When starting a new phase, build **one island completely** before templating others
(design doc note #3), and commit after each major system.
