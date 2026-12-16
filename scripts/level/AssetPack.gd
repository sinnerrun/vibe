class_name AssetPack
extends RefCounted
# Base class for asset packs. Drop a script extending AssetPack into res://scripts/level/packs/
# and override get_assets(): it is discovered automatically, no editor code changes needed.

func get_assets() -> Array[AssetDef]:
	return []

func def(id: String, label: String, category: String, builder: Callable, kind: String = "geometry") -> AssetDef:
	var a: AssetDef = AssetDef.new()
	a.id = id
	a.label = label
	a.category = category
	a.builder = builder
	a.kind = kind
	return a
