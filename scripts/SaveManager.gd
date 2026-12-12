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

var soul_essence: int = 0
var runs_completed: int = 0
var ranks: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in UPGRADE_IDS:
		ranks[id] = 0
	load_data()

func load_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	soul_essence = maxi(0, int(cfg.get_value("progress", "soul_essence", 0)))
	runs_completed = maxi(0, int(cfg.get_value("progress", "runs_completed", 0)))
	for id: String in UPGRADE_IDS:
		ranks[id] = clampi(int(cfg.get_value("upgrades", id, 0)), 0, int(MAX_RANKS[id]))

func save_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("progress", "soul_essence", soul_essence)
	cfg.set_value("progress", "runs_completed", runs_completed)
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
	for id: String in UPGRADE_IDS:
		if get_rank(id) > 0:
			return false
	return true

# Called once when a run ends: banks the essence and counts the run.
func finish_run(essence: int) -> void:
	runs_completed += 1
	add_essence(essence)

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
	runs_completed = 0
	for id: String in UPGRADE_IDS:
		ranks[id] = 0
	save_data()
