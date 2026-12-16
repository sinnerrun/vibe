class_name AssetRegistry
extends RefCounted
# Discovers every AssetPack in res://scripts/level/packs/ and indexes the assets by id.

const PACK_DIR: String = "res://scripts/level/packs"
const CATEGORY_ORDER: Array[String] = [
	"Environment Geometry", "Buildings & Architecture", "Props & Decorations", "Furniture & Interior",
	"Lighting & Environment", "Enemies", "Interactive Objects", "Spawn Points", "Groups"]

static var _defs: Dictionary = {}
static var _loaded: bool = false
static var _packs: Array[AssetPack] = []     # builders are methods on these: they must stay alive

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var dir: DirAccess = DirAccess.open(PACK_DIR)
	if dir == null:
		push_error("AssetRegistry: cannot open " + PACK_DIR)
		return
	var seen: Dictionary = {}
	for f: String in dir.get_files():
		var fn: String = f.trim_suffix(".remap").trim_suffix(".uid")
		if fn.ends_with(".gdc"):
			fn = fn.trim_suffix(".gdc") + ".gd"
		if not fn.ends_with(".gd") or seen.has(fn):
			continue
		seen[fn] = true
		var script: GDScript = load(PACK_DIR + "/" + fn) as GDScript
		if script == null:
			continue
		var pack: AssetPack = script.new() as AssetPack
		if pack == null:
			continue
		_packs.append(pack)
		for a: AssetDef in pack.get_assets():
			_defs[a.id] = a

static func get_def(id: String) -> AssetDef:
	ensure_loaded()
	return _defs.get(id) as AssetDef

static func all() -> Array[AssetDef]:
	ensure_loaded()
	var out: Array[AssetDef] = []
	for k: Variant in _defs.keys():
		out.append(_defs[k] as AssetDef)
	return out

static func categories() -> Array[String]:
	ensure_loaded()
	var cats: Array[String] = []
	for c: String in CATEGORY_ORDER:
		cats.append(c)
	for a: AssetDef in all():
		if not cats.has(a.category):
			cats.append(a.category)
	return cats

static func in_category(cat: String) -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	for a: AssetDef in all():
		if a.category == cat:
			out.append(a)
	out.sort_custom(func(x: AssetDef, y: AssetDef) -> bool: return x.label < y.label)
	return out
