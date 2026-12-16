class_name RunStats
extends Node
# Per-run state. Lives as a child of Player (created in Player._ready) and is found via
# the "run_stats" group. Built fresh every run from base values + SaveManager meta ranks,
# so in-run upgrades never touch the save file.

signal hp_changed(current: float, max_value: float)
signal damage_taken(amount: float)
signal kills_changed(kills: int)
signal essence_changed(essence: int)
signal xp_changed(xp: float, needed: int)
signal level_changed(level: int)
signal levelup_pending
signal died

const BASE_MAX_HP: float = 100.0
const IFRAME_TIME: float = 0.4
const BASE_XP: float = 8.0
const FIRST_RUN_ESSENCE_FLOOR: int = 40

var max_hp: float = BASE_MAX_HP
var current_hp: float = BASE_MAX_HP
var damage_mult: float = 1.0
var armor_reduction: float = 0.0
var move_speed_mult: float = 1.0
var dash_cooldown_mult: float = 1.0
var utility_cooldown_mult: float = 1.0   # Utility Mastery card
var utility_range_mult: float = 1.0
var greed_mult: float = 1.0
var pickup_radius: float = 4.5
var xp_gain_mult: float = 1.0
var fire_rate_mult: float = 1.0
var vampiric_heal: float = 0.0
var airborne_crit_bonus: float = 0.0
var dash_reload: bool = false
var reload_mult: float = 1.0
var headshots: int = 0          # crit pulls this run
var best_combo: int = 0
var new_skins: Array[String] = []

var xp: float = 0.0
var pending_levelups: int = 0
var upgrade_ranks: Dictionary = {}

var level: int = 1
var kills: int = 0
var essence_earned: int = 0
var run_time: float = 0.0
var is_dead: bool = false

var _iframe_timer: float = 0.0
var _essence_acc: float = 0.0

func _ready() -> void:
	add_to_group("run_stats")
	apply_meta()
	current_hp = max_hp

func apply_meta() -> void:
	damage_mult = 1.0 + 0.06 * SaveManager.get_rank("damage")
	armor_reduction = minf(0.60, 0.05 * SaveManager.get_rank("armor"))
	max_hp = BASE_MAX_HP + 15.0 * SaveManager.get_rank("max_hp")
	move_speed_mult = 1.0 + 0.04 * SaveManager.get_rank("mobility")
	dash_cooldown_mult = 1.0 - 0.06 * SaveManager.get_rank("mobility")
	greed_mult = 1.0 + 0.10 * SaveManager.get_rank("greed")

func _process(delta: float) -> void:
	if is_dead:
		return
	run_time += delta
	_iframe_timer = maxf(0.0, _iframe_timer - delta)

func take_damage(amount: float) -> void:
	if is_dead or _iframe_timer > 0.0:
		return
	var final_dmg: float = amount * (1.0 - armor_reduction)
	current_hp = maxf(0.0, current_hp - final_dmg)
	_iframe_timer = IFRAME_TIME
	damage_taken.emit(final_dmg)
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		_die()

func heal(amount: float) -> void:
	if is_dead:
		return
	current_hp = minf(max_hp, current_hp + amount)
	hp_changed.emit(current_hp, max_hp)

# Essence is banked in float so +10% greed still pays off on single-orb pickups.
func add_essence(base_amount: float) -> void:
	_essence_acc += base_amount * greed_mult
	essence_earned = int(_essence_acc)
	essence_changed.emit(essence_earned)

# Called by the Pistol once per crit pull (tracks skin-unlock progress).
func register_crit(combo: int) -> void:
	headshots += 1
	best_combo = maxi(best_combo, combo)

func register_kill() -> void:
	if is_dead:
		return
	kills += 1
	kills_changed.emit(kills)

# Called (via group) by EnemyBase.die(). Vampiric CQC heals on kills within 6 m.
func on_enemy_killed(pos: Vector3) -> void:
	register_kill()
	if vampiric_heal > 0.0:
		var player: Node3D = get_parent() as Node3D
		if player != null and player.global_position.distance_to(pos) <= 6.0:
			heal(vampiric_heal)

# SoulOrb pickup: XP toward the next level + run essence (greed-scaled).
func collect_orb(value: float) -> void:
	if is_dead:
		return
	add_xp(value)
	add_essence(value)

func xp_needed() -> int:
	return roundi(BASE_XP * pow(1.25, float(level)))

func add_xp(amount: float) -> void:
	if is_dead:
		return
	xp += amount * xp_gain_mult
	var leveled: bool = false
	while xp >= float(xp_needed()):
		xp -= float(xp_needed())
		level += 1
		pending_levelups += 1
		leveled = true
	xp_changed.emit(xp, xp_needed())
	if leveled:
		level_changed.emit(level)
		levelup_pending.emit()

func get_upgrade_rank(id: String) -> int:
	return int(upgrade_ranks.get(id, 0))

func take_upgrade(id: String) -> void:
	upgrade_ranks[id] = get_upgrade_rank(id) + 1
	UpgradePool.apply(id, self)

# Used by cursed cards: changes max HP and keeps current HP inside it.
func set_max_hp(new_max: float) -> void:
	max_hp = maxf(1.0, new_max)
	current_hp = minf(current_hp, max_hp)
	hp_changed.emit(current_hp, max_hp)

# Leaving a run from the pause menu banks what was earned, like dying does (no death screen).
func abandon() -> void:
	if is_dead:
		return
	is_dead = true
	if LevelSession.playtest:
		return
	SaveManager.finish_run(essence_earned)
	new_skins = SaveManager.record_run(run_time, headshots, best_combo)

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	# First-ever run guarantees enough essence for an immediate unlock.
	if SaveManager.is_first_run():
		essence_earned = maxi(essence_earned, FIRST_RUN_ESSENCE_FLOOR)
	if not LevelSession.playtest:       # editor playtests never bank essence or unlock skins
		SaveManager.finish_run(essence_earned)
		new_skins = SaveManager.record_run(run_time, headshots, best_combo)
	died.emit()
