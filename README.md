# Stranded Souls — Phase 1 (Core Systems Prototype)

A 3D island survival action-adventure for iOS/Android built in **Godot 4.3+ / GDScript**.
This build is the **Phase 1 foundation** from the design doc
([Stranded_Souls_Game_Prompt.md](Stranded_Souls_Game_Prompt.md)): all core systems
wired and playable against **placeholder primitives** (colored boxes/capsules). No
island content, boss, or real art/audio yet — those are later phases.

## What works in this build

- **8 autoload singletons**: GameManager, SaveManager, InventoryManager, QuestManager,
  AudioManager, CameraManager, DialogueManager, UIManager.
- **Two playable characters** — Kael (man) and Mira (girlfriend) — sharing one
  `PlayerController`, differentiated by `PlayerStats` resources.
- **5-mode camera** with tweened transitions: Open-World, Subway-Surfers, Front
  Perspective, Combat, Cutscene. Trigger zones in the test level switch modes.
- **Combat**: melee (light/heavy/block/dodge) + ranged (gun/thrown), hitbox→hurtbox
  damage, DOT (poison/burn), enemy AI state machine with NavMesh chase.
- **Inventory** (weight + quick slots), **crafting** (recipe → items), **survival**
  (hunger drain, health/stamina).
- **Encrypted save/load** (see Security below).
- **Mobile touch controls** (virtual joystick + buttons) that share the same input
  actions as keyboard/mouse, so it's testable on desktop.

## Requirements

- **Godot 4.3 or newer** (standard build — no C#/.NET needed). Download from
  <https://godotengine.org/download>.

## Run it

1. Launch Godot 4.3+.
2. **Import** → select `project.godot` in this folder → **Import & Edit**.
3. Wait for the first-time asset import to finish.
4. Press **▶ (Play)** — `scenes/main.tscn` is the main scene.
5. On desktop the game emulates touch from the mouse, so the on-screen controls work
   with a mouse. Keyboard also works:

| Action | Key |
|--------|-----|
| Move | W A S D |
| Sprint | Shift |
| Jump | Space |
| Crouch | C |
| Dodge roll | Ctrl (or double-tap direction) |
| Light / Heavy attack | Left / Right mouse |
| Block | Q |
| Interact | E |
| Inventory | I |
| Crafting | K |
| Switch character | T |
| Pause | Esc |

## Manual test checklist (verification)

- Character moves/runs/jumps/crouches; HUD bars update.
- Entering a colored trigger zone smoothly changes camera mode + FOV.
- Approaching the enemy engages Combat camera; attacking kills it; loot lands in inventory.
- `I` opens inventory (populated); `K` opens crafting; crafting a recipe consumes
  ingredients and yields the result; quick-using food/medicine changes stats.
- Pause → **Save**, quit, relaunch → **Load** restores position/stats/inventory.
- **Security check:** open the save file at
  `~/Library/Application Support/Godot/app_userdata/Stranded Souls/save_slot_0.dat`
  — it must be **unreadable binary**, not plain JSON.

## Security

See [SECURITY.md](SECURITY.md). Short version: saves are encrypted with a per-device
key (never hardcoded), the game makes no network calls, and all signing/keystore
secrets are `.gitignore`d — copy `export_presets.cfg.example` to a local
`export_presets.cfg` and fill signing fields there (never committed).

## Project layout

```
autoload/  8 singletons           player/   controller, stats, character data
camera/    (camera logic in autoload/camera_manager.gd)
combat/    enemy AI, weapons, hit/hurtboxes, projectile
items/     item definitions + data resources
crafting/  recipes + crafting system
ui/        HUD, touch controls, menus, inventory/crafting/dialogue/cutscene UI
world/     test_level.tscn (placeholder playground)
scenes/    main.tscn (root)
```

## Not in this build (later phases)

Island 1/2/3 content, puzzles, stealth gameplay, character-switching quests, boss
fight, real cutscenes with lip-sync, Blender/Mixamo models, audio assets, and actual
mobile export/signing.
