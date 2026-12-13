class_name Weapons
extends RefCounted
# Weapon roster + runtime skin presets. Pure data and helpers; Pistol.gd does the work.
# Every weapon is semi-auto and reuses Pistol.perform_hitscan() / trace_ray().

# Tests (or a different asset folder) can redirect a model path: id -> "res://..."
static var path_overrides: Dictionary = {}

const IDS: Array[String] = ["street_compact", "deagle50", "tactical_suppressed"]
const SKIN_IDS: Array[String] = ["standard", "sodium_alley", "concrete_block", "gold_core"]

# spread numbers: bloom_deg per shot; move_spread = spread per m/s of speed (tangent units)
# recoil_* are CAMERA kick in degrees. Ratios follow the milestone spec, anchored to the 1.2 deg
# the starter pistol already had (Deagle x2.5, Tactical x0.73).
const DATA: Dictionary = {
	"street_compact": {
		"name": "Street Compact", "glb": "res://assets/weapons/Pistol_StreetCompact.glb",
		"length": 0.21, "cost": 0,
		"max_ammo": 12, "reload": 0.9, "cooldown": 0.16, "body": 25.0, "head": 50.0,
		"bloom_deg": 0.9, "move_spread": 0.003, "air_spread": 0.025, "max_spread": 0.06,
		"recoil_pitch": 1.2, "recoil_yaw": 0.3, "kick_mult": 1.0,
		"combo_timeout": 4.0, "pierce": 0, "pierce_falloff": 1.0, "flash_scale": 1.0,
		"hip_offset": Vector3(0.18, -0.15, -0.34),
		"trait": "Street Tempo: 50% less movement spread",
	},
	"deagle50": {
		"name": "Deagle .50", "glb": "res://assets/weapons/Pistol_Deagle50.glb",
		"length": 0.27, "cost": 90,
		"max_ammo": 7, "reload": 1.25, "cooldown": 0.38, "body": 55.0, "head": 135.0,
		"bloom_deg": 2.2, "move_spread": 0.006, "air_spread": 0.025, "max_spread": 0.08,
		"recoil_pitch": 3.0, "recoil_yaw": 0.75, "kick_mult": 1.8,
		"combo_timeout": 4.0, "pierce": 1, "pierce_falloff": 0.75, "flash_scale": 1.6,
		"hip_offset": Vector3(0.18, -0.155, -0.36),
		"trait": "Over-Penetration: pierces 1 extra enemy (75% dmg)",
	},
	"tactical_suppressed": {
		"name": "Tactical Suppressed", "glb": "res://assets/weapons/Pistol_TacticalSuppressed.glb",
		"length": 0.35, "cost": 110,
		"max_ammo": 10, "reload": 1.0, "cooldown": 0.21, "body": 30.0, "head": 75.0,
		"bloom_deg": 0.55, "move_spread": 0.006, "air_spread": 0.00875, "max_spread": 0.05,
		"recoil_pitch": 0.87, "recoil_yaw": 0.21, "kick_mult": 0.8,
		"combo_timeout": 6.0, "pierce": 0, "pierce_falloff": 1.0, "flash_scale": 0.3,
		"hip_offset": Vector3(0.18, -0.15, -0.36),
		"trait": "Deadeye Window: crit combo lasts 6 s",
	},
}

# kind: headshots = lifetime crit pulls, survive = best run time (s), combo = best crit combo
const SKINS: Dictionary = {
	"standard": {"name": "Standard Issue", "kind": "", "amount": 0, "req": "Default"},
	"sodium_alley": {"name": "Sodium Alley", "kind": "headshots", "amount": 100, "req": "100 lifetime crits"},
	"concrete_block": {"name": "Concrete Block", "kind": "survive", "amount": 120, "req": "Survive 2:00 (tier 4)"},
	"gold_core": {"name": "Gold Core", "kind": "combo", "amount": 25, "req": "Reach a x25 crit combo"},
}

# [color, metallic, roughness] for the 3 material slots:
# 0 Mat_TopWhiteCCC (slide + baseplate), 1 Mat_BaseGunmetal (accents / suppressor), 2 Mat_GripScales
const SKIN_MATS: Dictionary = {
	"standard": [[Color("#CCCCCC"), 0.3, 0.45], [Color("#3B3F44"), 0.85, 0.35], [Color("#16181A"), 0.0, 0.9]],
	"sodium_alley": [[Color("#2B2623"), 0.7, 0.6], [Color("#B8761F"), 0.6, 0.5], [Color("#202225"), 0.0, 0.9]],
	"concrete_block": [[Color("#6B6E70"), 0.0, 0.95], [Color("#2A2C2E"), 0.8, 0.4], [Color("#0C0D0E"), 0.0, 0.95]],
	"gold_core": [[Color("#B9BBBE"), 1.0, 0.3], [Color("#A58A3C"), 1.0, 0.35], [Color("#121315"), 0.0, 0.9]],
}

static func model_path(id: String) -> String:
	if path_overrides.has(id):
		return String(path_overrides[id])
	return String((DATA[id] as Dictionary)["glb"])

static func weapon_name(id: String) -> String:
	return String((DATA[id] as Dictionary)["name"])

static func summary(id: String) -> String:
	var w: Dictionary = DATA[id]
	return "%d rounds | %d / %d dmg | %.2fs reload %.2fs\n%s" % [
		int(w["max_ammo"]), int(w["body"]), int(w["head"]), float(w["cooldown"]), float(w["reload"]), String(w["trait"])]

static func skin_materials(skin_id: String) -> Array[StandardMaterial3D]:
	var names: Array[String] = ["Mat_TopWhiteCCC", "Mat_BaseGunmetal", "Mat_GripScales"]
	var out: Array[StandardMaterial3D] = []
	var specs: Array = SKIN_MATS.get(skin_id, SKIN_MATS["standard"])
	for i in 3:
		var spec: Array = specs[i]
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.resource_name = names[i]
		m.albedo_color = spec[0] as Color
		m.metallic = float(spec[1])
		m.roughness = float(spec[2])
		out.append(m)
	return out

# Which of the 3 slots a glb material belongs to (by name), or the fallback index.
static func slot_for_material(mat_name: String, fallback: int) -> int:
	if mat_name.contains("TopWhite"):
		return 0
	if mat_name.contains("Gunmetal"):
		return 1
	if mat_name.contains("GripScales") or mat_name.contains("Grip"):
		return 2
	return clampi(fallback, 0, 2)
