class_name HierarchyPanel
extends VBoxContainer
# Every placed object as a tree (nesting = groups / parenting). Click to select (Ctrl/Shift for
# several), double-click to focus the camera, drag an item onto another to parent it.

signal selection_changed(uids: Array)
signal reparent_requested(uids: Array, parent_uid: int)
signal focus_requested(uid: int)

var tree: Tree
var count_label: Label
var _items: Dictionary = {}
var _guard: bool = false

func _ready() -> void:
	add_theme_constant_override("separation", 4)
	var title: Label = Label.new()
	title.text = "HIERARCHY"
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = Color("E89B3C")
	add_child(title)
	tree = Tree.new()
	tree.hide_root = true
	tree.select_mode = Tree.SELECT_MULTI
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.drop_mode_flags = Tree.DROP_MODE_ON_ITEM
	tree.multi_selected.connect(_on_multi)
	tree.item_activated.connect(_on_activated)
	tree.set_drag_forwarding(_get_drag, _can_drop, _drop)
	add_child(tree)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 12)
	count_label.modulate = Color(0.7, 0.7, 0.75)
	add_child(count_label)

func refresh(level: LevelData, selection: Array) -> void:
	_guard = true
	tree.clear()
	_items.clear()
	var root: TreeItem = tree.create_item()
	var uids: Dictionary = {}
	for o: LevelObject in level.objects:
		uids[o.uid] = true
	for o: LevelObject in level.objects:
		if o.parent_uid == 0 or not uids.has(o.parent_uid):
			add_branch(level, root, o)
	for u: Variant in selection:
		if _items.has(u):
			(_items[u] as TreeItem).select(0)
	count_label.text = "%d objects" % level.objects.size()
	_guard = false

func add_branch(level: LevelData, parent: TreeItem, o: LevelObject) -> void:
	var it: TreeItem = tree.create_item(parent)
	var def: AssetDef = AssetRegistry.get_def(o.asset_id)
	it.set_text(0, o.object_name + ("" if def != null else "  [MISSING ASSET]"))
	it.set_metadata(0, o.uid)
	_items[o.uid] = it
	if def == null:
		it.set_custom_color(0, Color(1.0, 0.2, 0.7))
	else:
		match def.kind:
			"enemy", "spawn":
				it.set_custom_color(0, Color(1.0, 0.5, 0.4))
			"player":
				it.set_custom_color(0, Color(0.3, 0.9, 1.0))
			"light":
				it.set_custom_color(0, Color(1.0, 0.85, 0.4))
			"interactive":
				it.set_custom_color(0, Color(0.5, 1.0, 0.6))
			"group":
				it.set_custom_color(0, Color(0.75, 0.75, 0.8))
	for c: LevelObject in level.children_of(o.uid):
		if not level.is_descendant(o.uid, c.uid):
			add_branch(level, it, c)

func selected_uids() -> Array:
	var out: Array = []
	var it: TreeItem = tree.get_next_selected(null)
	while it != null:
		out.append(int(it.get_metadata(0)))
		it = tree.get_next_selected(it)
	return out

func _on_multi(_item: TreeItem, _col: int, _sel: bool) -> void:
	if not _guard:
		selection_changed.emit(selected_uids())

func _on_activated() -> void:
	var it: TreeItem = tree.get_selected()
	if it != null:
		focus_requested.emit(int(it.get_metadata(0)))

func _get_drag(_at: Vector2) -> Variant:
	var uids: Array = selected_uids()
	if uids.is_empty():
		return null
	var l: Label = Label.new()
	l.text = "%d object(s)" % uids.size()
	tree.set_drag_preview(l)
	return {"hier_uids": uids}

func _can_drop(at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or not (data as Dictionary).has("hier_uids"):
		return false
	var it: TreeItem = tree.get_item_at_position(at)
	if it != null and ((data as Dictionary)["hier_uids"] as Array).has(int(it.get_metadata(0))):
		return false
	return true

func _drop(at: Vector2, data: Variant) -> void:
	var it: TreeItem = tree.get_item_at_position(at)
	var target: int = 0 if it == null else int(it.get_metadata(0))
	reparent_requested.emit((data as Dictionary)["hier_uids"] as Array, target)
