extends AssetPack
# Gameplay objects: player start, enemies, spawn points, encounters, interactive pickups.
# Everything reuses existing runtime classes (Rusher/Spitter/Brute, EnemySpawner, RunStats...).

const ENEMIES: String = "Enemies"
const SPAWNS: String = "Spawn Points"
const INTERACT: String = "Interactive Objects"
const GROUPS: String = "Groups"

func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	for kind: String in ["rusher", "spitter", "brute"]:
		out.append(def("enemy_" + kind, kind.capitalize(), ENEMIES, _b_enemy.bind(kind), "enemy")
			.num("hp_mult", "HP multiplier", 1.0, 0.1, 20.0, 0.1).num("speed_mult", "Speed multiplier", 1.0, 0.2, 3.0, 0.05)
			.num("damage_mult", "Damage multiplier", 1.0, 0.0, 10.0, 0.1).num("wake_radius", "Wake radius (0 = always hunting)", 0.0, 0.0, 80.0, 1.0))
	out.append(def("player_start", "Player Start", SPAWNS, _b_player_start, "player"))
	out.append(def("enemy_spawn_point", "Horde Spawn Point", SPAWNS, _b_spawn_point, "spawn"))
	out.append(def("encounter_spawner", "Encounter Spawner", SPAWNS, _b_encounter, "spawn")
		.choice("enemy_kind", "Enemy type", "rusher", ["rusher", "spitter", "brute", "mixed"]).whole("count", "Total enemies", 6, 1, 60)
		.whole("batch", "Per batch", 2, 1, 20).num("interval", "Batch interval (s)", 2.0, 0.2, 30.0, 0.1).num("scatter", "Scatter radius", 3.0, 0.0, 20.0, 0.5)
		.num("trigger_radius", "Trigger radius (0 = at start)", 0.0, 0.0, 80.0, 1.0).num("wake_radius", "Wake radius", 0.0, 0.0, 80.0, 1.0))
	out.append(def("health_pack", "Health Pack", INTERACT, _b_health, "interactive").num("amount", "Heals", 35.0, 5.0, 200.0, 5.0))
	out.append(def("soul_cache", "Soul Cache", INTERACT, _b_cache, "interactive").whole("orbs", "Orbs", 12, 1, 80))
	out.append(def("hazard_zone", "Hazard Zone", INTERACT, _b_hazard, "interactive").vec3("size", "Size", Vector3(4.0, 2.0, 4.0), 0.5, 60.0).num("dps", "Damage / second", 10.0, 1.0, 200.0, 1.0))
	out.append(def("group", "Group (empty)", GROUPS, _b_group, "group"))
	return out

func _marker(k: ObjectKit, mesh: Mesh, c: Color, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = k.flat(c, 0.6, 0.0, c, 1.0)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.add_child(mi)

func _b_enemy(k: ObjectKit, p: Dictionary, kind: String) -> void:
	var e: EnemyBase = EnemySpawner.create_enemy(kind)
	e.hp_mult = float(p["hp_mult"])
	e.speed_mult = float(p["speed_mult"])
	e.damage_mult = float(p["damage_mult"])
	e.wake_radius = float(p["wake_radius"])
	if k.for_editor:
		e.process_mode = Node.PROCESS_MODE_DISABLED     # frozen model: no AI, no physics
	k.add_child(e)

func _b_player_start(k: ObjectKit, _p: Dictionary) -> void:
	if not k.for_editor:
		return
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.8
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cap
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.9, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.position = Vector3(0.0, 0.9, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.add_child(mi)
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.3
	cone.height = 0.7
	_marker(k, cone, Color(0.2, 0.9, 1.0), Vector3(0.0, 1.0, -0.9), Vector3(-90.0, 0.0, 0.0))    # faces -Z = spawn direction

func _b_spawn_point(k: ObjectKit, _p: Dictionary) -> void:
	if k.for_editor:
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.35
		cone.height = 1.0
		_marker(k, cone, Color(1.0, 0.45, 0.2), Vector3(0.0, 0.5, 0.0), Vector3(180.0, 0.0, 0.0))
		return
	var m: Marker3D = Marker3D.new()
	m.position = Vector3(0.0, 0.1, 0.0)
	m.add_to_group("spawn_point")
	k.add_child(m)

func _b_encounter(k: ObjectKit, p: Dictionary) -> void:
	if k.for_editor:
		var ring: TorusMesh = TorusMesh.new()
		ring.inner_radius = maxf(float(p["scatter"]) - 0.06, 0.2)
		ring.outer_radius = maxf(float(p["scatter"]), 0.3)
		ring.rings = 24
		ring.ring_segments = 4
		_marker(k, ring, Color(1.0, 0.3, 0.3), Vector3(0.0, 0.1, 0.0))
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.35
		cone.height = 1.0
		_marker(k, cone, Color(1.0, 0.3, 0.3), Vector3(0.0, 0.5, 0.0), Vector3(180.0, 0.0, 0.0))
		return
	var s: EncounterSpawner = EncounterSpawner.new()
	s.kind = String(p["enemy_kind"])
	s.count = int(p["count"])
	s.batch = int(p["batch"])
	s.interval = float(p["interval"])
	s.scatter = float(p["scatter"])
	s.trigger_radius = float(p["trigger_radius"])
	s.wake_radius = float(p["wake_radius"])
	k.add_child(s)

func _b_health(k: ObjectKit, p: Dictionary) -> void:
	if k.for_editor:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.5, 0.5, 0.5)
		_marker(k, bm, Color(0.25, 0.85, 0.35), Vector3(0.0, 0.7, 0.0))
		return
	var h: HealthPack = HealthPack.new()
	h.amount = float(p["amount"])
	k.add_child(h)

func _b_cache(k: ObjectKit, p: Dictionary) -> void:
	if k.for_editor:
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.3
		sm.height = 0.6
		_marker(k, sm, Color(0.2, 0.95, 1.0), Vector3(0.0, 0.7, 0.0))
		return
	var c: SoulCache = SoulCache.new()
	c.orbs = int(p["orbs"])
	k.add_child(c)

func _b_hazard(k: ObjectKit, p: Dictionary) -> void:
	var size: Vector3 = (p["size"] as Vector3) * k.sc
	if k.for_editor:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = size
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = bm
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.15, 0.1, 0.3)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.position = Vector3(0.0, size.y * 0.5, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.add_child(mi)
		return
	var z: HazardZone = HazardZone.new()
	z.dps = float(p["dps"])
	z.size = size
	k.add_child(z)

func _b_group(k: ObjectKit, _p: Dictionary) -> void:
	if not k.for_editor:
		return
	for axis: Array in [[Vector3(0.6, 0.04, 0.04), Color(1, 0.3, 0.3)], [Vector3(0.04, 0.6, 0.04), Color(0.3, 1, 0.3)], [Vector3(0.04, 0.04, 0.6), Color(0.3, 0.4, 1)]]:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = axis[0] as Vector3
		_marker(k, bm, axis[1] as Color)
