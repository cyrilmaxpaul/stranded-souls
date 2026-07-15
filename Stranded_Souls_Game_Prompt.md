# Game Development Prompt: Island Survival - "Stranded Souls"

## Overview
Build a **3D realistic open-world survival action-adventure game** for **iOS/Android** using **Godot 4.3+ (Mobile Renderer)**. The game follows two parallel stories of a man and his girlfriend, stranded on different islands after a shipwreck. They must survive, craft, fight, and eventually reunite for a final boss battle before escaping home.

This prompt covers the **full prototype build** — all core systems, 2 complete islands (1 for the man, 1 for the girlfriend), the reunion island with boss fight, cutscenes with lip-sync, and all camera systems.

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| **Engine** | Godot 4.3+ (Mobile Renderer for iOS/Android) |
| **Language** | GDScript |
| **Physics** | Godot Physics (optimized for mobile) |
| **Animation** | Godot AnimationPlayer + AnimationTree (State Machines) |
| **Lip-Sync** | Godot LipSync plugin or Rhubarb Lip Sync JSON integration |
| **Audio** | Godot AudioStreamPlayer (positional 3D audio) |
| **Input** | Touchscreen virtual joystick + tap gestures |
| **Save System** | JSON-based save/load with encryption |
| **Version Control** | Git + Git LFS |
| **Asset Pipeline** | Blender → GLTF 2.0 → Godot |

> **Why Godot?** Free, open-source, excellent mobile export, lightweight, and full source code access. Mobile Renderer handles 3D on phones efficiently.

---

## Core Game Architecture

### Scene Tree Structure
```
Main (Node)
├── GameManager (Autoload/Singleton)
│   ├── SaveManager
│   ├── InventoryManager
│   ├── QuestManager
│   ├── AudioManager
│   └── CameraManager
├── UIManager (Autoload)
│   ├── HUD
│   ├── PauseMenu
│   ├── InventoryUI
│   ├── CraftingUI
│   ├── DialogueUI
│   └── CutsceneUI
├── WorldManager
│   ├── Island_01_Man (first island)
│   ├── Island_02_Woman (first girlfriend island)
│   └── Island_Final_Reunion
└── PlayerManager
    ├── Player_Man
    └── Player_Woman
```

### Singletons (Autoloads) Required
1. **GameManager** — Game state, pause, character switching, level transitions
2. **InventoryManager** — Global inventory shared between characters (they find each other's items)
3. **QuestManager** — Quest tracking, objectives, cutscene triggers
4. **AudioManager** — Background music, SFX, 3D positional audio
5. **CameraManager** — Camera mode switching and transitions
6. **SaveManager** — Save/load game state
7. **DialogueManager** — Subtitle system, conversation flow
8. **UIManager** — All UI screens and overlays

---

## Player Characters

### Character: The Man ("Kael")
- **Strengths**: Higher health (150 HP), stronger melee damage, can break heavy objects
- **Weaknesses**: Slower movement, can't solve complex puzzles
- **Starting Gear**: None (finds survival kit in wrecked boat)
- **Animations**: Idle, Walk, Run, Jump, Crouch, Swim, Melee Attack (stick/stone/sword), Shoot (gun), Throw (molotov), Hurt, Death, Interact, Craft

### Character: The Girlfriend ("Mira")
- **Strengths**: Faster movement, can solve puzzles, higher stamina (150), stealth abilities
- **Weaknesses**: Lower health (100 HP), weaker melee
- **Starting Gear**: Small knife
- **Animations**: Same base set + unique puzzle interaction animations

### Shared Stats System
```gdscript
class_name PlayerStats
extends Resource

@export var max_health: float = 100.0
@export var current_health: float = 100.0
@export var max_hunger: float = 100.0
@export var current_hunger: float = 100.0
@export var max_stamina: float = 100.0
@export var current_stamina: float = 100.0
@export var attack_power: float = 10.0
@export var move_speed: float = 5.0
@export var sprint_speed: float = 8.0
@export var jump_force: float = 10.0

func take_damage(amount: float):
    current_health = clamp(current_health - amount, 0, max_health)
    if current_health <= 0:
        die()

func consume_food(amount: float):
    current_hunger = clamp(current_hunger + amount, 0, max_hunger)
    # Restore small health when eating
    current_health = clamp(current_health + amount * 0.2, 0, max_health)

func use_medicine(amount: float):
    current_health = clamp(current_health + amount, 0, max_health)

func use_stamina(amount: float):
    current_stamina = clamp(current_stamina - amount, 0, max_stamina)
    # Sting shots restore stamina instantly
```

---

## Camera System (CRITICAL)

Implement a **CameraManager** that handles all camera modes with smooth transitions.

### Camera Modes

#### 1. Open World Third-Person (Default)
- Position: Behind and slightly above player (offset: `Vector3(0, 2.5, -4)`)
- Follows player with smooth lerp
- Player can rotate camera with right thumb (touch) or mouse
- Collision detection: Camera raycasts to avoid clipping through walls
- FOV: 70°

#### 2. Subway Surfers Mode (Narrow Paths)
- Triggered by entering "narrow_path" Area3D zones
- Position: Directly behind player, lower angle (offset: `Vector3(0, 1.5, -2.5)`)
- Camera locked to player's forward direction
- Player can only move left/right (lane switching) or jump/slide
- Slight camera tilt on turns for dynamic feel
- FOV: 80° for speed sensation
- **Auto-runner segments**: Player auto-moves forward, player controls only dodge/jump

#### 3. Front Perspective (Pipe Peeking)
- Triggered by entering "pipe" or "peek" zones
- Camera placed in front of player, facing them
- Shows full character body squeezing through
- Slight camera shake for tension
- FOV: 60°

#### 4. Combat Camera
- Zooms in slightly during combat
- Dynamic camera that positions itself between player and nearest enemy
- Slight slow-motion effect on critical hits (time scale 0.3 for 0.2s)

#### 5. Cutscene Camera
- Fully scripted camera paths using AnimationPlayer
- Cinematic bars (black bars top/bottom) overlay
- No player control during cutscenes

### Camera Transition
```gdscript
class_name CameraManager
extends Node

enum CameraMode { OPEN_WORLD, SUBWAY_SURFERS, FRONT_PERSPECTIVE, COMBAT, CUTSCENE }

var current_mode: CameraMode = CameraMode.OPEN_WORLD
var target_camera: Camera3D
var transition_speed: float = 3.0

func switch_camera_mode(new_mode: CameraMode, transition_time: float = 1.0):
    # Smoothly interpolate camera position/rotation
    # Disable/enable player control based on mode
    # Adjust FOV with tween
    pass
```

---

## Island 1: Man's Starting Island ("Wreck Shore")

### Environment Design
- **Beach Area**: Wrecked boat (starting point), scattered debris, palm trees
- **Jungle Area**: Dense vegetation, snake spawn zones, fruit trees
- **Rocky Area**: Stone collectibles, cave entrance (locked until boat repair started)
- **Fisherman Village**: Small settlement, local store (trading post), trigger for first combat
- **Transition Point**: Dock for boat to next island (unlocked after repairing boat)

### Key Gameplay Sequence
1. **Wrecked Boat**: Player wakes up, camera slowly zooms in (cutscene). Search boat for:
   - Basic Food (canned goods) — restores 20 hunger
   - First Aid Kit — restores 50 health
   - Rope — crafting material
   - Flashlight — for dark areas

2. **Survival Tutorial**: 
   - Hunger decreases over time (1 point per 10 seconds)
   - Find edible fruits (mangoes, coconuts) vs poisonous fruits (red berries)
   - Collect sticks and stones for weapons
   - First snake encounter (combat tutorial)

3. **Jungle Exploration**:
   - Random snake spawns (aggressive when player gets close)
   - Collectible fruits (glowing indicator for edible, dark aura for poisonous)
   - Sticks and stones scattered on ground
   - Hidden cave with extra supplies

4. **Fisherman Encounter** (First Combat):
   - Cutscene: 2-3 fishermen approach with hostile intent
   - Combat tutorial: Stick attacks, dodge roll, stone throw
   - Defeat or escape triggers next phase

5. **Boat Repair**:
   - Visit local store to trade collected items for boat parts
   - Store UI: Grid showing inventory items and their trade values
   - Required parts: Hull Patch, Sail Cloth, Oars
   - Each part requires specific collectibles (e.g., 10 sticks + 5 fruits = Hull Patch)

6. **Departure**: Cutscene of boat leaving, transition to Island 2

### Collectibles & Items
| Item | Type | Value | Effect |
|------|------|-------|--------|
| Mango | Edible Fruit | 5 trade | +15 hunger |
| Coconut | Edible Fruit | 8 trade | +20 hunger, +10 health |
| Red Berry | Poisonous | 2 trade | -20 health if eaten |
| Stick | Material | 3 trade | Crafting, weak melee weapon |
| Stone | Material | 2 trade | Throwing weapon, crafting |
| Rope | Material | 10 trade | Crafting |
| Snake Skin | Material | 15 trade | Crafting armor |
| First Aid Kit | Medicine | 25 trade | +50 health |

---

## Island 2: Girlfriend's Starting Island ("Mira's Haven")

### Environment Design
- **Beach**: Different wreckage, more puzzle-oriented starting area
- **Ruined Temple**: Ancient puzzles, hidden collectibles
- **Dense Forest**: Stealth sections, animal encounters
- **Abandoned Camp**: Previous survivors' camp with notes and supplies
- **Puzzle Chambers**: Lever puzzles, pressure plates, pattern matching

### Key Gameplay Sequence
1. **Wreckage Awakening**: Mira wakes up, finds her knife
2. **Stealth Tutorial**: Sneak past sleeping wild boars
3. **Puzzle Temple**: 
   - 3 lever puzzle to open inner chamber
   - Pressure plate sequence (memorize pattern)
   - Reward: Ancient map piece + gun metal
4. **Combat Section**: Smarter AI enemies (survivors), use stealth takedowns
5. **Crafting Tutorial**: Create poison darts from collected materials
6. **Escape**: Find raft to next island

### Mira's Unique Mechanics
- **Stealth Mode**: Crouch to reduce detection radius
- **Puzzle Vision**: Hold button to highlight interactive objects (glow effect)
- **Crafting Focus**: Can craft more complex items (poison darts, silencers)

---

## Island 3: Reunion Island ("Twin Peaks")

### Design
- Larger island combining both jungle and temple areas
- Mid-point: Characters meet in a dramatic cutscene
- Final area: Terrorist compound with boss arena

### Character Switching System
```gdscript
# During gameplay, player can switch characters at specific points
# UI shows both character portraits
# In combat zones: Auto-suggest Man
# In puzzle zones: Auto-suggest Mira
# Player can override with manual switch

func switch_character(character_id: String):
    # Save current character state
    # Spawn new character at switch point
    # Transfer shared inventory
    # Update camera target
    # Play switch animation (hand-off gesture between characters)
```

### Boss Fight: Terrorist Leader
- **Phase 1**: Man fights (melee + gun combat)
- **Phase 2**: Mira disables traps and finds weak points (puzzle + stealth)
- **Phase 3**: Both characters together (player can switch freely)
- Boss has 500 HP, multiple attack patterns
- Victory triggers final escape cutscene

---

## Combat System

### Melee Combat
- **Light Attack**: Fast, low damage (combo up to 3 hits)
- **Heavy Attack**: Slow, high damage, consumes stamina
- **Block**: Reduces damage by 70%, consumes stamina on hit
- **Dodge Roll**: Invincibility frames, consumes stamina
- **Weapon Types**:
  - Stick: 10 damage, fast
  - Stone (throw): 15 damage, ranged
  - Sword: 25 damage, medium speed
  - Knife: 12 damage, very fast, stealth bonus

### Ranged Combat
- **Gun**: Requires ammo, 40 damage, loud (attracts enemies)
- **Poison Dart**: 5 damage + poison DOT (3 dmg/sec for 10 sec), silent
- **Molotov**: Area damage, 30 damage + burn DOT, sets fires

### Enemy AI
```gdscript
class_name EnemyAI
extends CharacterBody3D

enum State { IDLE, PATROL, CHASE, ATTACK, HURT, DEATH }

@export var detection_radius: float = 10.0
@export var attack_range: float = 2.0
@export var move_speed: float = 3.5
@export var attack_damage: float = 15.0
@export var health: float = 50.0

var current_state: State = State.IDLE
var target: Node3D = null
var patrol_points: Array[Vector3] = []

func _physics_process(delta):
    match current_state:
        State.IDLE:
            check_for_player()
            play_animation("idle")
        State.PATROL:
            move_to_next_patrol_point()
            check_for_player()
        State.CHASE:
            chase_player()
            if distance_to_player() <= attack_range:
                change_state(State.ATTACK)
        State.ATTACK:
            perform_attack()
        State.HURT:
            play_animation("hurt")
            await animation_finished
            change_state(State.CHASE)
        State.DEATH:
            play_animation("death")
            drop_loot()
            queue_free()

func take_damage(amount: float, damage_type: String = "normal"):
    health -= amount
    if health <= 0:
        change_state(State.DEATH)
    else:
        change_state(State.HURT)
```

### Enemy Types
| Enemy | Health | Damage | Behavior | Drops |
|-------|--------|--------|----------|-------|
| Snake | 30 | 10 | Ambush, fast strikes | Snake Skin, Venom |
| Wild Boar | 60 | 20 | Charge attack, territorial | Boar Meat, Hide |
| Fisherman | 80 | 15 | Basic melee, calls allies | Fish, Rope |
| Terrorist Grunt | 100 | 20 | Gun attacks, takes cover | Ammo, Gun Parts |
| Terrorist Leader (Boss) | 500 | 25-40 | Multiple phases, special attacks | Yacht Key |

---

## Crafting System

### Crafting UI
- Grid-based crafting menu
- Recipes unlock as player discovers combinations
- Categories: Weapons, Medicine, Tools, Explosives

### Recipes
| Item | Ingredients | Effect |
|------|-------------|--------|
| Poison Dart | Stick + Venom | 5 dmg + poison DOT, silent |
| Sword | Gun Metal + Stick | 25 damage melee weapon |
| Silencer | Rope + Metal Scrap | Reduces gun noise by 80% |
| Molotov | Bottle + Cloth + Fuel | 30 area damage + fire |
| Stamina Shot | Berry + Water | Instantly restores 50 stamina |
| Health Tonic | Mango + Coconut + Water | Restores 40 health + 20 hunger |
| Armor Padding | Hide + Rope | +25 max health (permanent upgrade) |

### Crafting Station
- Workbench in safe areas
- Mobile crafting (basic items only) from inventory
- Crafting takes time (progress bar, can be interrupted by enemies)

---

## Inventory & Trading System

### Inventory UI
- Grid-based (Minecraft-style) with drag-and-drop
- Categories: Food, Materials, Weapons, Medicine, Quest Items
- Weight system: Each item has weight, player has max carry capacity
- Quick slots: 4 slots for instant use (food, medicine, weapons)

### Trading System
- Interact with store NPC
- Shows player's inventory (left) and store inventory (right)
- Items have trade values (universal currency)
- Store refreshes after island transitions

### Store Items (Island 1)
| Item | Trade Cost | Description |
|------|-----------|-------------|
| Hull Patch | 50 | Boat repair part |
| Sail Cloth | 40 | Boat repair part |
| Oars | 30 | Boat repair part |
| Basic Map | 20 | Reveals nearby collectibles |
| Bandages | 15 | +25 health |

---

## Cutscene System with Lip-Sync

### Cutscene Manager
```gdscript
class_name CutsceneManager
extends Node

@export var cinematic_bars: Control  # Black bars UI
@export var subtitle_label: Label
@export var dialogue_audio: AudioStreamPlayer

var is_playing: bool = false
var current_cutscene: CutsceneData

func play_cutscene(cutscene_id: String):
    is_playing = true
    GameManager.pause_gameplay()
    UIManager.show_cinematic_bars()

    current_cutscene = load("res://cutscenes/" + cutscene_id + ".tres")

    for event in current_cutscene.events:
        match event.type:
            "camera_move":
                await animate_camera(event.position, event.rotation, event.duration)
            "character_anim":
                play_character_animation(event.character, event.animation)
            "dialogue":
                await show_dialogue(event.text, event.audio_path, event.duration)
            "lip_sync":
                await play_lip_sync(event.character, event.mouth_shapes)
            "spawn":
                spawn_entity(event.scene_path, event.position)
            "wait":
                await get_tree().create_timer(event.duration).timeout

    end_cutscene()

func show_dialogue(text: String, audio_path: String, duration: float):
    subtitle_label.text = text
    subtitle_label.show()
    dialogue_audio.stream = load(audio_path)
    dialogue_audio.play()
    await get_tree().create_timer(duration).timeout
    subtitle_label.hide()
```

### Lip-Sync Implementation
1. **Preparation**: Use Rhubarb Lip Sync (free, open-source) to generate mouth shape JSON from voice audio
2. **Mouth Shapes**: 9 standard shapes (A, B, C, D, E, F, G, H, X for rest)
3. **Character Setup**: Each character has a "Mouth" mesh with shape keys (blend shapes) for each mouth shape
4. **Runtime**: Cutscene system reads JSON timestamps and applies corresponding shape key at 60fps

### Required Cutscenes
1. **Opening**: Man waking up in wrecked boat (no dialogue, environmental storytelling)
2. **First Fisherman Encounter**: "You're trespassing, stranger!" — aggressive dialogue
3. **Mira's Awakening**: "Where am I? Kael?" — worried, searching
4. **Reunion**: Emotional cutscene when characters meet — "I thought I lost you!"
5. **Boss Introduction**: Terrorist leader monologue — "No one leaves this island alive!"
6. **Ending**: Yacht escape, sailing into sunset — "Let's go home."

---

## Audio System

### Background Music
- **Beach/Exploration**: Ambient tropical guitar, light percussion
- **Jungle**: Dense atmospheric sounds, tribal drums (tension)
- **Combat**: Fast-paced drums, intense strings
- **Puzzle**: Mysterious, slow tempo, chimes
- **Cutscenes**: Orchestral, emotional themes
- **Boss Fight**: Epic orchestral with heavy percussion

### Sound Effects (SFX)
| Action | SFX |
|--------|-----|
| Footsteps (sand) | Soft, grainy steps |
| Footsteps (jungle) | Leaf crunch, twig snap |
| Melee Hit | Thud, impact |
| Gun Shot | Loud crack, echo |
| Snake Hiss | Warning sound |
| Item Pickup | Satisfying chime |
| Crafting | Hammer/anvil sounds |
| Eating | Chewing, swallow |
| Medicine | Bottle open, gulp |
| UI Click | Clean tap sound |
| Camera Switch | Mechanical swoosh |
| Level Complete | Triumphant fanfare |

### Audio Implementation
```gdscript
class_name AudioManager
extends Node

@export var music_player: AudioStreamPlayer
@export var ambient_player: AudioStreamPlayer
@export var sfx_players: Array[AudioStreamPlayer]  # Pool for concurrent SFX

func play_music(track_path: String, fade_duration: float = 2.0):
    # Crossfade between tracks
    pass

func play_sfx(sound_path: String, position: Vector3 = Vector3.ZERO, volume: float = 0.0):
    # 3D positional audio for environmental sounds
    var player = get_available_sfx_player()
    player.stream = load(sound_path)
    player.volume_db = volume
    if position != Vector3.ZERO:
        player.position = position
    player.play()

func play_footstep(terrain: String):
    var sound = "res://audio/footsteps/" + terrain + "_" + str(randi() % 3 + 1) + ".wav"
    play_sfx(sound, player.global_position, -10.0)
```

---

## UI/UX Design

### HUD Elements
- **Health Bar**: Red, bottom-left, heart icon
- **Hunger Bar**: Orange, bottom-left, below health, stomach icon
- **Stamina Bar**: Yellow, bottom-left, below hunger, lightning icon
- **Minimap**: Top-right, circular, shows nearby enemies and collectibles
- **Quest Objective**: Top-center, current objective text
- **Quick Slots**: Bottom-center, 4 slots for instant-use items
- **Character Indicator**: Top-left, shows current character portrait

### Touch Controls (Mobile)
- **Left Side**: Virtual joystick for movement
- **Right Side**: 
  - Attack button (tap for light, hold for heavy)
  - Jump button
  - Interact button (context-sensitive: pick up, talk, craft)
  - Dodge button (double-tap joystick direction)
  - Inventory button (opens full inventory)
  - Character Switch button (appears when both characters available)
- **Gesture**: Two-finger pinch to zoom camera slightly
- **Auto-aim**: Soft lock-on for combat (nearest enemy)

### Menu Screens
1. **Main Menu**: Title, New Game, Load Game, Settings, Credits
2. **Pause Menu**: Resume, Save, Load, Settings, Quit to Menu
3. **Inventory Screen**: Full grid, item details on tap, equip/use buttons
4. **Crafting Screen**: Recipe list, ingredient requirements, craft button
5. **Map Screen**: Discovered areas, fast travel points (after finding maps)
6. **Settings**: Graphics (low/medium/high), Audio sliders, Controls, Language

---

## Save System

### Save Data Structure
```json
{
  "version": "1.0",
  "timestamp": "2026-07-15T10:00:00Z",
  "current_island": "island_01",
  "current_character": "man",
  "player_position": {"x": 10.5, "y": 0.0, "z": 20.3},
  "man_stats": {
    "health": 120,
    "hunger": 85,
    "stamina": 90,
    "position": {"x": 10.5, "y": 0.0, "z": 20.3}
  },
  "mira_stats": {
    "health": 95,
    "hunger": 70,
    "stamina": 120,
    "position": {"x": -50.0, "y": 0.0, "z": 100.0}
  },
  "inventory": [
    {"item_id": "mango", "quantity": 5},
    {"item_id": "stick", "quantity": 12},
    {"item_id": "sword", "quantity": 1, "equipped": true}
  ],
  "quests": {
    "main_quest": "repair_boat",
    "completed": ["find_food", "first_combat"],
    "objectives": ["collect_hull_patch", "collect_sail_cloth"]
  },
  "discovered_items": ["mango", "coconut", "stick", "stone"],
  "unlocked_recipes": ["poison_dart"],
  "cutscenes_watched": ["opening", "fisherman_encounter"],
  "islands_unlocked": ["island_01", "island_02"],
  "settings": {
    "graphics_quality": "medium",
    "music_volume": 0.8,
    "sfx_volume": 1.0
  }
}
```

### Auto-Save Triggers
- After completing major objectives
- Before/after cutscenes
- When entering new islands
- Manual save at safe points (campfires/shelters)

---

## Asset Requirements (Placeholder/Prototype)

### 3D Models Needed
1. **Characters**:
   - Man (Kael): Base mesh, 8 outfits (tattered clothes to armor), rigged
   - Woman (Mira): Base mesh, 6 outfits, rigged
   - Fishermen (3 variants)
   - Terrorists (3 variants + boss)
   - Animals: Snake, Wild Boar

2. **Environment**:
   - Terrain tiles (sand, grass, rock, jungle floor)
   - Vegetation: Palm tree, bushes, vines, flowers
   - Structures: Wrecked boat, wooden hut, stone temple, dock
   - Props: Crates, barrels, campfire, workbench, store counter

3. **Weapons/Items**:
   - Stick, Stone, Sword, Gun, Knife, Poison Dart, Molotov
   - Fruits (mango, coconut, berries), Medicine bottle, Food can

### Animations Needed
- **Locomotion**: Idle, Walk, Run, Sprint, Jump, Fall, Land, Crouch, Crawl (pipe), Swim
- **Combat**: Light Attack (3 variants), Heavy Attack, Block, Dodge, Hurt, Death
- **Interaction**: Pick up, Eat, Drink Medicine, Craft, Open Door, Climb
- **Unique**: Pipe squeeze (front perspective), Stealth takedown (Mira), Boss special attacks
- **Facial**: 9 lip-sync mouth shapes + emotions (happy, sad, angry, surprised)

### Audio Assets
- Background music tracks (7+ unique tracks)
- SFX library (50+ unique sounds)
- Voice acting lines for all cutscenes (can use text-to-speech for prototype)

---

## Development Milestones

### Phase 1: Core Systems (Weeks 1-3)
- [ ] Player controller with all movement types
- [ ] Camera system with all 5 modes
- [ ] Basic combat (melee + ranged)
- [ ] Inventory system
- [ ] Save/load system

### Phase 2: First Island (Weeks 4-6)
- [ ] Wrecked boat environment
- [ ] Survival mechanics (hunger, health)
- [ ] Snake AI and combat
- [ ] Collectibles and store
- [ ] Boat repair quest line
- [ ] First fisherman combat encounter
- [ ] Opening cutscene

### Phase 3: Second Island (Weeks 7-9)
- [ ] Mira's character controller
- [ ] Puzzle mechanics
- [ ] Stealth system
- [ ] Temple environment
- [ ] Mira's cutscenes

### Phase 4: Reunion & Polish (Weeks 10-12)
- [ ] Reunion island environment
- [ ] Character switching system
- [ ] Boss fight
- [ ] All remaining cutscenes with lip-sync
- [ ] Full audio implementation
- [ ] Mobile optimization and touch controls
- [ ] UI polish and settings menu

---

## Performance Optimization (Mobile)

1. **LOD System**: Reduce mesh detail at distance
2. **Occlusion Culling**: Hide objects behind walls
3. **Texture Atlasing**: Combine textures to reduce draw calls
4. **Object Pooling**: Reuse bullets, enemies, particle effects
5. **Mobile-Specific Settings**:
   - Shadow quality: Low (or baked shadows only)
   - Particle count: Reduced by 50%
   - View distance: 100 meters max
   - Target FPS: 30 (configurable to 60 on high-end devices)
   - Texture resolution: 512x512 max for props, 1024x1024 for characters

---

## Testing Checklist

- [ ] Camera transitions are smooth (no jarring jumps)
- [ ] All 3 camera modes work correctly in their zones
- [ ] Combat feels responsive on touch controls
- [ ] Inventory drag-and-drop works on touchscreen
- [ ] Save/load preserves all state correctly
- [ ] Cutscenes play without audio sync issues
- [ ] Lip-sync matches dialogue timing
- [ ] Game runs at 30+ FPS on mid-range Android (e.g., Snapdragon 665)
- [ ] Memory usage stays under 1GB RAM
- [ ] No crashes during island transitions
- [ ] Character switching works seamlessly
- [ ] Boss fight is challenging but fair
- [ ] All subtitles display correctly
- [ ] Background music transitions smoothly
- [ ] SFX play at correct 3D positions

---

## Notes for Claude

1. **Start with Phase 1 core systems** — get player movement, camera, and combat working first before adding content.
2. **Use placeholder assets** — colored cubes/blocks for characters, simple primitives for environment. Focus on gameplay feel.
3. **Implement one island completely** before copying structure to others.
4. **Test on actual mobile device early** — Godot's mobile renderer behaves differently than desktop.
5. **Use Godot's built-in NavigationMesh** for enemy pathfinding.
6. **For lip-sync prototype**: Use simple mouth open/close animation synced to audio volume if Rhubarb integration is complex.
7. **Audio**: Use placeholder royalty-free music from sites like FreeMusicArchive or Incompetech for prototype.
8. **Character models**: Use Mixamo for free rigged characters and animations if custom modeling isn't available.
9. **Version control**: Commit after each major system implementation.
10. **Performance**: Profile with Godot's built-in profiler regularly.

---

*This prompt represents the complete game design document and technical specification for "Stranded Souls". Build iteratively, test frequently, and prioritize fun gameplay feel above graphical fidelity in early stages.*
