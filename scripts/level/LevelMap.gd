class_name LevelMap
extends MapKit
# Builds a LevelData into the world. Used by Main for playing (for_editor = false) and by the
# level editor for editing (for_editor = true: markers visible, enemies frozen, no runtime nodes).

var level: LevelData
var for_editor: bool = false
var kits: Dictionary = {}            # uid -> ObjectKit

func build() -> void:
	build_objects()
	collect_runtime()

func build_objects() -> void:
	kits.clear()
	for o: LevelObject in level.objects:
		kits[o.uid] = LevelMap.make_kit(o, for_editor)
	for o: LevelObject in level.objects:
		var parent: Node = self
		if o.parent_uid != 0 and kits.has(o.parent_uid) and not level.is_descendant(o.parent_uid, o.uid):
			parent = kits[o.parent_uid] as Node
		parent.add_child(kits[o.uid] as Node)

# One object -> one ObjectKit (content only, children are attached by the caller).
static func make_kit(o: LevelObject, editor: bool) -> ObjectKit:
	var k: ObjectKit = ObjectKit.new()
	k.name = "obj_%d" % o.uid
	k.uid = o.uid
	k.asset_id = o.asset_id
	k.for_editor = editor
	k.sc = o.scale
	k.transform = o.make_transform()
	k.set_meta("uid", o.uid)
	var def: AssetDef = AssetRegistry.get_def(o.asset_id)
	if def == null:
		k.missing = true
		if editor:      # visible stand-in so a broken reference can be found and deleted
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(1.0, 1.0, 1.0)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = k.flat(Color(1.0, 0.0, 0.8), 0.6, 0.0, Color(1.0, 0.0, 0.8), 1.5)
			mi.position = Vector3(0.0, 0.5, 0.0)
			k.add_child(mi)
		return k
	var p: Dictionary = def.merged_props(o.props)
	k.collide = bool(p.get("collide", true))
	k.nav_on = bool(p.get("nav", true))
	def.builder.call(k, p)
	return k

# Needs the tree (global transforms): nav faces, player start and horde spawn points.
func collect_runtime() -> void:
	nav_faces = LevelMap.collect_nav_faces(self)
	spawn_points.clear()
	var have_start: bool = false
	for o: LevelObject in level.objects:
		var k: ObjectKit = kits.get(o.uid) as ObjectKit
		if k == null or k.missing or not k.is_inside_tree():
			continue
		if o.asset_id == "player_start" and not have_start:
			have_start = true
			player_spawn = k.global_position + Vector3(0.0, 0.1, 0.0)
			player_yaw = k.global_rotation.y
		elif o.asset_id == "enemy_spawn_point":
			spawn_points.append(k.global_position + Vector3(0.0, 0.1, 0.0))

# Every ObjectKit under `root`: its local nav faces moved to world space.
static func collect_nav_faces(root: Node) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if n is ObjectKit:
			var k: ObjectKit = n as ObjectKit
			if k.nav_faces.is_empty() or not k.is_inside_tree():
				continue
			var xf: Transform3D = k.global_transform
			for v: Vector3 in k.nav_faces:
				out.append(xf * v)
	return out
