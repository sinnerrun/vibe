extends Node
# Autoload singleton (no class_name on purpose: it would clash with the autoload name).

const SAVE_PATH: String = "user://save_data.cfg"
const UPGRADE_IDS: Array[String] = ["damage", "armor", "max_hp", "mobility", "greed"]
const MAX_RANKS: Dictionary = {"damage": 10, "armor": 12, "max_hp": 10, "mobility": 8, "greed": 10}
const UPGRADE_NAMES: Dictionary = {
	"damage": "Damage", "armor": "Armor", "max_hp": "Max Health",
	"mobility": "Mobility", "greed": "Soul Greed",
}
const UPGRADE_DESCS: Dictionary = {
	"damage": "+6% damage",
	"armor": "+5% damage reduction",
	"max_hp": "+15 max HP",
	"mobility": "+4% speed, -6% dash cooldown",
	"greed": "+10% Soul Essence gain",
}

# Abilities unlocked in the meta-shop. "available": false = not implemented yet (shown as
# COMING SOON). Utilities (Cleaver, Grapple) arrive in later milestones.
const ABILITY_IDS: Array[String] = ["dash", "air_dash", "double_jump", "cleaver", "grapple"]
const UTILITY_IDS: Array[String] = ["cleaver", "grapple"]
const ABILITIES: Dictionary = {
	"dash": {"name": "Ground Dash", "cost": 35, "desc": "Q / Shift dash (on the ground)", "requires": ""},
	"air_dash": {"name": "Air Dash", "cost": 75, "desc": "Dash in mid-air, once per jump", "requires": "dash"},
	"double_jump": {"name": "Double Jump", "cost": 60, "desc": "One extra jump in mid-air", "requires": ""},
	"cleaver": {"name": "Kinetic Cleaver", "cost": 35, "desc": "Utility: wide close-range slash", "requires": "", "available": false},
	"grapple": {"name": "Grapple Hook", "cost": 180, "desc": "Utility: swing toward walls and Brutes", "requires": "", "available": false},
}

var soul_essence: int = 0
var unlocked: Dictionary = {}
var equipped_utility: String = ""
var runs_completed: int = 0
var ranks: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in UPGRADE_IDS:
		ranks[id] = 0
	for aid: String in ABILITY_IDS:
		unlocked[aid] = false
	load_data()

func load_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	soul_essence = maxi(0, int(cfg.get_value("progress", "soul_essence", 0)))
	runs_completed = maxi(0, int(cfg.get_value("progress", "runs_completed", 0)))
	equipped_utility = String(cfg.get_value("progress", "equipped_utility", ""))
	for aid: String in ABILITY_IDS:
		unlocked[aid] = bool(cfg.get_value("unlocks", aid, false))
	for id: String in UPGRADE_IDS:
		ranks[id] = clampi(int(cfg.get_value("upgrades", id, 0)), 0, int(MAX_RANKS[id]))

func save_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("progress", "soul_essence", soul_essence)
	cfg.set_value("progress", "runs_completed", runs_completed)
	cfg.set_value("progress", "equipped_utility", equipped_utility)
	for aid: String in ABILITY_IDS:
		cfg.set_value("unlocks", aid, bool(unlocked[aid]))
	for id: String in UPGRADE_IDS:
		cfg.set_value("upgrades", id, int(ranks[id]))
	cfg.save(SAVE_PATH)

func get_rank(id: String) -> int:
	return int(ranks.get(id, 0))

func is_maxed(id: String) -> bool:
	return get_rank(id) >= int(MAX_RANKS[id])

# Cost of the NEXT rank: 20, 30, 45, 68, 101 ...
func cost_for(id: String) -> int:
	return int(round(20.0 * pow(1.5, float(get_rank(id)))))

func add_essence(amount: int) -> void:
	soul_essence += maxi(0, amount)
	save_data()

func is_first_run() -> bool:
	if runs_completed > 0 or soul_essence > 0:
		return false
	for aid: String in ABILITY_IDS:
		if has_ability(aid):
			return false
	for id: String in UPGRADE_IDS:
		if get_rank(id) > 0:
			return false
	return true

# Called once when a run ends: banks the essence and counts the run.
func finish_run(essence: int) -> void:
	runs_completed += 1
	add_essence(essence)

func has_ability(id: String) -> bool:
	return bool(unlocked.get(id, false))

func ability_name(id: String) -> String:
	return String((ABILITIES[id] as Dictionary)["name"])

func ability_desc(id: String) -> String:
	return String((ABILITIES[id] as Dictionary)["desc"])

func ability_cost(id: String) -> int:
	return int((ABILITIES[id] as Dictionary)["cost"])

func ability_requirement(id: String) -> String:
	return String((ABILITIES[id] as Dictionary)["requires"])

func ability_available(id: String) -> bool:
	return bool((ABILITIES[id] as Dictionary).get("available", true))

func can_buy_ability(id: String) -> bool:
	if has_ability(id) or not ability_available(id):
		return false
	var req: String = ability_requirement(id)
	if req != "" and not has_ability(req):
		return false
	return soul_essence >= ability_cost(id)

func buy_ability(id: String) -> bool:
	if not can_buy_ability(id):
		return false
	soul_essence -= ability_cost(id)
	unlocked[id] = true
	if UTILITY_IDS.has(id) and equipped_utility == "":
		equipped_utility = id   # first utility auto-equips
	save_data()
	return true

func equip_utility(id: String) -> void:
	if UTILITY_IDS.has(id) and has_ability(id):
		equipped_utility = id
		save_data()

func try_buy(id: String) -> bool:
	if is_maxed(id):
		return false
	var cost: int = cost_for(id)
	if soul_essence < cost:
		return false
	soul_essence -= cost
	ranks[id] = get_rank(id) + 1
	save_data()
	return true

func reset_save() -> void:
	soul_essence = 0
	equipped_utility = ""
	for aid: String in ABILITY_IDS:
		unlocked[aid] = false
	runs_completed = 0
	for id: String in UPGRADE_IDS:
		ranks[id] = 0
	save_data()
