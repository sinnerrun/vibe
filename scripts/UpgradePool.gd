class_name UpgradePool
extends RefCounted
# In-run level-up cards. Every card is stackable up to "max". Cards only ever modify
# RunStats, never the save file. (Split Shot, Ricochet, Overload, Explosive Headshots and
# Utility Mastery all exist now.)

const CARDS: Dictionary = {
	"magnet": {"name": "Soul Magnet", "desc": "+45% pickup radius\n+15% XP gain", "max": 5},
	"vampiric": {"name": "Vampiric CQC", "desc": "Kills within 6 m\nheal +6 HP", "max": 5},
	"glass_cannon": {"name": "Glass Cannon (Cursed)", "desc": "+55% damage, +25% fire rate\n-25% max HP", "max": 2},
	"deadeye": {"name": "Airborne Deadeye", "desc": "Crit hits while airborne\ndeal +50% damage", "max": 3},
	"split_shot": {"name": "Split Shot", "desc": "+2 bullets per shot, fanned in 4 deg steps\nSide pellets deal 60% damage", "max": 3},
	"ricochet": {"name": "Ricochet Rounds", "desc": "Bullets bounce off walls (+1 per rank)\nEach bounce keeps 80% damage", "max": 3},
	"overload": {"name": "Overload Precision", "desc": "A crit from a FULL magazine overcharges\nyour next shot: x2.5 damage, pierces", "max": 3},
	"explosive": {"name": "Explosive Headshots", "desc": "Crit kills explode: 4 m blast,\n50% of the shot's damage + knockback", "max": 3},
	"utility_mastery": {"name": "Utility Mastery", "desc": "Utility cooldown -15% / -28% / -40%\nUtility range +15% / +30% / +45%", "max": 3},
	"dash_reload": {"name": "Dash Reload", "desc": "Dashing instantly\nrefills your magazine", "max": 1},
}

# Rank tables (absolute per rank, not stacked multiplicatively)
const MASTERY_COOLDOWN: Array[float] = [1.0, 0.85, 0.72, 0.60]
const MASTERY_RANGE: Array[float] = [1.0, 1.15, 1.30, 1.45]

# Utility Mastery does nothing without a utility, so it never rolls until one is equipped.
static func is_available(id: String) -> bool:
	if id == "utility_mastery":
		return SaveManager.equipped_utility != "" and SaveManager.has_ability(SaveManager.equipped_utility)
	return true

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
		if stats.get_upgrade_rank(id) < max_rank(id) and is_available(id):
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
		"utility_mastery":
			var r: int = clampi(stats.get_upgrade_rank(id), 0, MASTERY_COOLDOWN.size() - 1)
			stats.utility_cooldown_mult = MASTERY_COOLDOWN[r]
			stats.utility_range_mult = MASTERY_RANGE[r]
