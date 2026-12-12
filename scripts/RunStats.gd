class_name RunStats
extends Node
# Per-run state. Lives as a child of Player (created in Player._ready) and is found via
# the "run_stats" group. Built fresh every run from base values + SaveManager meta ranks,
# so in-run upgrades never touch the save file.

signal hp_changed(current: float, max_value: float)
signal damage_taken(amount: float)
signal kills_changed(kills: int)
signal essence_changed(essence: int)
signal died

const BASE_MAX_HP: float = 100.0
const IFRAME_TIME: float = 0.4

var max_hp: float = BASE_MAX_HP
var current_hp: float = BASE_MAX_HP
var damage_mult: float = 1.0
var armor_reduction: float = 0.0
var move_speed_mult: float = 1.0
var dash_cooldown_mult: float = 1.0
var greed_mult: float = 1.0
var pickup_radius: float = 4.5
var xp_gain_mult: float = 1.0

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

# TEMPORARY reward until SoulOrbs exist (milestone 3): TargetDummy calls this on death.
func register_kill(essence_reward: float = 2.0) -> void:
	if is_dead:
		return
	kills += 1
	kills_changed.emit(kills)
	add_essence(essence_reward)

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	SaveManager.add_essence(essence_earned)
	died.emit()
