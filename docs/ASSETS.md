# Adding real 3D models, animations, audio & finishing the game

The whole prototype uses **placeholder primitives** (boxes/capsules/cylinders) created
in code. Every system is built so you can swap in real assets without rewriting logic.
This is the guide for doing that, plus the list of what's still pending.

---

## 1. The asset pipeline (per the design doc)

**Blender → glTF 2.0 (`.glb`) → Godot**, and/or **Mixamo** for free rigged characters
+ animations.

- Model/animate in Blender (or download from Mixamo/Sketchfab/Kenney).
- Export as **`.glb`** (binary glTF — embeds mesh, materials, armature, animations).
- Drop the `.glb` into the project (e.g. `res://assets/models/`). Godot imports it
  automatically; double-click to tweak import settings.
- For characters with animation, Godot creates an `AnimationPlayer` inside the imported
  scene from the glTF's animation clips.

Put binary assets under `res://assets/` — the repo's `.gitattributes` already routes
`.glb/.png/.wav/.ogg/...` through **Git LFS** (`git lfs install` once).

---

## 2. Swapping placeholders → models (where each lives)

| Placeholder (now) | File | How to replace |
|---|---|---|
| Player capsule | `player/player.tscn` → `Visual/Body` | Delete the `Body` MeshInstance; instance your rigged character `.glb` under `Visual`. Keep node names the controller relies on: `Visual`, `CameraPivot`, `AttackHitbox`, `Hurtbox`, `InteractZone`. |
| Held weapon box | created in `player_controller.gd::_build_weapon_mesh` | Replace the `BoxMesh` with a small weapon scene per weapon id, or attach a weapon model to a hand bone via `BoneAttachment3D`. |
| Enemy capsule | `combat/enemy.tscn` → `Body` | Swap the mesh for a snake/boar/fisherman/terrorist model; keep `Hurtbox`, `AttackHitbox`, `NavigationAgent3D`. |
| Item cubes | `items/world_item.tscn` → `Mesh` | Swap the `BoxMesh` for the item's model; the beacon/label can stay. |
| Trees/rocks/bushes/grass | `world/scenery.gd` (`_tree/_rock/_bush/_grass`) | Replace the primitive builders with `preload("...glb").instantiate()`. Keep the `StaticBody3D` + collision for trees/rocks so they stay obstacles. |
| Terrain (flat colored boxes) | `world/island_*.gd::_build_terrain` | Replace with sculpted terrain (a heightmap mesh, `Terrain3D` addon, or modular ground `.glb`s). Keep them on collision layer 1. |
| Buildings (boat/store/temple/gate) | `world/*.tscn` + island scripts | Swap the box meshes for structure models; keep the `StaticBody3D` + `interact()` scripts. |
| Water plane | `world/scenery.gd::add_water` | Replace the material with a water shader (e.g. Godot's `ProceduralSky`/ocean shader or an addon). |

Because content is **data-driven**, new items/weapons/recipes still just need a `.tres`
in `items/data`, `combat/data/weapons`, `crafting/data/recipes` — models are cosmetic.

---

## 3. Animations (AnimationPlayer + AnimationTree)

The code already exposes the **states** that animations should map to:

- **Player** (`player_controller.gd`): idle/walk/run (from `velocity`), `jump`, crouch
  (`is_crouching`), `_try_dodge`, `_try_attack` (light/heavy), `_fire_gun`. Right now these
  trigger box "lunges"; replace those with animation calls.
- **Enemy** (`combat/enemy_ai.gd`): the `State` enum already drives behaviour
  (IDLE/PATROL/CHASE/ATTACK/HURT/DEATH) and calls `play_animation("...")`-style points.

Steps:
1. Import a rigged model; it comes with an `AnimationPlayer` holding clips (Idle, Walk,
   Run, Attack, …) — Mixamo names them for you.
2. Add an **`AnimationTree`** with a **StateMachine** (or BlendTree for locomotion blends).
3. In the controller, replace the placeholder feedback with
   `anim_tree["parameters/playback"].travel("Attack")`, or `animation_player.play("Run")`.
   Hook points: `_try_attack`, `_try_dodge`, `_fire_gun`, the `match current_state` in
   `enemy_ai.gd`, and a locomotion update from `velocity.length()`.
4. Weapons in hand: add a `BoneAttachment3D` to the character's hand bone and parent the
   weapon model to it.

---

## 4. Audio (drop-in — code already calls these paths)

`AudioManager.play_sfx/play_music` are wired and **guarded**, so they're silent until the
files exist. Add files at the paths the code already references, e.g.:

- Music: `res://audio/music/beach.ogg`, `cutscene.ogg` (add jungle/combat/boss to taste).
- SFX: `res://audio/sfx/pickup.wav`, `melee_swing.wav`, `gunshot.wav`, `throw.wav`,
  `craft.wav`, `eat.wav`, `ui_click.wav`, `ui_open.wav`, `enemy_alert.wav`,
  `enemy_attack.wav`, `enemy_hurt.wav`, `enemy_death.wav`, `dodge.wav`.
- Footsteps: `res://audio/footsteps/<terrain>_1..3.wav`.

Grep for `play_sfx("res://...` / `play_music("res://...` to see the full list. Use
royalty-free sources (Freesound, Kenney, Incompetech) per the design doc.

For **positional 3D SFX**, swap the pooled `AudioStreamPlayer`s in `audio_manager.gd`
for `AudioStreamPlayer3D` placed at the sound's position.

---

## 5. Lip-sync (later)

Per the doc: run voice lines through **Rhubarb Lip Sync** → JSON of mouth shapes →
drive blend-shape (shape-key) weights on the character's face mesh at runtime inside the
cutscene/dialogue system (`DialogueManager` / a `CutsceneManager`). The simple fallback is
opening/closing the mouth by audio volume.

---

## 6. Mobile export & signing (keep secrets out of git)

1. In Godot: **Project → Export**, add **Android** and/or **iOS** presets.
2. Android: install the **Android build template** + SDK; create a **keystore**:
   `keytool -genkey -v -keystore stranded-release.keystore -alias stranded -keyalg RSA -keysize 2048 -validity 10000`.
3. Fill the keystore path/passwords in the **local** `export_presets.cfg` (copy from
   `export_presets.cfg.example`). **It's gitignored — never commit it or the keystore.**
   See `SECURITY.md`.
4. Export the APK/AAB (Android) / build in Xcode (iOS). Test on a real device early.

---

## 7. Still pending (beyond assets)

- **Enemy pathfinding**: bake a `NavigationRegion3D` per island so enemies route around
  the new tree/rock obstacles instead of bumping them (they currently beeline).
- **Ranged enemies**: terrorist grunts should shoot (reuse the projectile system) rather
  than only melee.
- **Combat/economy balance** tuning per island.
- **Inventory drag-and-drop** and a real rendered **minimap** (currently a schematic map).
- **Cutscene camera paths** (scripted `AnimationPlayer` cameras) + real reunion/ending
  cinematics, plus lip-sync (section 5).
- **Performance for mobile**: LOD, occlusion culling, texture atlasing, object pooling,
  shadow/particle budgets, 512²–1024² textures, 30/60 FPS targets (design doc §Performance).
- **Save/settings polish**: settings screen for graphics quality, language, control remap.
- **On-device testing** (Snapdragon-class Android) per the doc's testing checklist.

Systems are complete; from here it's content, art/audio, and platform work.
