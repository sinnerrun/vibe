# Vibe Roguelike FPS - Godot 4.8 Starter Project

A complete, high-performance, single-player 3D FPS starter project built in Godot 4.8 using Jolt Physics and the Forward+ renderer.

## Controls
- **Move:** W, A, S, D
- **Jump:** Space
- **Crouch:** Left Ctrl or C (Hold)
- **Dash:** Q or Left Shift
- **Fire:** Left Mouse Button
- **Reload:** R
- **Toggle Mouse Capture:** Escape

## Architecture
- **Main (`Main.gd`, `Main.tscn`):** Procedurally builds the test range environment (floor, walls, cover blocks, elevated platform, staircase, and exact 1.3m clearance crouch tunnel), WorldEnvironment (skysphere, dark ambient, glow, fog, filmlonap), moonlight, accent lighting, 5 TargetDummies, and instantiates the Player and HUD.
- **Player (`Player.gd`, `Player.tscn`):** CharacterBody3D featuring smooth ground/air acceleration and friction, state-machine crouch with ceiling clearance check (`RayCast3D`), dash with momentum carry-over and FOV kick, mouse look with separated camera pitch and weapon recoil, strafe roll tilt, and procedural head-bob.
- **Pistol (`Pistol.gd`):** Procedural viewmodel built from primitive meshes (slide, grip, barrel, emissive sight dot), mouse-sway, velocity bob, semi-auto raycast hitscan with dynamic spread (scaling with movement, airtime, and firing), muzzle flash, sparks, and an ammo/reload tween system.
- **TargetDummy (`TargetDummy.gd`, `TargetDummy.tscn`):** StaticBody3D enemy with a dedicated child head `StaticBody3D` on layer 4, 100 HP, hit-flash, billboard health bar, and auto-respawn after 3.0 seconds with scale-in animation.
- **HUD (`HUD.gd`):** CanvasLayer displaying a 4-line expanding crosshair tied to gun spread, ammo counter, reload notification, crouch status, and dash cooldown indicator.

## Collision Layers
- **Layer 1 (`world`):** Environment geometry, floors, walls, cover, tunnel.
- **Layer 2 (`player`):** Player character body.
- **Layer 3 (`enemy`):** Target dummy body (25 damage).
- **Layer 4 (`enemy_head`):** Target dummy head collider (50 damage headshot).
- **Layer 5 (`fx`):** Visual effects and particles.

## Key Tunables & Limitations
- **Walk Speed:** ~6 m/s | **Crouch Speed:** ~3 m/s | **Dash Speed:** 22 m/s (1.2s cooldown).
- **Crouch Clearance:** Tunnel height is 1.3m. Standing height (1.8m) cannot enter; crouch height (1.0m) passes easily.
- **Viewmodel Limitation:** To prevent wall clipping while keeping the weapon close to the camera, the viewmodel is parented directly to the camera node with local offsets.
