class_name LevelSession
extends RefCounted
# State that must survive scene changes (editor <-> playtest <-> menus). Plain statics: no
# autoload needed, nothing here touches gameplay code.

static var level: LevelData = null          # level Main should build (null = Saburtalo Dvor)
static var level_path: String = ""
static var playtest: bool = false           # launched from the editor: no essence, return to editor

# Editor state kept across a playtest so unsaved work and undo history come back intact
static var editor_level: LevelData = null
static var editor_path: String = ""
static var editor_dirty: bool = false
static var editor_undo: Array[LevelData] = []
static var editor_redo: Array[LevelData] = []
static var editor_cam: Dictionary = {}

static func clear_play() -> void:
	level = null
	level_path = ""
	playtest = false

static func reset_editor() -> void:
	editor_level = null
	editor_path = ""
	editor_dirty = false
	editor_undo = []
	editor_redo = []
	editor_cam = {}

const LEVEL_DIR: String = "user://levels"

static func list_levels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute(LEVEL_DIR)
	for dir_path: String in [LEVEL_DIR, "res://levels"]:
		var d: DirAccess = DirAccess.open(dir_path)
		if d == null:
			continue
		for f: String in d.get_files():
			var fn: String = f.trim_suffix(".remap")
			if fn.ends_with(".tres") and not fn.begins_with("_"):
				out.append({"path": dir_path + "/" + fn, "name": fn.trim_suffix(".tres"), "builtin": dir_path.begins_with("res://")})
	return out

static func load_level(path: String) -> LevelData:
	if not ResourceLoader.exists(path):
		return null
	var r: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return r as LevelData

static func save_level(data: LevelData, path: String) -> int:
	DirAccess.make_dir_recursive_absolute(LEVEL_DIR)
	return ResourceSaver.save(data, path)

static func path_for_name(level_name: String) -> String:
	var clean: String = ""
	for ch: String in level_name.strip_edges().to_lower().split(""):
		clean += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-" else "_"
	if clean.is_empty():
		clean = "level"
	return LEVEL_DIR + "/" + clean + ".tres"
