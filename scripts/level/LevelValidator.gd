class_name LevelValidator
extends RefCounted
# Level checks. Returns [{level: "error"|"warning", msg: String, uids: Array}]. Errors block a
# playtest; warnings do not. Uses the level data plus the BUILT map (physics + nav faces), so it
# needs the map to be in the tree and one physics frame old.

const PLAYER_R: float = 0.38

static func issue(sev: String, msg: String, uids: Array = []) -> Dictionary:
	return {"level": sev, "msg": msg, "uids": uids}

static func validate(level: LevelData, map: LevelMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_uid: Dictionary = {}
	for o: LevelObject in level.objects:
		by_uid[o.uid] = o

	# --- references and structure ---
	for o: LevelObject in level.objects:
		var def: AssetDef = AssetRegistry.get_def(o.asset_id)
		if def == null:
			out.append(issue("error", "'%s' uses the missing asset '%s' (delete it or restore the asset pack)." % [o.object_name, o.asset_id], [o.uid]))
		if o.parent_uid != 0 and not by_uid.has(o.parent_uid):
			out.append(issue("error", "'%s' has a parent that no longer exists." % o.object_name, [o.uid]))
		elif o.parent_uid != 0 and level.is_descendant(o.parent_uid, o.uid):
			out.append(issue("error", "'%s' is part of a parenting loop." % o.object_name, [o.uid]))
		if o.scale.x <= 0.0 or o.scale.y <= 0.0 or o.scale.z <= 0.0:
			out.append(issue("error", "'%s' has a zero or negative scale." % o.object_name, [o.uid]))
		if o.position.length() > 2000.0:
			out.append(issue("warning", "'%s' is more than 2 km from the origin." % o.object_name, [o.uid]))
		if def != null:
			for s: Dictionary in def.schema:
				var t: String = String(s["type"])
				if t == "float" or t == "int":
					var v: float = float(def.merged_props(o.props)[String(s["key"])])
					if v < float(s["min"]) - 0.0001 or v > float(s["max"]) + 0.0001:
						out.append(issue("warning", "'%s': %s is out of range (%s)." % [o.object_name, String(s["label"]), str(v)], [o.uid]))

	# --- required components ---
	var starts: Array[LevelObject] = []
	var spawns: int = 0
	var enemies: Array[LevelObject] = []
	for o: LevelObject in level.objects:
		if o.asset_id == "player_start":
			starts.append(o)
		elif o.asset_id == "enemy_spawn_point":
			spawns += 1
		elif o.asset_id.begins_with("enemy_") and o.asset_id != "enemy_spawn_point":
			enemies.append(o)
	if starts.is_empty():
		out.append(issue("error", "The level has no Player Start. Place one from Spawn Points."))
	elif starts.size() > 1:
		out.append(issue("warning", "There are %d Player Starts; only the first one is used." % starts.size(), [starts[1].uid]))
	if bool(level.get_setting("horde_director")) and spawns == 0:
		var encounters: int = 0
		for o: LevelObject in level.objects:
			if o.asset_id == "encounter_spawner":
				encounters += 1
		if enemies.is_empty() and encounters == 0:
			out.append(issue("error", "The horde director is on but there are no Horde Spawn Points, enemies or encounters. Add some or turn the director off."))
		else:
			out.append(issue("warning", "The horde director is on but there are no Horde Spawn Points, so no endless waves will appear."))

	# --- enemy configuration ---
	for o: LevelObject in enemies:
		var p: Dictionary = AssetRegistry.get_def(o.asset_id).merged_props(o.props) if AssetRegistry.get_def(o.asset_id) != null else {}
		if float(p.get("hp_mult", 1.0)) <= 0.0 or float(p.get("speed_mult", 1.0)) <= 0.0:
			out.append(issue("error", "'%s' has a zero HP or speed multiplier." % o.object_name, [o.uid]))
		if float(p.get("damage_mult", 1.0)) < 0.0 or float(p.get("wake_radius", 0.0)) < 0.0:
			out.append(issue("error", "'%s' has a negative damage multiplier or wake radius." % o.object_name, [o.uid]))
	for o: LevelObject in level.objects:
		if o.asset_id == "encounter_spawner":
			var p2: Dictionary = o.props
			if int(p2.get("count", 6)) < 1 or int(p2.get("batch", 2)) < 1 or float(p2.get("interval", 2.0)) <= 0.0:
				out.append(issue("error", "Encounter '%s' needs count, batch and interval above zero." % o.object_name, [o.uid]))
			if not ["rusher", "spitter", "brute", "mixed"].has(String(p2.get("enemy_kind", "rusher"))):
				out.append(issue("error", "Encounter '%s' has an unknown enemy type." % o.object_name, [o.uid]))

	if map == null or not map.is_inside_tree():
		return out

	# --- collision problems around the player start ---
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	for o: LevelObject in starts.slice(0, 1):
		var k: ObjectKit = map.kits.get(o.uid) as ObjectKit
		if k == null:
			continue
		var pos: Vector3 = k.global_position
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 1.0, 0.0), pos + Vector3(0.0, -4.0, 0.0), 1)
		if space.intersect_ray(ray).is_empty():
			out.append(issue("error", "Nothing solid under the Player Start: the player would fall. Put ground under it.", [o.uid]))
		if overlaps_solid(space, pos):
			out.append(issue("error", "The Player Start is inside solid geometry.", [o.uid]))
	for o: LevelObject in enemies:
		var ke: ObjectKit = map.kits.get(o.uid) as ObjectKit
		if ke != null and overlaps_solid(space, ke.global_position):
			out.append(issue("warning", "'%s' is inside solid geometry." % o.object_name, [o.uid]))

	# --- navigation: bake the same navmesh the game bakes, then query it ---
	var faces: PackedVector3Array = LevelMap.collect_nav_faces(map)
	if faces.is_empty():
		if not enemies.is_empty() or spawns > 0:
			out.append(issue("warning", "There is no walkable geometry for enemies to navigate."))
		return out
	var nav: NavigationMesh = NavigationMesh.new()
	nav.agent_radius = 0.5
	nav.agent_height = 1.0
	nav.agent_max_climb = 0.25
	nav.agent_max_slope = 45.0
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	src.add_faces(faces, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nav, src)
	if nav.get_polygon_count() == 0:
		out.append(issue("warning", "The geometry produces an empty navmesh: enemies cannot path anywhere."))
		return out
	# Synchronous reachability on the baked polygons: polygons that share an edge are one walkable
	# region. (The NavigationServer syncs asynchronously, so it cannot answer right after a bake.)
	var comps: Array[int] = nav_components(nav)
	var goal_comp: int = -1
	if not starts.is_empty():
		var ks: ObjectKit = map.kits.get(starts[0].uid) as ObjectKit
		if ks != null:
			goal_comp = locate(nav, comps, ks.global_position)
			if goal_comp < 0:
				out.append(issue("warning", "The Player Start is not on navigable ground (enemies cannot path to it).", [starts[0].uid]))
	for o: LevelObject in level.objects:
		if not (o.asset_id == "enemy_spawn_point" or o.asset_id == "encounter_spawner" or enemies.has(o)):
			continue
		var kk: ObjectKit = map.kits.get(o.uid) as ObjectKit
		if kk == null:
			continue
		var c: int = locate(nav, comps, kk.global_position)
		if c < 0:
			out.append(issue("warning", "'%s' is not on navigable ground." % o.object_name, [o.uid]))
		elif goal_comp >= 0 and c != goal_comp:
			out.append(issue("warning", "'%s' cannot reach the Player Start (blocked by walls or a gap)." % o.object_name, [o.uid]))
	return out

static func find_root(parent: Array[int], x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x

# Region id per polygon (union-find over shared edges).
static func nav_components(nav: NavigationMesh) -> Array[int]:
	var n: int = nav.get_polygon_count()
	var parent: Array[int] = []
	for i in n:
		parent.append(i)
	var edge_owner: Dictionary = {}
	for i in n:
		var poly: PackedInt32Array = nav.get_polygon(i)
		for j in poly.size():
			var a: int = poly[j]
			var b: int = poly[(j + 1) % poly.size()]
			var key: int = mini(a, b) * 1000003 + maxi(a, b)
			if edge_owner.has(key):
				var ra: int = find_root(parent, i)
				var rb: int = find_root(parent, int(edge_owner[key]))
				if ra != rb:
					parent[ra] = rb
			else:
				edge_owner[key] = i
	var comps: Array[int] = []
	for i in n:
		comps.append(find_root(parent, i))
	return comps

# Region the point stands in (or touches within 1.5 m), -1 if none.
static func locate(nav: NavigationMesh, comps: Array[int], p: Vector3) -> int:
	var verts: PackedVector3Array = nav.get_vertices()
	var q: Vector2 = Vector2(p.x, p.z)
	var best: int = -1
	var best_d: float = 1.5
	for i in nav.get_polygon_count():
		var poly: PackedInt32Array = nav.get_polygon(i)
		var pts: PackedVector2Array = PackedVector2Array()
		var avg_y: float = 0.0
		for idx: int in poly:
			var v: Vector3 = verts[idx]
			pts.append(Vector2(v.x, v.z))
			avg_y += v.y
		avg_y /= float(poly.size())
		if absf(avg_y - (p.y + 0.5)) > 1.6:
			continue
		if Geometry2D.is_point_in_polygon(q, pts):
			return comps[i]
		for j in pts.size():
			var d: float = q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[j], pts[(j + 1) % pts.size()]))
			if d < best_d:
				best_d = d
				best = comps[i]
	return best

static func overlaps_solid(space: PhysicsDirectSpaceState3D, pos: Vector3) -> bool:
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = PLAYER_R
	cap.height = 1.7
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 1.05, 0.0))
	return not space.intersect_shape(q, 1).is_empty()

static func count(issues: Array[Dictionary], sev: String) -> int:
	var n: int = 0
	for i: Dictionary in issues:
		if String(i["level"]) == sev:
			n += 1
	return n
