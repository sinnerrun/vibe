class_name AssetBrowser
extends VBoxContainer
# Asset library: categories -> assets, with search. Picking an asset arms placement in the editor.
# Assets come from AssetRegistry (auto-discovered packs), so nothing here knows about any asset.

signal asset_chosen(asset_id: String)

var search: LineEdit
var tree: Tree
var _guard: bool = false

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var title: Label = Label.new()
	title.text = "ASSETS"
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = Color("E89B3C")
	add_child(title)
	search = LineEdit.new()
	search.placeholder_text = "Search assets..."
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t: String) -> void: refresh())
	add_child(search)
	tree = Tree.new()
	tree.hide_root = true
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.item_selected.connect(_on_selected)
	add_child(tree)
	var hint: Label = Label.new()
	hint.text = "Pick an asset, then click in the\nviewport to place it. Esc stops."
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(0.7, 0.7, 0.75)
	add_child(hint)
	refresh()

func refresh() -> void:
	_guard = true
	tree.clear()
	var root: TreeItem = tree.create_item()
	var q: String = search.text.strip_edges().to_lower()
	for cat: String in AssetRegistry.categories():
		var defs: Array[AssetDef] = []
		for a: AssetDef in AssetRegistry.in_category(cat):
			if q.is_empty() or a.label.to_lower().contains(q) or a.id.contains(q):
				defs.append(a)
		if defs.is_empty():
			continue
		var ci: TreeItem = tree.create_item(root)
		ci.set_text(0, "%s  (%d)" % [cat, defs.size()])
		ci.set_selectable(0, false)
		ci.set_custom_color(0, Color("E89B3C"))
		ci.collapsed = false
		for a: AssetDef in defs:
			var it: TreeItem = tree.create_item(ci)
			it.set_text(0, a.label)
			it.set_metadata(0, a.id)
			it.set_tooltip_text(0, a.id)
	_guard = false

func _on_selected() -> void:
	if _guard:
		return
	var it: TreeItem = tree.get_selected()
	if it != null and it.get_metadata(0) is String:
		asset_chosen.emit(String(it.get_metadata(0)))

func clear_selection() -> void:
	_guard = true
	tree.deselect_all()
	_guard = false
