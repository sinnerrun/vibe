class_name Melee
extends RefCounted
# Melee / utility-slot weapon data. Pure data, like Weapons.gd: Cleaver.gd does the work.
# Future melee weapons (knife, katana, axe, bat, chainsaw) get an entry here; a weapon that
# needs a different attack shape can add its own keys and a new controller.

const DATA: Dictionary = {
	"cleaver": {
		"name": "Kinetic Cleaver",
		"cooldown": 1.40,        # seconds, x RunStats.utility_cooldown_mult
		"range": 3.8,            # metres, x RunStats.utility_range_mult
		"arc_deg": 110.0,        # full horizontal cone (+-55 from camera forward)
		"chest_height": 1.0,     # swing plane above the player's feet
		"damage": 65.0,          # x RunStats.damage_mult
		"knockback": 14.0,       # m/s radial impulse (EnemyBase applies knockback_mult)
		"pull_radius": 7.5,      # soul pull radius, x utility_range_mult
		"pull_speed": 24.0,      # orb magnet speed (the orb's own ramp continues from here)
		"hit_stop": 0.04,        # visual hold only; never touches Engine.time_scale
		"roll_deg": 3.0,         # camera roll punch (alternates left/right)
		"fire_lock": 0.20,       # seconds the gun can't fire while the blade swings
	},
}

static func value(id: String, key: String) -> float:
	return float((DATA[id] as Dictionary)[key])

static func weapon_name(id: String) -> String:
	return String((DATA[id] as Dictionary)["name"])
