class_name AssetDef
extends RefCounted
# One placeable asset: id, label, category, an editable-property schema and a builder
# `func(kit: ObjectKit, props: Dictionary) -> void` that creates its nodes. The SAME builder
# runs in the editor and in the game, so what you place is what you play.

var id: String = ""
var label: String = ""
var category: String = ""
var kind: String = "geometry"      # geometry / prop / light / enemy / spawn / player / interactive / group
var builder: Callable
var schema: Array[Dictionary] = []

func prop(key: String, label_text: String, type: String, default_value: Variant, extra: Dictionary = {}) -> AssetDef:
	var d: Dictionary = {"key": key, "label": label_text, "type": type, "default": default_value}
	d.merge(extra)
	schema.append(d)
	return self

func num(key: String, label_text: String, default_value: float, lo: float, hi: float, step: float = 0.1) -> AssetDef:
	return prop(key, label_text, "float", default_value, {"min": lo, "max": hi, "step": step})

func whole(key: String, label_text: String, default_value: int, lo: int, hi: int) -> AssetDef:
	return prop(key, label_text, "int", default_value, {"min": lo, "max": hi, "step": 1})

func toggle(key: String, label_text: String, default_value: bool) -> AssetDef:
	return prop(key, label_text, "bool", default_value)

func choice(key: String, label_text: String, default_value: String, options: Array) -> AssetDef:
	return prop(key, label_text, "enum", default_value, {"options": options})

func color(key: String, label_text: String, default_value: Color) -> AssetDef:
	return prop(key, label_text, "color", default_value)

func vec3(key: String, label_text: String, default_value: Vector3, lo: float = 0.05, hi: float = 500.0) -> AssetDef:
	return prop(key, label_text, "vec3", default_value, {"min": lo, "max": hi, "step": 0.05})

# Adds the two standard collision / navigation switches.
func collision() -> AssetDef:
	toggle("collide", "Collision", true)
	return toggle("nav", "Affects navigation", true)

func default_props() -> Dictionary:
	var d: Dictionary = {}
	for s: Dictionary in schema:
		d[String(s["key"])] = s["default"]
	return d

# Stored props over schema defaults (older levels keep working when an asset gains a property).
func merged_props(stored: Dictionary) -> Dictionary:
	var d: Dictionary = default_props()
	for k: Variant in stored.keys():
		d[k] = stored[k]
	return d
