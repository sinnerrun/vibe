# Vibe Level Editor

Open it from the start screen: **LEVEL EDITOR**. Levels are saved as native Godot resources
(`.tres`) in `user://levels/` and appear under **CUSTOM LEVELS** on the start screen.

## Controls
| Action | Input |
|---|---|
| Orbit / pan / zoom | MMB drag / Shift+MMB drag / mouse wheel |
| Fly | hold RMB + WASD, Q/E down/up, Shift = fast |
| Tools | Q select, W move, E rotate, R scale |
| Place | pick an asset, click to place, `[` `]` rotate the ghost, Esc stops |
| Multi-select | Shift/Ctrl+click, Ctrl+A |
| Drag object | click-drag a selected object (X / Z / C lock the X / Z / Y axis) |
| Snap | G toggles grid+rotation snap, toolbar sets sizes; **Surface** drops objects onto what is under the cursor |
| Duplicate / delete | Ctrl+D / Delete |
| Group / ungroup | Ctrl+G / Ctrl+Shift+G (or drag in the hierarchy to parent) |
| Undo / redo | Ctrl+Z / Ctrl+Y |
| Focus | F |
| Save / save as / open / new | Ctrl+S / Ctrl+Shift+S / Ctrl+O / Ctrl+N |
| Playtest | F5 or PLAY (validates first); Esc, then RETURN TO EDITOR, comes back with unsaved work intact |

Nothing selected = level settings (name, environment preset, horde director on/off and cap).

## Adding assets (no editor code changes)
Drop a script into `res://scripts/level/packs/` that extends `AssetPack`:

```gdscript
extends AssetPack
func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	out.append(def("my_crate", "My Crate", "Props & Decorations", _build)
		.vec3("size", "Size", Vector3(1, 1, 1)).choice("material", "Material", "wood", ObjectKit.MATERIALS).collision())
	return out
func _build(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc          # k.sc = the object's scale, baked into geometry
	k.obox(Vector3(0, s.y * 0.5, 0), s, k.mat(String(p["material"])))
```
`ObjectKit` gives every `MapKit` helper (boxes, wedges, fences, trees, cars, cables) in object-local
space; `k.obox` honours the object's Collision / Navigation switches, `k.dbox` is decoration only.
Property types: `num`, `whole`, `toggle`, `choice`, `color`, `vec3`, plus `prop(key, label, "string", default)`.
The asset appears in the browser and inspector automatically, and the same builder runs in the game.
New categories appear after the built-in ones.

## Level format
`LevelData` (`.tres`): `format_version`, `level_name`, `settings`, and an ordered list of `LevelObject`s
(`uid`, `asset_id`, `object_name`, `parent_uid`, `position`, `rotation_deg`, `scale`, `props`).
Assets are referenced by id, so levels stay valid when asset visuals change; missing ids are reported
by validation and shown as magenta boxes in the editor.
