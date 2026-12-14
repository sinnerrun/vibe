class_name Map1
extends MapKit
# Map 1: "Saburtalo Dvor" - a post-Soviet Tbilisi residential courtyard at deep twilight.
# World axes: -Z is north (player spawns in the south stem facing north), +X is east.
# Playable area is 60 x 60 m (x, z in -30..30). Everything is built procedurally from
# MapKit primitives; Main bakes the navmeshes from nav_faces.
#
#            N (-Z)
#   trench  island  gate/van   [ apartment
#  \  left /\  wedge /  right ]  block, wing A,
#   \ fork/  \      /          ] arki spawn tunnels
#    \   /    shed  (Y fork)   ]
# W   \ /     stem road        ]
# belt  |  |  parked cars      [ wing B
# trees garages + slab fence (S)

const HALF: float = 30.0
const CURB_H: float = 0.14
const BLOCK_H: float = 14.0
const AMBER: Color = Color("E89B3C")
const PLAYER_SPAWN: Vector3 = Vector3(0.0, 0.1, 17.0)

var spawn_points: Array[Vector3] = []
var lamp_lights: Array[OmniLight3D] = []
var lamp_base: Array[float] = []
var lamp_seed: Array[float] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _t: float = 0.0

var m_asphalt: StandardMaterial3D
var m_concrete: StandardMaterial3D
var m_plaster: StandardMaterial3D
var m_brick: StandardMaterial3D
var m_iron: StandardMaterial3D
var m_forest: StandardMaterial3D
var m_steel: StandardMaterial3D
var m_rust: StandardMaterial3D
var m_glass: StandardMaterial3D
var m_bark: StandardMaterial3D
var m_cable: StandardMaterial3D
var m_yellow: StandardMaterial3D

func build() -> void:
	rng.seed = 90210
	m_asphalt = pbr("asphalt_02", 2.5, 0.36)        # damp evening asphalt (map x 0.36 roughness)
	m_concrete = pbr("brushed_concrete_04", 2.5)
	m_plaster = pbr("yellow_plaster", 3.5)
	m_brick = pbr("red_brick_floor", 1.6)
	m_iron = pbr("rusty_corrugated_iron", 1.5)
	m_forest = pbr("forest_ground_06", 3.0)
	m_steel = flat(Color(0.13, 0.14, 0.16), 0.55, 0.6)
	m_rust = flat(Color("4A2E25"), 0.8, 0.4)
	m_glass = flat(Color(0.035, 0.045, 0.065), 0.15, 0.3)
	m_bark = flat(Color(0.16, 0.12, 0.09), 0.95)
	m_cable = flat(Color(0.03, 0.03, 0.035), 0.6)
	m_yellow = flat(Color("D9A420"), 0.5, 0.2)
	build_spawns()
	build_ground()
	build_shed()
	build_block()
	build_south()
	build_west()
	build_north()
	build_props()
	build_cables()
	build_skyline()

func _process(delta: float) -> void:
	_t += delta
	for i in lamp_lights.size():
		var k: float = 0.95 + 0.035 * sin(_t * 1.3 + lamp_seed[i]) + 0.02 * sin(_t * 3.7 + lamp_seed[i] * 2.1)
		lamp_lights[i].light_energy = lamp_base[i] * k

# ---------- spawns ----------

func build_spawns() -> void:
	# Two arki tunnels in the apartment block, plus points just inside each boundary.
	var pts: Array[Vector3] = [
		Vector3(21.5, 0.1, -10.0), Vector3(21.5, 0.1, 6.0),
		Vector3(-7.5, 0.1, -24.0), Vector3(13.0, 0.1, -24.0), Vector3(2.0, 0.25, -26.5),
		Vector3(-26.0, 0.1, -14.0), Vector3(-26.0, 0.1, 8.0)]
	for p: Vector3 in pts:
		var m: Marker3D = Marker3D.new()
		m.position = p
		m.add_to_group("spawn_point")
		add_child(m)
		spawn_points.append(p)

# ---------- ground: asphalt base, soil belt, raised kerbed pavements ----------

func build_ground() -> void:
	add_box(Vector3(0.0, -0.5, 0.0), Vector3(60.0, 1.0, 60.0), m_asphalt)
	# Outside the playable area: more road and horizon, visual only
	add_box(Vector3(0.0, -0.55, 0.0), Vector3(320.0, 1.0, 320.0), m_asphalt, Vector3.ZERO, false, false, false)
	# West soil and leaf strip (2 cm above the asphalt: a kerb-free soft edge)
	add_box(Vector3(-21.25, -0.48, 0.0), Vector3(17.5, 1.0, 60.0), m_forest)

	# West pavement along the stem and the left fork
	var west: PackedVector2Array = PackedVector2Array([
		Vector2(-12.5, -30.0), Vector2(-12.08, -30.0), Vector2(-7.08, -3.0),
		Vector2(-6.0, 3.0), Vector2(-6.0, 30.0), Vector2(-12.5, 30.0)])
	add_poly_slab(west, CURB_H, 0.6, m_concrete)
	add_chamfer(Vector2(-12.08, -30.0), Vector2(-7.08, -3.0), Vector2(-11.5, -20.0), CURB_H, 0.34, m_concrete)
	add_chamfer(Vector2(-7.08, -3.0), Vector2(-6.0, 3.0), Vector2(-9.0, 0.0), CURB_H, 0.34, m_concrete)
	add_chamfer(Vector2(-6.0, 3.0), Vector2(-6.0, 30.0), Vector2(-9.0, 15.0), CURB_H, 0.34, m_concrete)
	add_chamfer(Vector2(-12.5, -30.0), Vector2(-12.5, 30.0), Vector2(-10.0, 0.0), CURB_H, 0.34, m_concrete)

	# East yard in front of the apartment block
	var east: PackedVector2Array = PackedVector2Array([
		Vector2(19.0, -30.0), Vector2(17.3, -30.0), Vector2(7.3, -3.0),
		Vector2(6.0, 3.0), Vector2(6.0, 22.0), Vector2(19.0, 22.0)])
	add_poly_slab(east, CURB_H, 0.6, m_concrete)
	add_chamfer(Vector2(17.3, -30.0), Vector2(7.3, -3.0), Vector2(16.0, -20.0), CURB_H, 0.34, m_concrete)
	add_chamfer(Vector2(7.3, -3.0), Vector2(6.0, 3.0), Vector2(10.0, 0.0), CURB_H, 0.34, m_concrete)
	add_chamfer(Vector2(6.0, 3.0), Vector2(6.0, 22.0), Vector2(10.0, 10.0), CURB_H, 0.34, m_concrete)

	# Island wedge between the two forks
	var island: PackedVector2Array = PackedVector2Array([
		Vector2(0.6, -10.9), Vector2(7.7, -30.0), Vector2(-2.9, -30.0)])
	add_poly_slab(island, CURB_H, 0.6, m_concrete)
	add_chamfer(Vector2(0.6, -10.9), Vector2(7.7, -30.0), Vector2(2.0, -25.0), CURB_H, 0.34, m_concrete)
	add_chamfer(Vector2(-2.9, -30.0), Vector2(0.6, -10.9), Vector2(2.0, -25.0), CURB_H, 0.34, m_concrete)

	# Wet-look puddles and manholes (visual only)
	var puddle_mat: StandardMaterial3D = flat(Color(0.11, 0.125, 0.16), 0.05, 0.0)
	var puddle_mesh: CylinderMesh = CylinderMesh.new()
	puddle_mesh.top_radius = 1.0
	puddle_mesh.bottom_radius = 1.0
	puddle_mesh.height = 0.01
	puddle_mesh.radial_segments = 18
	puddle_mesh.rings = 1
	var puddles: Array = [
		[Vector3(-1.5, 0.006, 13.0), Vector2(1.5, 0.8)], [Vector3(2.0, 0.006, 6.0), Vector2(0.9, 1.3)],
		[Vector3(-2.0, 0.006, -12.5), Vector2(1.4, 0.7)], [Vector3(5.5, 0.006, -17.0), Vector2(1.0, 1.6)],
		[Vector3(-6.5, 0.006, -17.0), Vector2(1.1, 1.3)], [Vector3(1.0, 0.006, 24.0), Vector2(1.7, 0.9)],
		[Vector3(12.0, 0.146, 3.0), Vector2(1.3, 0.9)], [Vector3(-9.0, 0.146, 12.0), Vector2(1.0, 0.8)]]
	for p: Array in puddles:
		var sz: Vector2 = p[1] as Vector2
		var pm: MeshInstance3D = MeshInstance3D.new()
		pm.mesh = puddle_mesh
		pm.material_override = puddle_mat
		pm.position = p[0] as Vector3
		pm.scale = Vector3(sz.x, 1.0, sz.y)
		pm.rotation.y = rng.randf() * PI
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pm)
	var cover: CylinderMesh = CylinderMesh.new()
	cover.top_radius = 0.38
	cover.bottom_radius = 0.38
	cover.height = 0.02
	cover.radial_segments = 14
	for mp: Vector3 in [Vector3(-1.0, 0.012, 11.0), Vector3(2.5, 0.012, -9.0), Vector3(-3.0, 0.012, 24.0)]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = cover
		mi.material_override = m_steel
		mi.position = mp
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------- centerpiece: wire-cage lockup shed + loading ramp + heating-pipe rack ----------

func build_shed() -> void:
	var cz: float = -2.0
	# Red brick lower wall (1.1 m) and corrugated iron roof (top at 2.2 m)
	add_box(Vector3(0.0, 0.55, cz), Vector3(6.5, 1.1, 4.5), m_brick)
	add_box(Vector3(0.0, 2.15, cz), Vector3(6.5, 0.1, 4.5), m_iron)
	add_box(Vector3(0.0, 1.14, cz), Vector3(6.6, 0.08, 4.6), m_rust, Vector3.ZERO, false, false)   # sill rail
	add_box(Vector3(0.0, 2.06, cz), Vector3(6.6, 0.08, 4.6), m_rust, Vector3.ZERO, false, false)   # top rail
	# Open wire cage between 1.1 and 2.1 m: individually collidable bars, so you see (and shoot)
	# through the gaps but nothing fits between them
	var bars: Array[Transform3D] = []
	var x: float = -3.2
	while x <= 3.21:
		bars.append(Transform3D(Basis.IDENTITY, Vector3(x, 1.6, cz - 2.2)))
		bars.append(Transform3D(Basis.IDENTITY, Vector3(x, 1.6, cz + 2.2)))
		x += 0.32
	var z: float = cz - 2.0
	while z <= cz + 2.01:
		bars.append(Transform3D(Basis.IDENTITY, Vector3(-3.2, 1.6, z)))
		bars.append(Transform3D(Basis.IDENTITY, Vector3(3.2, 1.6, z)))
		z += 0.32
	add_bars(Vector3(0.05, 1.0, 0.05), bars, m_rust)
	for corner: Vector2 in [Vector2(-3.22, cz - 2.22), Vector2(3.22, cz - 2.22), Vector2(-3.22, cz + 2.22), Vector2(3.22, cz + 2.22)]:
		add_box(Vector3(corner.x, 1.6, corner.y), Vector3(0.14, 1.0, 0.14), m_rust, Vector3.ZERO, false, false)
	# Roof cover: a brick chimney stack to duck behind up there
	add_box(Vector3(-2.0, 2.8, cz - 1.2), Vector3(0.8, 1.2, 0.8), m_brick)

	# Concrete loading ramp on the SE face: 2.2 m rise over 5.4 m (22 deg), top flush with the roof
	var ramp: Array[Vector3] = [Vector3(0.9, 0.0, 5.65), Vector3(0.9, 0.0, 0.25), Vector3(0.9, 2.2, 0.25)]
	add_prism(ramp, Vector3(2.4, 0.0, 0.0), m_concrete)

	# Heating-pipe rack bridging the shed's north face to a concrete pier. Underside at 1.3 m:
	# crouchers (1.0 m) slide under, Brutes (2.5 m) cannot, so they must go round the pier.
	var rack_z0: float = cz - 2.25
	var rack_z1: float = -8.8
	var rack_len: float = rack_z0 - rack_z1
	var rack_mid: float = (rack_z0 + rack_z1) * 0.5
	add_box(Vector3(0.0, 1.37, rack_mid), Vector3(1.2, 0.14, rack_len), m_steel, Vector3.ZERO, false, false)
	add_collider(Vector3(0.0, 1.51, rack_mid), Vector3(1.2, 0.42, rack_len))
	var wrap: StandardMaterial3D = flat(Color(0.52, 0.48, 0.4), 0.9)
	var pipe: CylinderMesh = CylinderMesh.new()
	pipe.top_radius = 0.13
	pipe.bottom_radius = 0.13
	pipe.height = rack_len
	pipe.radial_segments = 10
	for px: float in [-0.36, 0.0, 0.36]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = pipe
		mi.material_override = wrap
		mi.position = Vector3(px, 1.57, rack_mid)
		mi.rotation_degrees.x = 90.0
		add_child(mi)
	var cz2: float = rack_z1 + 0.5
	while cz2 < rack_z0:
		add_box(Vector3(0.0, 1.49, cz2), Vector3(1.2, 0.05, 0.1), m_steel, Vector3.ZERO, false, false, false)
		cz2 += 1.0
	add_box(Vector3(0.0, 1.4, -9.1), Vector3(6.5, 2.8, 0.6), m_concrete)                       # pier wall
	add_box(Vector3(-1.2, 3.0, -9.1), Vector3(1.0, 0.4, 0.5), m_steel, Vector3.ZERO, false, false)   # cap detail

# ---------- apartment block (khrushchyovka), arki, balconies, gas pipe ----------

func build_block() -> void:
	# Wing A (east): facade at x = 19, 14 m tall, interrupted by two arki spawn tunnels
	var segs: Array = [[-30.0, -11.6], [-8.4, 4.4], [7.6, 22.0]]
	for s: Array in segs:
		var z0: float = float(s[0])
		var z1: float = float(s[1])
		add_box(Vector3(24.5, BLOCK_H * 0.5, (z0 + z1) * 0.5), Vector3(11.0, BLOCK_H, z1 - z0), m_plaster)
	for az: float in [-10.0, 6.0]:
		add_box(Vector3(26.25, BLOCK_H * 0.5, az), Vector3(7.5, BLOCK_H, 3.2), m_plaster)       # tunnel back wall
		add_box(Vector3(20.75, 8.65, az), Vector3(3.5, 10.7, 3.2), m_plaster)                   # lintel above the arch
		add_box(Vector3(18.85, 1.7, az - 1.75), Vector3(0.3, 3.4, 0.3), m_brick, Vector3.ZERO, false, false)
		add_box(Vector3(18.85, 1.7, az + 1.75), Vector3(0.3, 3.4, 0.3), m_brick, Vector3.ZERO, false, false)
		add_box(Vector3(18.85, 3.55, az), Vector3(0.3, 0.35, 3.8), m_brick, Vector3.ZERO, false, false)
		# The yard slab stops at the facade: ramp the 0.14 m lip at the arch mouth so enemies can walk out
		add_chamfer(Vector2(19.0, az - 1.6), Vector2(19.0, az + 1.6), Vector2(15.0, az), CURB_H, 0.34, m_concrete)
	# Wing B (south-east return): x 7..30, z 22..30
	add_box(Vector3(18.5, BLOCK_H * 0.5, 26.0), Vector3(23.0, BLOCK_H, 8.0), m_plaster)
	# Cornice + parapet so the silhouette reads against the sky
	add_box(Vector3(18.75, 13.85, -4.0), Vector3(0.5, 0.35, 52.0), m_concrete, Vector3.ZERO, false, false)
	add_box(Vector3(18.5, 13.85, 21.75), Vector3(23.0, 0.35, 0.5), m_concrete, Vector3.ZERO, false, false)
	add_box(Vector3(20.0, 14.3, -4.0), Vector3(0.3, 0.6, 52.0), m_concrete, Vector3.ZERO, false, false)

	# Pristroyka: ground-floor brick extensions bolted onto the facade (solid cover)
	for ext: Array in [[-22.0, -16.0, 3.0, 17.2], [10.6, 16.4, 2.7, 17.6], [-4.9, -0.8, 2.8, 17.4]]:
		var ez0: float = float(ext[0])
		var ez1: float = float(ext[1])
		var eh: float = float(ext[2])
		var ex0: float = float(ext[3])
		add_box(Vector3((ex0 + 19.0) * 0.5, eh * 0.5, (ez0 + ez1) * 0.5), Vector3(19.0 - ex0, eh, ez1 - ez0), m_brick)
		add_box(Vector3((ex0 + 19.0) * 0.5 - 0.1, eh + 0.06, (ez0 + ez1) * 0.5), Vector3(19.0 - ex0 + 0.5, 0.1, ez1 - ez0 + 0.5), m_iron, Vector3.ZERO, false, false)

	# Windows: dark glass grid, roughly a fifth of them lit warm
	var dark: Array[Transform3D] = []
	var lit: Array[Transform3D] = []
	var rows: Array[float] = [1.9, 5.1, 8.3, 11.5]
	var zc: float = -28.2
	while zc < 21.0:
		for r in rows.size():
			if r == 0 and (absf(zc + 10.0) < 2.7 or absf(zc - 6.0) < 2.7 or (zc > -22.8 and zc < -15.2) or (zc > 10.0 and zc < 17.0) or (zc > -5.5 and zc < -0.2)):
				continue
			var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(18.98, rows[r], zc))
			if rng.randf() < 0.2:
				lit.append(xf)
			else:
				dark.append(xf)
		zc += 3.4
	for r in rows.size():
		var xc: float = 8.7
		while xc < 18.5:
			var xf2: Transform3D = Transform3D(Basis.IDENTITY, Vector3(xc, rows[r], 21.98))
			if rng.randf() < 0.2:
				lit.append(xf2)
			else:
				dark.append(xf2)
			xc += 3.4
	var win_dark_a: Array[Transform3D] = []
	var win_dark_b: Array[Transform3D] = []
	var win_lit_a: Array[Transform3D] = []
	var win_lit_b: Array[Transform3D] = []
	for xf3: Transform3D in dark:
		if xf3.origin.z > 21.9:
			win_dark_b.append(xf3)
		else:
			win_dark_a.append(xf3)
	for xf4: Transform3D in lit:
		if xf4.origin.z > 21.9:
			win_lit_b.append(xf4)
		else:
			win_lit_a.append(xf4)
	var lit_mat: StandardMaterial3D = flat(Color(0.9, 0.6, 0.28), 0.5, 0.0, Color(1.0, 0.62, 0.25), 2.2)
	add_multibox(Vector3(0.1, 1.4, 1.1), win_dark_a, m_glass)
	add_multibox(Vector3(0.1, 1.4, 1.1), win_lit_a, lit_mat)
	add_multibox(Vector3(1.1, 1.4, 0.1), win_dark_b, m_glass)
	add_multibox(Vector3(1.1, 1.4, 0.1), win_lit_b, lit_mat)

	# Staggered upper balconies (brick parapets, some glazed in), visual only
	for tier in 3:
		var by: float = 4.7 + float(tier) * 3.2
		var bz: float = -26.0 + float(tier % 2) * 3.0
		var idx: int = 0
		while bz < 20.0:
			add_box(Vector3(18.35, by, bz), Vector3(1.3, 0.16, 2.6), m_concrete, Vector3.ZERO, false, false)
			add_box(Vector3(17.75, by + 0.58, bz), Vector3(0.14, 1.0, 2.6), m_brick, Vector3.ZERO, false, false)
			add_box(Vector3(18.35, by + 0.58, bz - 1.25), Vector3(1.3, 1.0, 0.14), m_brick, Vector3.ZERO, false, false)
			add_box(Vector3(18.35, by + 0.58, bz + 1.25), Vector3(1.3, 1.0, 0.14), m_brick, Vector3.ZERO, false, false)
			if idx % 3 == 1:
				add_box(Vector3(17.8, by + 1.55, bz), Vector3(0.08, 0.95, 2.45), m_glass, Vector3.ZERO, false, false)
				add_box(Vector3(18.35, by + 2.06, bz), Vector3(1.3, 0.1, 2.6), m_iron, Vector3.ZERO, false, false)
			bz += 6.0
			idx += 1

	# Soviet gas main: yellow horizontal pipe + two risers
	add_box(Vector3(18.7, 3.9, -4.0), Vector3(0.2, 0.2, 51.0), m_yellow, Vector3.ZERO, false, false)
	var bz2: float = -28.0
	while bz2 < 21.0:
		add_box(Vector3(18.85, 3.9, bz2), Vector3(0.3, 0.1, 0.12), m_steel, Vector3.ZERO, false, false, false)
		bz2 += 3.0
	for rz: float in [-26.5, 18.0]:
		add_box(Vector3(18.78, 1.95, rz), Vector3(0.14, 3.9, 0.14), m_yellow, Vector3.ZERO, false, false)
	# Roof furniture for silhouette
	for rp: Array in [[22.0, -20.0], [25.0, -2.0], [21.0, 12.0], [15.0, 26.0]]:
		add_box(Vector3(float(rp[0]), 15.0, float(rp[1])), Vector3(1.2, 2.0, 1.2), m_concrete, Vector3.ZERO, false, false)

# ---------- south: garages + PO-2 slab fence ----------

func build_south() -> void:
	var tints: Array[Color] = [
		Color(1.0, 1.0, 1.0), Color(0.78, 0.86, 0.82), Color(0.95, 0.78, 0.7), Color(0.85, 0.88, 0.95),
		Color(1.0, 0.92, 0.85), Color(0.74, 0.8, 0.76), Color(0.92, 0.8, 0.74)]
	for i in 7:
		var cx: float = -30.0 + 1.65 + 3.3 * float(i)
		var mat: StandardMaterial3D = pbr("rusty_corrugated_iron", 1.5, 1.0, tints[i])
		add_box(Vector3(cx, 1.3, 27.0), Vector3(3.3, 2.6, 6.0), mat)
		add_box(Vector3(cx, 2.64, 26.7), Vector3(3.4, 0.12, 6.6), m_rust, Vector3.ZERO, false, false)
		var door: StandardMaterial3D = flat(Color(0.2, 0.15, 0.11).lerp(Color(0.12, 0.16, 0.15), float(i % 3) * 0.4), 0.7, 0.4)
		add_box(Vector3(cx, 1.1, 23.96), Vector3(2.7, 2.2, 0.08), door, Vector3.ZERO, false, false)
		add_box(Vector3(cx + 0.9, 1.0, 23.9), Vector3(0.3, 0.06, 0.06), m_steel, Vector3.ZERO, false, false, false)
	# Concrete slab fence (PO-2 style panels) closing the rear of the stem road
	for i in 6:
		var sx: float = -7.0 + 14.0 / 6.0 * 0.5 + 14.0 / 6.0 * float(i)
		add_box(Vector3(sx, 1.5, 29.6), Vector3(14.0 / 6.0, 3.0, 0.28), m_concrete)
		for ry: float in [0.7, 1.5, 2.3]:
			add_box(Vector3(sx, ry, 29.44), Vector3(2.15, 0.08, 0.05), m_concrete, Vector3.ZERO, false, false, false)
		add_box(Vector3(sx + 14.0 / 12.0, 1.6, 29.5), Vector3(0.18, 3.2, 0.4), m_concrete, Vector3.ZERO, false, false)

# ---------- west: iron fence, brush and the pine / leafy tree line ----------

func build_west() -> void:
	add_fence(Vector3(-29.6, 0.02, -30.0), Vector3(-29.6, 0.02, 24.0), 2.2, 0.2, m_rust, m_rust, true, 2.4)
	add_fence(Vector3(-30.0, 0.02, -29.6), Vector3(-12.5, 0.02, -29.6), 2.2, 0.2, m_rust, m_rust, true, 2.4)
	var bush_a: StandardMaterial3D = flat(Color(0.1, 0.16, 0.1), 0.95)
	var bush_b: StandardMaterial3D = flat(Color(0.12, 0.17, 0.09), 0.95)
	for i in 26:
		var bz: float = rng.randf_range(-29.0, 22.0)
		add_bush(Vector3(rng.randf_range(-29.0, -26.8), 0.02, bz), rng.randf_range(0.8, 1.5), bush_a if i % 2 == 0 else bush_b)
	for i in 8:
		add_bush(Vector3(rng.randf_range(-28.5, -13.0), 0.02, rng.randf_range(-29.0, -27.0)), rng.randf_range(0.8, 1.4), bush_a)
	var pine_mats: Array[StandardMaterial3D] = [flat(Color("16261B"), 0.95), flat(Color(0.1, 0.17, 0.12), 0.95), flat(Color(0.09, 0.15, 0.1), 0.95)]
	var leaf_mats: Array[StandardMaterial3D] = [flat(Color("1D2B1A"), 0.95), flat(Color(0.14, 0.2, 0.12), 0.95), flat(Color(0.12, 0.18, 0.11), 0.95)]
	var placed: Array[Vector3] = []
	for i in 36:
		var is_pine: bool = (i % 5) < 3     # 60 % pine / 40 % leafy
		for attempt in 80:
			var p: Vector3 = Vector3(rng.randf_range(-27.5, -13.8), 0.02, rng.randf_range(-27.0, 21.0))
			var ok: bool = true
			for q: Vector3 in placed:
				if Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z)) < 3.6:
					ok = false
			for sp: Vector3 in spawn_points:
				if Vector2(p.x, p.z).distance_to(Vector2(sp.x, sp.z)) < 3.2:
					ok = false
			if not ok:
				continue
			placed.append(p)
			if is_pine:
				add_pine(p, rng.randf_range(9.0, 13.0), pine_mats[i % 3], m_bark, rng.randf() * TAU)
			else:
				add_leafy(p, rng.randf_range(6.0, 7.5), leaf_mats[i % 3], m_bark, rng)
			break
	# Yard and island trees: apartment overhang + street trees (3 pine / 3 leafy)
	for lp: Vector3 in [Vector3(13.8, CURB_H, -10.0), Vector3(14.8, CURB_H, -18.0), Vector3(16.6, CURB_H, -6.5), Vector3(12.0, CURB_H, 20.0)]:
		add_leafy(lp, rng.randf_range(6.0, 7.5), leaf_mats[0], m_bark, rng)
	for pp: Vector3 in [Vector3(1.5, CURB_H, -20.0), Vector3(4.5, CURB_H, -24.0), Vector3(-9.5, CURB_H, 5.5)]:
		add_pine(pp, rng.randf_range(9.0, 11.5), pine_mats[0], m_bark, rng.randf() * TAU)

# ---------- north: roadwork trench, brick wall, iron gate + wedged van ----------

func build_north() -> void:
	# (1) Left fork: utility roadwork trench, x -12.5..-2.9
	var jersey: StandardMaterial3D = pbr("brushed_concrete_04", 2.5, 1.0, Color(0.82, 0.82, 0.8))
	for row in 2:
		var jz: float = -28.1 - float(row) * 1.2
		var n: int = 5 if row == 0 else 4
		for i in n:
			var jx: float = -12.5 + 0.96 + 1.92 * float(i) + (0.96 if row == 1 else 0.0)
			add_box(Vector3(jx, 0.45, jz), Vector3(1.9, 0.9, 0.45), jersey, Vector3.ZERO, false, false)
			add_box(Vector3(jx, 0.15, jz), Vector3(1.9, 0.3, 0.9), jersey, Vector3.ZERO, false, false)
			add_box(Vector3(jx, 1.1, jz), Vector3(1.9, 0.3, 0.3), jersey, Vector3.ZERO, false, false)
	add_fence(Vector3(-12.5, 1.2, -29.8), Vector3(-2.9, 1.2, -29.8), 1.2, 0.2, m_steel, m_steel, false)
	# stacked rusted heating pipes (3-2-1 pyramid) and a dirt mound
	var pipe: CylinderMesh = CylinderMesh.new()
	pipe.top_radius = 0.28
	pipe.bottom_radius = 0.28
	pipe.height = 4.5
	pipe.radial_segments = 10
	var pipe_mat: StandardMaterial3D = pbr("rusty_corrugated_iron", 1.5, 1.0, Color(0.9, 0.8, 0.75))
	for layer in 3:
		for k in 3 - layer:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = pipe
			mi.material_override = pipe_mat
			mi.position = Vector3(-9.5 + (float(k) - float(2 - layer) * 0.5) * 0.58, 0.28 + float(layer) * 0.5, -26.9)
			mi.rotation_degrees.z = 90.0
			add_child(mi)
	var mound: Array[Vector3] = [Vector3(-6.4, 0.0, -26.9), Vector3(-4.2, 0.9, -26.9), Vector3(-2.2, 0.0, -26.9)]
	add_prism(mound, Vector3(0.0, 0.0, 1.8), m_forest, false, false)
	# red/white roadwork barricades in front (slightly skewed), 2.0 m tall frames
	for i in 4:
		var bx: float = -11.2 + 2.4 * float(i)
		var yaw: float = -8.0 if i % 2 == 0 else 7.0
		var stripe: StandardMaterial3D = stripe_material(11.0)
		for by: float in [0.8, 1.2, 1.6]:
			add_box(Vector3(bx, by, -25.6), Vector3(2.3, 0.22, 0.05), stripe, Vector3(0.0, yaw, 0.0), false, false)
		for lx: float in [-1.05, 1.05]:
			add_box(Vector3(bx + lx, 1.0, -25.6), Vector3(0.06, 2.0, 0.06), m_steel, Vector3(0.0, yaw, 0.0), false, false)
	add_collider(Vector3(-7.7, 1.2, -27.75), Vector3(9.6, 2.4, 4.5))

	# (2) Island: brick pristroyka wall along the north edge, x -2.9..7.7
	add_box(Vector3(2.4, 1.5, -29.75), Vector3(10.6, 3.0, 0.5), m_brick)
	add_box(Vector3(2.4, 3.05, -29.75), Vector3(10.9, 0.12, 0.7), m_concrete, Vector3.ZERO, false, false)
	for px: float in [-2.6, 0.9, 4.4, 7.4]:
		add_box(Vector3(px, 1.6, -29.55), Vector3(0.5, 3.2, 0.55), m_brick, Vector3.ZERO, false, false)

	# (3) Right fork: courtyard iron gate, wedged cargo van, barrier arm, bollards
	add_collider(Vector3(13.35, 1.6, -29.6), Vector3(11.3, 3.2, 0.4))
	for gx: float in [8.0, 18.7]:
		add_box(Vector3(gx, 1.6, -29.4), Vector3(0.7, 3.2, 0.7), m_brick, Vector3.ZERO, false, false)
	add_fence(Vector3(8.4, 2.2, -29.6), Vector3(18.4, 2.2, -29.6), 0.9, 0.16, m_rust, m_rust, false)      # gate top rail bars above the van
	add_fence(Vector3(14.2, 0.0, -29.6), Vector3(18.4, 0.0, -29.6), 2.2, 0.16, m_rust, m_rust, false)     # closed leaf
	var leaf_bars: Array[Transform3D] = []
	var hinge: Vector3 = Vector3(8.5, 0.0, -29.4)
	for i in 14:
		var along: float = 0.15 + float(i) * 0.19
		var yaw: float = deg_to_rad(-52.0)
		var off: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw)) * along
		leaf_bars.append(Transform3D(Basis.IDENTITY, hinge + off + Vector3(0.0, 1.1, 0.0)))
	add_multibox(Vector3(0.035, 2.2, 0.035), leaf_bars, m_rust)
	add_van(Vector3(11.0, 0.0, -27.4), 25.0)
	var arm_mat: StandardMaterial3D = stripe_material(10.0)
	add_box(Vector3(18.4, 0.6, -27.6), Vector3(0.3, 1.2, 0.3), m_steel, Vector3.ZERO, true, true)
	add_box(Vector3(16.6, 1.65, -27.6), Vector3(3.6, 0.12, 0.12), arm_mat, Vector3(0.0, 0.0, -28.0), false, false)
	for bx2: float in [14.6, 15.4, 16.2, 17.0]:
		add_box(Vector3(bx2, 0.4, -28.4), Vector3(0.22, 0.8, 0.22), m_steel, Vector3.ZERO, true, true)

func add_van(pos: Vector3, yaw_deg: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var paint: StandardMaterial3D = flat(Color(0.6, 0.61, 0.6), 0.5, 0.2)
	var rusty: StandardMaterial3D = flat(Color(0.34, 0.22, 0.16), 0.8, 0.3)
	var dark: StandardMaterial3D = flat(Color(0.05, 0.05, 0.055), 0.8)
	var parts: Array = [
		[Vector3(2.1, 1.75, 3.7), Vector3(0.0, 1.25, 0.65), paint],
		[Vector3(2.1, 1.05, 1.5), Vector3(0.0, 0.9, -1.9), paint],
		[Vector3(1.9, 0.5, 0.06), Vector3(0.0, 1.55, -2.62), m_glass],
		[Vector3(0.06, 0.45, 1.1), Vector3(1.05, 1.5, -1.9), m_glass],
		[Vector3(0.06, 0.45, 1.1), Vector3(-1.05, 1.5, -1.9), m_glass],
		[Vector3(2.12, 0.5, 1.2), Vector3(0.0, 0.62, 1.4), rusty],
		[Vector3(2.2, 0.22, 0.14), Vector3(0.0, 0.35, -2.7), dark],
		[Vector3(2.2, 0.22, 0.14), Vector3(0.0, 0.35, 2.55), dark]]
	for p: Array in parts:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box_mesh(p[0] as Vector3)
		mi.material_override = p[2] as Material
		mi.position = p[1] as Vector3
		root.add_child(mi)
	var wheel: CylinderMesh = CylinderMesh.new()
	wheel.top_radius = 0.36
	wheel.bottom_radius = 0.36
	wheel.height = 0.26
	wheel.radial_segments = 10
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.7, 1.5]:
			var w: MeshInstance3D = MeshInstance3D.new()
			w.mesh = wheel
			w.material_override = dark
			w.position = Vector3(sx, 0.36, sz)
			w.rotation_degrees.z = 90.0
			root.add_child(w)
	var body: StaticBody3D = make_body()
	body.set_meta("surface", "metal")
	body.position = Vector3(0.0, 1.15, 0.0)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(2.1, 2.3, 5.3)
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	nav_add_box(Vector3(2.1, 2.3, 5.3), Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0)), pos + Vector3(0.0, 1.15, 0.0)))

# ---------- props: sedans, lamps, benches, bins, poles ----------

func build_props() -> void:
	var cars: Array = [
		[Vector3(-4.9, 0.0, 20.0), 0.0, Color(0.55, 0.57, 0.6)],
		[Vector3(-4.9, 0.0, 8.0), 2.0, Color(0.15, 0.16, 0.17)],
		[Vector3(4.9, 0.0, 12.0), -3.0, Color(0.2, 0.23, 0.28)],
		[Vector3(4.9, 0.0, 22.5), 1.0, Color(0.46, 0.48, 0.5)],
		[Vector3(11.5, CURB_H, 8.0), 70.0, Color(0.14, 0.15, 0.16)],
		[Vector3(13.5, CURB_H, 16.0), -15.0, Color(0.22, 0.25, 0.3)]]
	for c: Array in cars:
		place_car(c[0] as Vector3, float(c[1]), c[2] as Color)

	add_lamp(Vector3(-6.6, CURB_H, 18.0), Vector3(1.0, 0.0, 0.0), true)
	add_lamp(Vector3(6.7, CURB_H, 9.0), Vector3(-1.0, 0.0, 0.0), true)
	add_lamp(Vector3(0.8, CURB_H, -12.4), Vector3(0.0, 0.0, 1.0), true)
	add_lamp(Vector3(16.5, CURB_H, -24.0), Vector3(-1.0, 0.0, 0.0), false)
	add_lamp(Vector3(-11.3, CURB_H, -20.0), Vector3(1.0, 0.0, 0.0), false)

	# dumpsters by the garages, benches in the yard
	var bin_mat: StandardMaterial3D = flat(Color(0.17, 0.22, 0.2), 0.7, 0.3)
	for bp: Vector3 in [Vector3(-9.2, CURB_H, 22.2), Vector3(-10.9, CURB_H, 22.6)]:
		add_box(bp + Vector3(0.0, 0.6, 0.0), Vector3(1.8, 1.2, 1.0), bin_mat, Vector3(0.0, 4.0, 0.0))
		add_box(bp + Vector3(0.0, 1.24, 0.0), Vector3(1.86, 0.08, 1.06), m_steel, Vector3(0.0, 4.0, 0.0), false, false)
	var wood: StandardMaterial3D = flat(Color(0.2, 0.14, 0.09), 0.9)
	for bp2: Vector3 in [Vector3(10.0, CURB_H, 19.2), Vector3(14.5, CURB_H, 19.4), Vector3(9.5, CURB_H, 1.8)]:
		add_box(bp2 + Vector3(0.0, 0.5, 0.0), Vector3(1.6, 0.06, 0.45), wood, Vector3.ZERO, false, false)
		add_box(bp2 + Vector3(0.0, 0.8, 0.2), Vector3(1.6, 0.35, 0.05), wood, Vector3.ZERO, false, false)
		add_box(bp2 + Vector3(0.0, 0.25, 0.0), Vector3(1.6, 0.5, 0.45), m_steel, Vector3.ZERO, true, true, false)

	for pole: Vector3 in [Vector3(-9.3, CURB_H, 12.0), Vector3(-9.3, CURB_H, 24.0), Vector3(13.5, CURB_H, 14.0)]:
		add_box(pole + Vector3(0.0, 4.3, 0.0), Vector3(0.26, 8.6, 0.26), flat(Color(0.19, 0.14, 0.1), 0.9))
		add_box(pole + Vector3(0.0, 8.0, 0.0), Vector3(2.0, 0.12, 0.12), flat(Color(0.19, 0.14, 0.1), 0.9), Vector3.ZERO, false, false)
		for ix: float in [-0.8, 0.0, 0.8]:
			add_box(pole + Vector3(ix, 8.15, 0.0), Vector3(0.08, 0.18, 0.08), flat(Color(0.35, 0.37, 0.36), 0.6), Vector3.ZERO, false, false, false)

func place_car(pos: Vector3, yaw_deg: float, color: Color) -> void:
	# Drop-in model: res://assets/props/Car_Sedan.glb, scaled to ~4.3 m, else the multi-box sedan
	var path: String = "res://assets/props/Car_Sedan.glb"
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path) as PackedScene
		if scene != null:
			var root: Node3D = scene.instantiate() as Node3D
			if root != null:
				var aabb: AABB = model_aabb(root)
				var longest_is_x: bool = aabb.size.x > aabb.size.z
				var length: float = maxf(aabb.size.x, aabb.size.z)
				if length > 0.1:
					var holder: Node3D = Node3D.new()
					holder.position = pos
					holder.rotation_degrees.y = yaw_deg
					add_child(holder)
					var k: float = 4.3 / length
					root.scale = Vector3.ONE * k
					if longest_is_x:
						root.rotation_degrees.y = 90.0
					root.position = Vector3(0.0, -aabb.position.y * k, 0.0)
					holder.add_child(root)
					var body: StaticBody3D = make_body()
					body.set_meta("surface", "metal")
					body.position = Vector3(0.0, 0.7, 0.0)
					var cs: CollisionShape3D = CollisionShape3D.new()
					var shape: BoxShape3D = BoxShape3D.new()
					shape.size = Vector3(1.8, 1.4, 4.3)
					cs.shape = shape
					body.add_child(cs)
					holder.add_child(body)
					nav_add_box(Vector3(1.8, 1.4, 4.3), Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0)), pos + Vector3(0.0, 0.7, 0.0)))
					return
				root.free()
	add_car(pos, yaw_deg, color)

func model_aabb(root: Node3D) -> AABB:
	var result: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			var bb: AABB = mi.mesh.get_aabb() if mi.mesh != null else AABB()
			var rel: Transform3D = Transform3D.IDENTITY
			var cur: Node = mi
			while cur != null and cur != root:
				if cur is Node3D:
					rel = (cur as Node3D).transform * rel
				cur = cur.get_parent()
			bb = rel * bb
			if first:
				result = bb
				first = false
			else:
				result = result.merge(bb)
	return result

func add_lamp(pos: Vector3, arm_dir: Vector3, shadows: bool) -> void:
	var d: Vector3 = arm_dir.normalized()
	var bas: Basis = basis_along(d)
	add_box(pos + Vector3(0.0, 2.8, 0.0), Vector3(0.16, 5.6, 0.16), m_steel)
	add_box(pos + Vector3(0.0, 0.2, 0.0), Vector3(0.36, 0.4, 0.36), m_concrete)
	var top: Vector3 = pos + Vector3(0.0, 5.55, 0.0)
	var arm_end: Vector3 = top + d * 1.25
	add_box_xf(Vector3(1.3, 0.1, 0.1), Transform3D(bas, top + d * 0.62), m_steel, false, false, false)
	add_box_xf(Vector3(0.62, 0.14, 0.3), Transform3D(bas, arm_end), m_steel, false, false, false)
	add_box_xf(Vector3(0.5, 0.05, 0.22), Transform3D(bas, arm_end + Vector3(0.0, -0.1, 0.0)), flat(AMBER, 0.4, 0.0, AMBER, 6.0), false, false, false)
	var light: OmniLight3D = OmniLight3D.new()
	light.position = arm_end + Vector3(0.0, -0.45, 0.0)
	light.light_color = AMBER
	light.light_energy = 3.2
	light.omni_range = 17.0
	light.shadow_enabled = shadows
	add_child(light)
	lamp_lights.append(light)
	lamp_base.append(3.2)
	lamp_seed.append(rng.randf() * 20.0)

# ---------- overhead cables, laundry ----------

func build_cables() -> void:
	var poles: Array[Vector3] = [Vector3(-9.3, 8.4, 12.0), Vector3(-9.3, 8.4, 24.0), Vector3(13.5, 8.4, 14.0)]
	var targets: Array = [
		[0, Vector3(19.0, 12.6, 8.0), 1.2], [0, Vector3(19.0, 12.0, 16.0), 1.4],
		[1, Vector3(19.0, 12.6, 14.0), 1.5], [1, Vector3(19.0, 11.9, 20.0), 1.2],
		[2, Vector3(19.0, 12.3, 10.0), 0.9], [0, poles[1], 1.0]]
	for t: Array in targets:
		add_cable(poles[int(t[0])], t[1] as Vector3, float(t[2]), 0.03, m_cable)
	# a second, lower pair so the sky gap reads as a real tangle of wires
	add_cable(poles[0] + Vector3(0.9, -0.3, 0.0), Vector3(19.0, 10.4, 11.0), 1.3, 0.025, m_cable)
	add_cable(poles[2] + Vector3(-0.9, -0.3, 0.0), Vector3(19.0, 10.9, 19.0), 1.1, 0.025, m_cable)
	# laundry lines between balcony tiers, with hanging cloth
	var cloth: Array[Color] = [Color(0.72, 0.7, 0.64), Color(0.24, 0.31, 0.42), Color(0.62, 0.45, 0.16), Color(0.42, 0.43, 0.44)]
	for line: Array in [[-23.0, -17.0, 8.9], [-5.0, 1.0, 12.1], [9.0, 15.0, 8.9], [-14.0, -8.0, 12.1]]:
		var z0: float = float(line[0])
		var z1: float = float(line[1])
		var ly: float = float(line[2])
		add_cable(Vector3(17.7, ly, z0), Vector3(17.7, ly, z1), 0.35, 0.02, m_cable)
		var n: int = 6
		for i in n:
			var t: float = (float(i) + 0.5) / float(n)
			var sag: float = 0.35 * 4.0 * t * (1.0 - t)
			var c: Color = cloth[(i + int(z0)) % 4]
			add_box(Vector3(17.7, ly - sag - 0.36, lerpf(z0, z1, t)), Vector3(0.03, 0.7, 0.55), flat(c, 0.95), Vector3(0.0, 0.0, rng.randf_range(-4.0, 4.0)), false, false, false)

# ---------- horizon: dark apartment silhouettes beyond the walls ----------

func build_skyline() -> void:
	var dark: StandardMaterial3D = flat(Color(0.045, 0.05, 0.075), 1.0)
	var lit: Array[Transform3D] = []
	var north: Array = [[-45.0, -62.0, 20.0, 26.0], [-12.0, -74.0, 26.0, 34.0], [26.0, -68.0, 22.0, 24.0], [58.0, -60.0, 24.0, 30.0], [-70.0, -52.0, 18.0, 22.0]]
	for b: Array in north:
		var bx: float = float(b[0])
		var bz: float = float(b[1])
		var w: float = float(b[2])
		var h: float = float(b[3])
		add_box(Vector3(bx, h * 0.5, bz), Vector3(w, h, 14.0), dark, Vector3.ZERO, false, false, false)
		for k in 14:
			lit.append(Transform3D(Basis.IDENTITY, Vector3(bx + rng.randf_range(-w * 0.45, w * 0.45), rng.randf_range(3.0, h - 2.0), bz + 7.05)))
	var west: Array = [[-62.0, -12.0, 22.0, 24.0], [-66.0, 24.0, 20.0, 30.0], [-58.0, 56.0, 20.0, 20.0]]
	for b: Array in west:
		var wx: float = float(b[0])
		var wz: float = float(b[1])
		var d: float = float(b[2])
		var h2: float = float(b[3])
		add_box(Vector3(wx, h2 * 0.5, wz), Vector3(14.0, h2, d), dark, Vector3.ZERO, false, false, false)
		for k in 12:
			lit.append(Transform3D(Basis.IDENTITY, Vector3(wx + 7.05, rng.randf_range(3.0, h2 - 2.0), wz + rng.randf_range(-d * 0.45, d * 0.45))))
	var lit_a: Array[Transform3D] = []
	var lit_b: Array[Transform3D] = []
	for xf: Transform3D in lit:
		if xf.origin.x < -50.0:
			lit_b.append(xf)
		else:
			lit_a.append(xf)
	var lit_mat: StandardMaterial3D = flat(Color(0.9, 0.6, 0.28), 0.5, 0.0, Color(1.0, 0.62, 0.25), 1.6)
	add_multibox(Vector3(1.0, 1.3, 0.1), lit_a, lit_mat)
	add_multibox(Vector3(0.1, 1.3, 1.0), lit_b, lit_mat)
	# distant street trees along both fork roads (visual only)
	var tm: StandardMaterial3D = flat(Color(0.07, 0.11, 0.08), 0.95)
	for i in 8:
		add_pine(Vector3(-16.0 + float(i) * 5.0, 0.0, -38.0 - float(i % 3) * 3.0), 10.0 + float(i % 3), tm, m_bark, float(i), false)
