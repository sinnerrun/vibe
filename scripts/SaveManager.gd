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
# COMING SOON). Cleaver is live (M8); Grapple arrives later.
const ABILITY_IDS: Array[String] = ["dash", "air_dash", "double_jump", "cleaver", "grapple"]
const UTILITY_IDS: Array[String] = ["cleaver", "grapple"]
const ABILITIES: Dictionary = {
	"dash": {"name": "Ground Dash", "cost": 35, "desc": "Shift to dash (on the ground)", "requires": ""},
	"air_dash": {"name": "Air Dash", "cost": 75, "desc": "Dash in mid-air, once per jump", "requires": "dash"},
	"double_jump": {"name": "Double Jump", "cost": 60, "desc": "One extra jump in mid-air", "requires": ""},
	"cleaver": {"name": "Switchblade", "cost": 35, "desc": "Melee [Q]: wide close-range slash", "requires": ""},
	"grapple": {"name": "Grapple Hook", "cost": 180, "desc": "Utility: swing toward walls and Brutes", "requires": "", "available": false},
}

var soul_essence: int = 0
var unlocked_weapons: Dictionary = {}
var equipped_weapon: String = "street_compact"
var unlocked_skins: Dictionary = {}
var equipped_skin: String = "standard"
var lifetime_headshots: int = 0   # crit pulls, all runs
var best_run_time: float = 0.0
var best_combo: int = 0
var unlocked: Dictionary = {}
var equipped_utility: String = ""
var runs_completed: int = 0
var ranks: Dictionary = {}

# ---- player settings (options menu), stored in the same save file under [settings] ----
signal settings_changed
const DEFAULT_SETTINGS: Dictionary = {
	"mouse_sens": 1.0,          # multiplier on the base 0.002 rad/px (0.05 - 1.50)
	"fov": 75.0,                # degrees (75 - 110)
	"fullscreen": false,
	"cross_mode": "adaptive",   # "adaptive" blooms with spread, "static" never moves
	"cross_length": 10,         # px 4 - 24
	"cross_thickness": 2,       # px 1 - 6
	"cross_gap": 6,             # px 0 - 18
	"cross_outline": true,
	"cross_color": "38E8FF",    # html hex, no #
}
var settings: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings = DEFAULT_SETTINGS.duplicate()
	for id: String in UPGRADE_IDS:
		ranks[id] = 0
	for aid: String in ABILITY_IDS:
		unlocked[aid] = false
	_reset_loadout()
	load_data()

func load_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	soul_essence = maxi(0, int(cfg.get_value("progress", "soul_essence", 0)))
	runs_completed = maxi(0, int(cfg.get_value("progress", "runs_completed", 0)))
	equipped_utility = String(cfg.get_value("progress", "equipped_utility", ""))
	equipped_weapon = String(cfg.get_value("progress", "equipped_weapon", "street_compact"))
	equipped_skin = String(cfg.get_value("progress", "equipped_skin", "standard"))
	lifetime_headshots = maxi(0, int(cfg.get_value("progress", "lifetime_headshots", 0)))
	best_run_time = maxf(0.0, float(cfg.get_value("progress", "best_run_time", 0.0)))
	best_combo = maxi(0, int(cfg.get_value("progress", "best_combo", 0)))
	for wid: String in Weapons.IDS:
		unlocked_weapons[wid] = bool(cfg.get_value("weapons", wid, unlocked_weapons[wid]))
	for sid: String in Weapons.SKIN_IDS:
		unlocked_skins[sid] = bool(cfg.get_value("skins", sid, unlocked_skins[sid]))
	if not has_weapon(equipped_weapon):
		equipped_weapon = "street_compact"
	if not has_skin(equipped_skin):
		equipped_skin = "standard"
	for aid: String in ABILITY_IDS:
		unlocked[aid] = bool(cfg.get_value("unlocks", aid, false))
	for id: String in UPGRADE_IDS:
		ranks[id] = clampi(int(cfg.get_value("upgrades", id, 0)), 0, int(MAX_RANKS[id]))
	_load_settings(cfg)

func _load_settings(cfg: ConfigFile) -> void:
	for k: String in DEFAULT_SETTINGS.keys():
		if cfg.has_section_key("settings", k):
			settings[k] = _clean_setting(k, cfg.get_value("settings", k))

# Clamp / validate one value so a hand-edited or old save can never break the UI.
func _clean_setting(key: String, v: Variant) -> Variant:
	match key:
		"mouse_sens":
			return clampf(float(v), 0.05, 1.5)
		"fov":
			return clampf(float(v), 75.0, 110.0)
		"fullscreen", "cross_outline":
			return bool(v)
		"cross_mode":
			return "static" if String(v) == "static" else "adaptive"
		"cross_length":
			return clampi(int(v), 4, 24)
		"cross_thickness":
			return clampi(int(v), 1, 6)
		"cross_gap":
			return clampi(int(v), 0, 18)
		"cross_color":
			var s: String = String(v).trim_prefix("#")
			return s if Color.html_is_valid(s) else String(DEFAULT_SETTINGS["cross_color"])
	return DEFAULT_SETTINGS[key]

func set_setting(key: String, v: Variant, persist: bool = true) -> void:
	if not DEFAULT_SETTINGS.has(key):
		return
	settings[key] = _clean_setting(key, v)
	if persist:
		save_data()
	settings_changed.emit()

func get_setting(key: String) -> Variant:
	return settings[key]

func crosshair_color() -> Color:
	return Color.html(String(settings["cross_color"]))

func apply_window() -> void:
	var win: Window = get_window()
	if win != null:
		win.mode = Window.MODE_FULLSCREEN if bool(settings["fullscreen"]) else Window.MODE_WINDOWED

func save_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("progress", "soul_essence", soul_essence)
	cfg.set_value("progress", "runs_completed", runs_completed)
	cfg.set_value("progress", "equipped_utility", equipped_utility)
	cfg.set_value("progress", "equipped_weapon", equipped_weapon)
	cfg.set_value("progress", "equipped_skin", equipped_skin)
	cfg.set_value("progress", "lifetime_headshots", lifetime_headshots)
	cfg.set_value("progress", "best_run_time", best_run_time)
	cfg.set_value("progress", "best_combo", best_combo)
	for wid: String in Weapons.IDS:
		cfg.set_value("weapons", wid, bool(unlocked_weapons[wid]))
	for sid: String in Weapons.SKIN_IDS:
		cfg.set_value("skins", sid, bool(unlocked_skins[sid]))
	for aid: String in ABILITY_IDS:
		cfg.set_value("unlocks", aid, bool(unlocked[aid]))
	for id: String in UPGRADE_IDS:
		cfg.set_value("upgrades", id, int(ranks[id]))
	for k: String in DEFAULT_SETTINGS.keys():
		cfg.set_value("settings", k, settings[k])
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
	for wid: String in Weapons.IDS:
		if int((Weapons.DATA[wid] as Dictionary)["cost"]) > 0 and has_weapon(wid):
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

func _reset_loadout() -> void:
	for wid: String in Weapons.IDS:
		unlocked_weapons[wid] = int((Weapons.DATA[wid] as Dictionary)["cost"]) == 0
	for sid: String in Weapons.SKIN_IDS:
		unlocked_skins[sid] = sid == "standard"
	equipped_weapon = "street_compact"
	equipped_skin = "standard"
	lifetime_headshots = 0
	best_run_time = 0.0
	best_combo = 0

func has_weapon(id: String) -> bool:
	return bool(unlocked_weapons.get(id, false))

func weapon_cost(id: String) -> int:
	return int((Weapons.DATA[id] as Dictionary)["cost"])

func buy_weapon(id: String) -> bool:
	if has_weapon(id) or soul_essence < weapon_cost(id):
		return false
	soul_essence -= weapon_cost(id)
	unlocked_weapons[id] = true
	save_data()
	return true

func equip_weapon(id: String) -> void:
	if has_weapon(id):
		equipped_weapon = id
		save_data()

func has_skin(id: String) -> bool:
	return bool(unlocked_skins.get(id, false))

func equip_skin(id: String) -> void:
	if has_skin(id):
		equipped_skin = id
		save_data()

# "37 / 100 lifetime crits" style progress for a locked skin.
func skin_progress(id: String) -> String:
	var s: Dictionary = Weapons.SKINS[id]
	var amount: int = int(s["amount"])
	match String(s["kind"]):
		"headshots":
			return "%d / %d" % [mini(lifetime_headshots, amount), amount]
		"survive":
			return "best %d:%02d / %d:%02d" % [floori(best_run_time / 60.0), int(best_run_time) % 60, floori(amount / 60.0), amount % 60]
		"combo":
			return "best x%d / x%d" % [mini(best_combo, amount), amount]
	return ""

# End-of-run bookkeeping for skin unlocks. Returns the skin ids unlocked by THIS run.
func record_run(run_time: float, crits: int, combo: int) -> Array[String]:
	lifetime_headshots += maxi(0, crits)
	best_run_time = maxf(best_run_time, run_time)
	best_combo = maxi(best_combo, combo)
	var fresh: Array[String] = []
	for sid: String in Weapons.SKIN_IDS:
		if has_skin(sid):
			continue
		var s: Dictionary = Weapons.SKINS[sid]
		var amount: int = int(s["amount"])
		var ok: bool = false
		match String(s["kind"]):
			"headshots":
				ok = lifetime_headshots >= amount
			"survive":
				ok = best_run_time >= float(amount)
			"combo":
				ok = best_combo >= amount
		if ok:
			unlocked_skins[sid] = true
			fresh.append(sid)
	save_data()
	return fresh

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
	_reset_loadout()
	equipped_utility = ""
	for aid: String in ABILITY_IDS:
		unlocked[aid] = false
	runs_completed = 0
	for id: String in UPGRADE_IDS:
		ranks[id] = 0
	save_data()
