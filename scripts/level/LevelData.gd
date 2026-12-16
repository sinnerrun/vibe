class_name LevelData
extends Resource
# A whole level: a flat, ordered list of LevelObjects (hierarchy via parent_uid) plus level
# settings. Saved/loaded as a native .tres. format_version lets later versions migrate old levels.

const FORMAT_VERSION: int = 1

@export var format_version: int = FORMAT_VERSION
@export var level_name: String = "Untitled Level"
@export var objects: Array[LevelObject] = []
@export var settings: Dictionary = {}
@export var next_uid: int = 1

static func default_settings() -> Dictionary:
	return {"environment": "twilight", "horde_director": true, "director_max_alive": 40}

# Fresh level: a ground slab, the player start and one enemy spawn point.
static func new_template() -> LevelData:
	var d: LevelData = LevelData.new()
	d.settings = default_settings()
	d.add_object("ground_slab", Vector3.ZERO, {"size": Vector3(60.0, 0.4, 60.0)})
	d.add_object("player_start", Vector3(0.0, 0.0, 12.0))
	d.add_object("enemy_spawn_point", Vector3(0.0, 0.0, -18.0))
	return d

func get_setting(key: String) -> Variant:
	var def: Dictionary = default_settings()
	return settings.get(key, def.get(key))

func add_object(asset_id: String, pos: Vector3, props: Dictionary = {}, parent_uid: int = 0) -> LevelObject:
	var o: LevelObject = LevelObject.new()
	o.uid = next_uid
	next_uid += 1
	o.asset_id = asset_id
	o.position = pos
	o.parent_uid = parent_uid
	o.props = props
	var def: AssetDef = AssetRegistry.get_def(asset_id)
	o.object_name = (def.label if def != null else asset_id) + " " + str(o.uid)
	objects.append(o)
	return o

func find(uid: int) -> LevelObject:
	for o: LevelObject in objects:
		if o.uid == uid:
			return o
	return null

func children_of(uid: int) -> Array[LevelObject]:
	var out: Array[LevelObject] = []
	for o: LevelObject in objects:
		if o.parent_uid == uid:
			out.append(o)
	return out

func descendants_of(uid: int) -> Array[LevelObject]:
	var out: Array[LevelObject] = []
	for c: LevelObject in children_of(uid):
		out.append(c)
		out.append_array(descendants_of(c.uid))
	return out

func is_descendant(uid: int, ancestor_uid: int) -> bool:
	var cur: LevelObject = find(uid)
	var guard: int = 0
	while cur != null and cur.parent_uid != 0 and guard < 1000:
		if cur.parent_uid == ancestor_uid:
			return true
		cur = find(cur.parent_uid)
		guard += 1
	return false

func remove_with_children(uid: int) -> void:
	var doomed: Array[LevelObject] = descendants_of(uid)
	var root: LevelObject = find(uid)
	if root != null:
		doomed.append(root)
	for o: LevelObject in doomed:
		objects.erase(o)

# Deep copy (undo snapshots, playtest handoff, duplicate).
func snapshot() -> LevelData:
	var d: LevelData = LevelData.new()
	d.format_version = format_version
	d.level_name = level_name
	d.settings = settings.duplicate(true)
	d.next_uid = next_uid
	for o: LevelObject in objects:
		d.objects.append(o.copy())
	return d
