class_name UpgradePool
extends RefCounted
# In-run level-up cards. Every card is stackable up to "max". Cards only ever modify
# RunStats, never the save file. (Split Shot, Ricochet, Overload, Explosive Headshots and
# Utility Mastery arrive with their systems in later milestones.)

const CARDS: Dictionary = {
	"magnet": {"name": "Soul Magnet", "desc": "+45% pickup radius\n+15% XP gain", "max": 5},
	"vampiric": {"name": "Vampiric CQC", "desc": "Kills within 6 m\nheal +6 HP", "max": 5},
	"glass_cannon": {"name": "Glass Cannon (Cursed)", "desc": "+55% damage, +25% fire rate\n-25% max HP", "max": 2},
	"deadeye": {"name": "Airborne Deadeye", "desc": "Crit hits while airborne\ndeal +50% damage", "max": 3},
	"dash_reload": {"name": "Dash Reload", "desc": "Dashing instantly\nrefills your magazine", "max": 1},
}

static func card_name(id: String) -> String:
	return String((CARDS[id] as Dictionary)["name"])

static func card_desc(id: String) -> String:
	return String((CARDS[id] as Dictionary)["desc"])

static func max_rank(id: String) -> int:
	return int((CARDS[id] as Dictionary)["max"])

# Up to `count` distinct cards that aren't maxed yet.
static func roll(stats: RunStats, count: int) -> Array[String]:
	var ids: Array[String] = []
	for id: String in CARDS.keys():
		if stats.get_upgrade_rank(id) < max_rank(id):
			ids.append(id)
	ids.shuffle()
	var out: Array[String] = []
	for i in mini(count, ids.size()):
		out.append(ids[i])
	return out

static func apply(id: String, stats: RunStats) -> void:
	match id:
		"magnet":
			stats.pickup_radius *= 1.45
			stats.xp_gain_mult += 0.15
		"vampiric":
			stats.vampiric_heal += 6.0
		"glass_cannon":
			stats.damage_mult *= 1.55
			stats.fire_rate_mult *= 1.25
			stats.set_max_hp(stats.max_hp * 0.75)
		"deadeye":
			stats.airborne_crit_bonus += 0.5
		"dash_reload":
			stats.dash_reload = true
