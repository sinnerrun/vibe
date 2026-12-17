# Vibe

**Vibe** is a single-player 3D roguelike FPS built with Godot 4.8, GDScript, the Forward+ renderer and Jolt Physics.

This README is a working project reference for developers and AI coding assistants. It distinguishes the current implementation from planned work. When in doubt, the repository's current code and scenes are authoritative.

## Project at a glance

- Engine: Godot 4.8
- Language: GDScript
- Renderer: Forward+
- Physics: Jolt Physics
- Main scene: `res://scenes/StartScreen.tscn`
- Persistent save: `user://save_data.cfg`
- Custom levels: `user://levels/*.tres`

## Current game loop

1. Start at the main menu.
2. Enter the built-in level, **Saburtalo Dvor**, or choose a custom level.
3. Fight enemy waves, earn XP and Soul Essence, and collect drops.
4. Choose in-run upgrade cards when levelling up.
5. Survive as long as possible; run results and eligible rewards contribute to persistent progression.
6. Spend banked Soul Essence in the Armory / Upgrades menu between runs.

The built-in level is a compact combat prototype, not the complete Vibe city. The wider city, narrative campaign and larger world are design goals, not implemented features of this repository.

## Implemented systems

### Player and movement

`Player.gd` is a `CharacterBody3D` with ground/air movement, jumping, crouching, ground dash, unlockable air dash and double jump, mouse look, adjustable FOV/sensitivity, camera feedback and weapon recoil integration. A per-run `RunStats` node tracks run state.

Key files: `scripts/Player.gd`, `scenes/Player.tscn`, `scripts/RunStats.gd`.

### Weapons and melee

The current firearm implementation is a hitscan pistol framework, not yet a general multi-class weapon framework.

- `Pistol.gd` handles the viewmodel rig, firing, raycasts, hit detection, ammunition/reload, spread, recoil, muzzle effects, shell ejection, hit feedback and special shot interactions.
- `Weapons.gd` is the current roster/data layer. It defines `street_compact`, `deagle50` and `tactical_suppressed`.
- Current pistol models are GLB assets under `assets/weapons/`.
- Weapon skins are data-driven material presets in `Weapons.gd`.
- Currently defined firearms use semi-automatic hitscan. General automatic/burst fire, shotgun pellet firing and a player firearm projectile framework are not yet implemented.
- Melee is separate: inspect `Melee.gd` and `Cleaver.gd`.

Key files: `scripts/Pistol.gd`, `scripts/Weapons.gd`, `scripts/PlayerArms.gd`, `scripts/ShellPool.gd`, `scripts/Melee.gd`, `scripts/Cleaver.gd`.

### Enemies and combat

Enemy behaviour is shared through `EnemyBase.gd`; concrete archetypes extend it.

- **Rusher:** close-range pursuer.
- **Spitter:** ranged enemy with a telegraphed, interruptible projectile attack.
- **Brute:** heavy close-range enemy with high health, reduced knockback and specialised navigation constraints.

`EnemyBase.gd` handles shared health/damage, navigation, movement, hit reactions, death and reward drops. `EnemySpawner.gd` directs the horde in the built-in level. `SpitterProjectile.gd` is an enemy projectile, not a player firearm projectile framework.

Key files: `scripts/EnemyBase.gd`, `scripts/Rusher.gd`, `scripts/Spitter.gd`, `scripts/Brute.gd`, `scripts/EnemySpawner.gd`, `scripts/SpitterProjectile.gd`, `scripts/SoulOrb.gd`.

### Progression and saving

Keep the two progression layers distinct.

- **In-run progression:** `RunStats.gd` tracks health, run time, kills, XP, level-ups, temporary modifiers and card ranks. `UpgradePool.gd` defines/applies in-run cards. These changes are run-local.
- **Persistent progression:** `SaveManager.gd` is an autoload singleton. It stores Soul Essence, weapon/skin unlocks and equipment, abilities, permanent upgrade ranks, run records and options in `user://save_data.cfg`.
- **Armory / Upgrades:** `ShopPanel.gd` presents persistent unlocks/upgrades. `StartScreen.gd` owns the menu flow.
- **Run UI:** `HUD.gd`, `StatsHUD.gd`, `LevelUpUI.gd`, `PauseUI.gd` and `GameOverUI.gd`.

Do not move temporary run upgrades into the persistent save layer, or make permanent purchases affect an active run unless explicitly required by the design.

Key files: `scripts/RunStats.gd`, `scripts/UpgradePool.gd`, `scripts/SaveManager.gd`, `scripts/ShopPanel.gd`.

### Level building and navigation

- `Main.gd` creates the runtime world, environment, navigation, player, horde director and HUD.
- `Map1.gd` builds the current Saburtalo Dvor level using shared helpers in `MapKit.gd`.
- Runtime navigation meshes are baked from map navigation geometry. The built-in setup uses separate navigation layers for smaller/crouch-capable enemies and the larger Brute.
- `LevelSession.gd` carries level/editor/playtest state across scene changes.

Key files: `scripts/Main.gd`, `scripts/Map1.gd`, `scripts/MapKit.gd`, `scripts/EnemySpawner.gd`, `scripts/level/`.

### In-game Level Editor

The Level Editor is an implemented feature accessible from the main menu.

- It edits a live WYSIWYG world built from the same asset builders used at runtime.
- It supports object placement, selection/multi-selection, transform tools, snapping, duplication/deletion, grouping/parenting, undo/redo, validation, save/open and playtesting.
- Levels are saved as native Godot `.tres` resources in `user://levels/`; custom levels appear under **CUSTOM LEVELS**.
- The editor uses `LevelData` and `LevelObject` resources; objects reference assets by stable asset ID.
- The asset browser is populated from code-defined `AssetPack` scripts. `AssetRegistry.gd` discovers scripts in `res://scripts/level/packs/` that extend `AssetPack`; adding a pack script is discovered automatically.
- This is **not** automatic discovery of arbitrary newly imported FBX/OBJ/BLEND/GLB model files. Imported models do not become placeable editor assets merely by being copied into the project; they currently need to be wrapped/registered through the asset-pack/builder workflow.
- The editor and game use the same `AssetDef` builder so placed objects should remain consistent between edit and play modes.

Read [docs/LEVEL_EDITOR.md](docs/LEVEL_EDITOR.md) for editor controls, the asset-pack example and level data format before changing the editor.

Key files:
- Core: `scripts/level/AssetDef.gd`, `AssetPack.gd`, `AssetRegistry.gd`, `LevelData.gd`, `LevelObject.gd`, `LevelMap.gd`, `LevelSession.gd`, `LevelValidator.gd`, `ObjectKit.gd`.
- Editor: `scripts/level/editor/LevelEditor.gd`, `AssetBrowser.gd`, `HierarchyPanel.gd`, `InspectorPanel.gd`, `EditorCamera.gd`, `EditorGizmo.gd`.
- Built-in packs: `scripts/level/packs/`.

## Repository layout

```text
assets/
  textures/             Environment PBR texture sets
  weapons/              Current GLB firearm models and textures
scenes/                  Main, Player, StartScreen, LevelEditor, TargetDummy
scripts/
  Player.gd              Player controller and movement
  Pistol.gd              Current hitscan firearm implementation
  Weapons.gd             Weapon roster and skin data
  EnemyBase.gd           Shared enemy behaviour
  Rusher.gd              Melee pursuer
  Spitter.gd             Ranged enemy
  Brute.gd               Heavy enemy
  RunStats.gd            Run-local state and modifiers
  UpgradePool.gd         In-run upgrade cards
  SaveManager.gd         Persistent progression and settings
  level/                 Level data, builders, registry and runtime
    editor/              In-game Level Editor
    packs/               Code-defined placeable asset packs
docs/
  LEVEL_EDITOR.md        Level Editor guide
project.godot            Godot project configuration and input actions
README.md                This project reference
```

Asset files are intentionally not exhaustively listed. Inspect individual assets only when the task requires it.

## Controls

Input actions are defined in `project.godot`.

| Action | Default input |
|---|---|
| Move | W / A / S / D |
| Jump | Space |
| Crouch | Left Ctrl or C |
| Dash | Left Shift |
| Fire | Left mouse button |
| Reload | R |
| Inspect weapon | F |
| Use utility | Q |
| Escape | Toggle mouse capture / return to menu context |

F11 toggles fullscreen. Some debug-only shortcuts may exist; inspect `Player.gd` before documenting them as player-facing controls. For editor controls, use `docs/LEVEL_EDITOR.md`.

## Collision layers

The names configured in `project.godot` are:

| Layer | Name | Purpose |
|---|---|---|
| 1 | `world` | World geometry |
| 2 | `player` | Player body |
| 3 | `enemy` | Enemy bodies |
| 4 | `enemy_head` | Legacy/dedicated head layer where used; EnemyBase also supports head-zone detection on its body collider |
| 5 | `fx` | Effects |
| 6 | `enemy_projectile` | Enemy projectile interactions |

Check collision masks before changing raycasts, enemy attacks, editor picking or navigation.

## Development status and roadmap

This is a planning snapshot, not a claim that planned features already exist. Update it when priorities or implementation status change.

### Implemented foundation

- First-person movement and combat loop.
- Rusher, Spitter and Brute enemy archetypes.
- XP, in-run cards, Soul Essence and persistent meta upgrades/unlocks.
- Three pistol variants and skin presets.
- Main menu, Armory / Upgrades, options, HUD, pause and game-over UI.
- Custom level data, in-game Level Editor, validation and playtest flow.

### Known gaps / work in progress

- Firearms remain centred on `Pistol.gd` and semi-automatic hitscan pistols. A modular arsenal with multiple weapon classes, automatic/semi-auto/burst modes, shotgun pellet firing and optional physical projectiles is not yet implemented.
- The Level Editor asset catalogue is code-pack based; automatic indexing of arbitrary imported model scenes is not implemented.
- A hierarchy selection crash has been observed: Godot reports that the Tree cannot be cleared or populated during mouse-selection events in `HierarchyPanel.gd`. The refresh/selection flow requires correction and testing. Do not assume it is fixed unless verified in the current code and runtime.
- Some abilities/mechanics may be represented as locked or coming-soon entries. Check implementation before treating them as playable.

### Planned direction discussed

1. Stabilise and QA existing progression and core gameplay.
2. Improve the Training / Arsenal experience for testing weapons, abilities and combinations, keeping sandbox testing separate from saved progression.
3. Refine and QA the Level Editor, including hierarchy selection and a more useful reusable asset workflow.
4. Build a modular firearm system around a curated subset of weapon models. Keep hitscan for conventional firearms, use multi-ray hitscan for shotguns, and add physical projectiles only where projectile travel improves gameplay. Initial scope excludes attachments; skins/visual variants remain separate from weapon mechanics.

Confirm the current task and repository state before starting roadmap work; priorities may change.

## Working with this repository

### Source of truth

1. Read this README for project orientation.
2. Read the focused guide for the subsystem being changed (currently `docs/LEVEL_EDITOR.md` for editor work).
3. Inspect the actual implementation and its direct callers before proposing or changing architecture.
4. Treat code and current scenes as authoritative over old comments, chat summaries or outdated plans.
5. Clearly distinguish implemented, partially implemented, experimental and planned behaviour.

### Efficient workflow for developers and AI assistants

- Start with the specific script(s), scene(s), resource(s) and direct dependencies relevant to the task.
- Do not recursively enumerate or read the whole repository for routine changes.
- Do not bulk-open or repeatedly inspect `assets/`; binary models and textures rarely need to be loaded for code tasks.
- Avoid repeated full-tree scans. Use targeted filename searches or known paths.
- Re-read files when they have changed or when verification requires it; otherwise reuse already inspected context.
- For asset work, inspect only the exact model, texture, import settings or material involved. Keep asset inventories lightweight.
- Prefer small, scoped changes over broad rewrites. Preserve existing behaviour unless the task explicitly changes it.
- Before editing, identify the owning system, data flow, signal/callers and save/load implications.
- Run the narrowest useful validation first, followed by relevant integration checks. Report what was and was not tested; never claim an unrun test passed.

### Important architecture boundaries

- `SaveManager` owns persistent meta progression and settings; `RunStats` owns temporary per-run state.
- `UpgradePool` defines in-run cards; do not conflate cards with permanent shop upgrades.
- `Pistol` currently owns much of the firearm runtime. Refactor incrementally and preserve its special shot interactions unless deliberately redesigned.
- `EnemyBase` owns shared enemy behaviour; archetype scripts should specialise it rather than duplicate shared systems.
- `MapKit` / `ObjectKit` provide reusable geometry builders. Preserve the intended shared building/navigation paths for built-in and custom levels.
- `AssetRegistry` discovers `AssetPack` scripts, not arbitrary model files. Do not describe automatic model discovery as an existing feature.
- Custom levels store asset IDs and object properties, not duplicated generated scenes. Preserve stable IDs or provide migration when changing them.
- Level Editor playtesting uses `LevelSession` to preserve editor state across scene changes. Avoid breaking unsaved edits or undo/redo history.

### Save data and resource formats

- Preserve compatibility with existing `user://save_data.cfg` and saved `.tres` levels where practical.
- If a schema change is necessary, add explicit versioning/migration or safe defaults.
- Never reset player progression or user-created levels as a shortcut.

### Completion report

For code tasks, report:
- What changed and why.
- Files changed.
- Behaviour preserved or intentionally changed.
- Tests actually run and their results.
- Known limitations and follow-up work.

## Third-party assets and licensing

Check the original licence/terms for every third-party model, texture, sound, plugin or code asset before redistribution or commercial release. Free download does not automatically mean unrestricted commercial use. Keep attribution and licence records where required.
