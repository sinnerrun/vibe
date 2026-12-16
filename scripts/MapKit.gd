class_name MapKit
extends Node3D
# Procedural world toolkit shared by the map scripts (Map1 today, more maps later).
# Everything solid lands on physics layer 1 (world), and every solid surface is also recorded
# in nav_faces so Main can bake the two navmeshes straight from this list (no scene parsing).
# Materials use world-space triplanar mapping, so boxes, wedges and slabs of any size share
# one consistent texel scale with no UV work.

const TEX_ROOT: String = "res://assets/textures/"

var nav_faces: PackedVector3Array = PackedVector3Array()
# What every map exposes to Main: where the player starts and where horde enemies may spawn.
var spawn_points: Array[Vector3] = []
var player_spawn: Vector3 = Vector3(0.0, 0.1, 0.0)
var player_yaw: float = 0.0
# Materials and box meshes are shared by every kit (maps, level objects), so a level with
# hundreds of objects still holds one StandardMaterial3D per look.
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}

# Maps override this to create their geometry (Main calls it right after add_child).
func build() -> void:
	pass

# ---------- materials ----------

# PBR pack from res://assets/textures/<pack>_1k.gltf/textures/. `tile_m` = metres per texture
# repeat. `rough_mul` multiplies the roughness map. Packs with an _arm map (AO/Rough/Metal)
# use all three channels, packs with a separate _rough map (asphalt, plaster) use that.
func pbr(pack: String, tile_m: float, rough_mul: float = 1.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "%s|%.3f|%.3f|%s" % [pack, tile_m, rough_mul, tint.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var base: String = "%s%s_1k.gltf/textures/%s" % [TEX_ROOT, pack, pack]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = load(base + "_diff_1k.jpg") as Texture2D
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_1k.jpg") as Texture2D
	if ResourceLoader.exists(base + "_arm_1k.jpg"):
		var arm: Texture2D = load(base + "_arm_1k.jpg") as Texture2D
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic = 1.0
	else:
		m.roughness_texture = load(base + "_rough_1k.jpg") as Texture2D
	m.roughness = rough_mul
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE / tile_m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Impact FX look this up: iron is "metal" (orange sparks), soil is "dirt", the rest "dust"
	m.set_meta("surface", "metal" if pack == "rusty_corrugated_iron" else ("dirt" if pack == "forest_ground_06" else "dust"))
	_mat_cache[key] = m
	return m

# Plain colour material (steel, paint, glass, bulbs...). Emission gives the sodium bulbs and lit windows.
func flat(color: Color, rough: float = 0.85, metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var key: String = "f|%s|%.2f|%.2f|%s|%.2f" % [color.to_html(), rough, metal, emit.to_html(), emit_energy]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	m.set_meta("surface", "metal" if metal >= 0.3 else "dust")
	_mat_cache[key] = m
	return m

# Red/white diagonal hazard stripes for roadwork barricades and the barrier arm.
func stripe_material(repeat_x: float) -> StandardMaterial3D:
	var key: String = "stripe|%.2f" % repeat_x
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var band: int = int(floorf(float(x + y) / 16.0)) % 2
			img.set_pixel(x, y, Color(0.62, 0.1, 0.08) if band == 0 else Color(0.78, 0.76, 0.7))
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(repeat_x, 1.0, 1.0)
	m.roughness = 0.7
	_mat_cache[key] = m
	return m

# ---------- primitives ----------

func box_mesh(size: Vector3) -> BoxMesh:
	var key: String = "b%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as BoxMesh
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	_mesh_cache[key] = bm
	return bm

func surface_of(mat: Material) -> String:
	if mat != null and mat.has_meta("surface"):
		return String(mat.get_meta("surface"))
	return "dust"

func make_body() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1   # layer 1: world
	body.collision_mask = 0
	return body

func nav_add_box(size: Vector3, xf: Transform3D) -> void:
	for v: Vector3 in box_mesh(size).get_faces():
		nav_faces.append(xf * v)

# The workhorse: a box with a transform. solid = collision, nav = recorded for the navmesh.
func add_box_xf(size: Vector3, xf: Transform3D, mat: Material, solid: bool = true, nav: bool = true, shadow: bool = true) -> Node3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box_mesh(size)
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder: Node3D = mi
	if solid:
		var body: StaticBody3D = make_body()
		body.set_meta("surface", surface_of(mat))
		body.transform = xf
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		body.add_child(mi)
		holder = body
	else:
		mi.transform = xf
	add_child(holder)
	if nav:
		nav_add_box(size, xf)
	return holder

func add_box(center: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, solid: bool = true, nav: bool = true, shadow: bool = true) -> Node3D:
	var xf: Transform3D = Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), center)
	return add_box_xf(size, xf, mat, solid, nav, shadow)

# Invisible-mesh collision volume (fence envelopes etc). Always paired with visible geometry.
func add_collider(center: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO, nav: bool = true) -> void:
	var xf: Transform3D = Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), center)
	var body: StaticBody3D = make_body()
	body.set_meta("surface", "metal")
	body.transform = xf
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	if nav:
		nav_add_box(size, xf)

# Triangular prism faces with winding fixed to Godot's convention (outward Plane normals).
func prism_faces(tri: Array[Vector3], ext: Vector3) -> PackedVector3Array:
	var p: Array[Vector3] = [tri[0], tri[1], tri[2], tri[0] + ext, tri[1] + ext, tri[2] + ext]
	var c: Vector3 = Vector3.ZERO
	for v: Vector3 in p:
		c += v
	c /= 6.0
	var order: Array = [[0, 1, 2], [3, 4, 5], [0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [2, 0, 3], [2, 3, 5]]
	var faces: PackedVector3Array = PackedVector3Array()
	for t: Array in order:
		var a: Vector3 = p[int(t[0])]
		var b: Vector3 = p[int(t[1])]
		var d: Vector3 = p[int(t[2])]
		if Plane(a, b, d).normal.dot((a + b + d) / 3.0 - c) < 0.0:
			var tmp: Vector3 = b
			b = d
			d = tmp
		faces.append(a)
		faces.append(b)
		faces.append(d)
	return faces

func mesh_from_faces(faces: PackedVector3Array) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for v: Vector3 in faces:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# Wedge / prism in world coordinates (ramps, chamfers, mounds). Convex collision.
func add_prism(tri: Array[Vector3], ext: Vector3, mat: Material, solid: bool = true, nav: bool = true) -> void:
	var faces: PackedVector3Array = prism_faces(tri, ext)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh_from_faces(faces)
	mi.material_override = mat
	if solid:
		var body: StaticBody3D = make_body()
		body.set_meta("surface", surface_of(mat))
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([tri[0], tri[1], tri[2], tri[0] + ext, tri[1] + ext, tri[2] + ext])
		cs.shape = shape
		body.add_child(cs)
		body.add_child(mi)
		add_child(body)
	else:
		add_child(mi)
	if nav:
		nav_faces.append_array(faces)

# Flat polygon slab (concave ok): pavements, islands. Top at top_y, `thick` metres deep.
func add_poly_slab(pts: PackedVector2Array, top_y: float, thick: float, mat: Material, nav: bool = true) -> void:
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	var faces: PackedVector3Array = PackedVector3Array()
	var body: StaticBody3D = make_body()
	body.set_meta("surface", surface_of(mat))
	for i in range(0, idx.size(), 3):
		var a: Vector2 = pts[idx[i]]
		var b: Vector2 = pts[idx[i + 1]]
		var c: Vector2 = pts[idx[i + 2]]
		var tri: Array[Vector3] = [Vector3(a.x, top_y, a.y), Vector3(b.x, top_y, b.y), Vector3(c.x, top_y, c.y)]
		var ext: Vector3 = Vector3(0.0, -thick, 0.0)
		faces.append_array(prism_faces(tri, ext))
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([tri[0], tri[1], tri[2], tri[0] + ext, tri[1] + ext, tri[2] + ext])
		cs.shape = shape
		body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh_from_faces(faces)
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	if nav:
		nav_faces.append_array(faces)

# Sloped kerb along the slab edge p0->p1 so capsules ride up a 0.14 m step instead of
# catching on it (a vertical step that low still reads as a wall to a capsule).
func add_chamfer(p0: Vector2, p1: Vector2, inside_pt: Vector2, h: float, run: float, mat: Material) -> void:
	var d: Vector2 = (p1 - p0).normalized()
	var out: Vector2 = Vector2(d.y, -d.x)
	if out.dot(inside_pt - (p0 + p1) * 0.5) > 0.0:
		out = -out
	var tri: Array[Vector3] = [
		Vector3(p0.x, h, p0.y),
		Vector3(p0.x, 0.0, p0.y),
		Vector3(p0.x + out.x * run, 0.0, p0.y + out.y * run)]
	add_prism(tri, Vector3(p1.x - p0.x, 0.0, p1.y - p0.y), mat)

# MultiMesh of identical boxes (window grids, pickets, cable segments): one draw call.
func add_multibox(size: Vector3, xforms: Array[Transform3D], mat: Material, shadow: bool = false) -> void:
	if xforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box_mesh(size)
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# Individually collidable thin bars (the shed's wire cage): bullets can pass between them.
func add_bars(size: Vector3, xforms: Array[Transform3D], mat: Material) -> void:
	add_multibox(size, xforms, mat, true)
	var body: StaticBody3D = make_body()
	body.set_meta("surface", "metal")
	for xf: Transform3D in xforms:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.transform = xf
		body.add_child(cs)
	add_child(body)

func basis_along(dir: Vector3) -> Basis:
	var d: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized()
	return Basis(d, Vector3.UP, d.cross(Vector3.UP))

# See-through fence from p0 to p1 (bars from p0.y up `height`). The collider envelope is one
# box so nothing can squeeze through, but its height never exceeds the visible bars.
func add_fence(p0: Vector3, p1: Vector3, height: float, gap: float, bar_mat: Material, post_mat: Material, collide: bool = true, collider_h: float = -1.0) -> void:
	var dir: Vector3 = p1 - p0
	var length: float = dir.length()
	var bas: Basis = basis_along(dir)
	var step: Vector3 = dir / length
	var bars: Array[Transform3D] = []
	var n: int = int(floorf(length / gap)) + 1
	for i in n:
		bars.append(Transform3D(bas, p0 + step * (float(i) * gap) + Vector3(0.0, height * 0.5, 0.0)))
	add_multibox(Vector3(0.035, height, 0.035), bars, bar_mat, false)
	var mid: Vector3 = (p0 + p1) * 0.5
	for ry: float in [0.12, height - 0.1]:
		add_box_xf(Vector3(length, 0.06, 0.05), Transform3D(bas, mid + Vector3(0.0, ry, 0.0)), post_mat, false, false, false)
	var posts: int = int(ceilf(length / 3.0))
	for i in posts + 1:
		var pp: Vector3 = p0 + step * minf(float(i) * 3.0, length)
		add_box_xf(Vector3(0.12, height + 0.35, 0.12), Transform3D(bas, pp + Vector3(0.0, (height + 0.35) * 0.5, 0.0)), post_mat, false, false, false)
	if collide:
		var ch: float = collider_h if collider_h > 0.0 else height
		var cxf: Transform3D = Transform3D(bas, mid + Vector3(0.0, p0.y + ch * 0.5, 0.0))
		var body: StaticBody3D = make_body()
		body.set_meta("surface", surface_of(bar_mat))
		body.transform = cxf
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(length, ch, 0.3)
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
		nav_add_box(Vector3(length, ch, 0.3), cxf)

# Drooping cable (power line / laundry line) as one MultiMesh of thin segments.
func add_cable(a: Vector3, b: Vector3, sag: float, thick: float, mat: Material) -> void:
	var segs: int = 14
	var xfs: Array[Transform3D] = []
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0) + Vector3(0.0, -sag * 4.0 * t0 * (1.0 - t0), 0.0)
		var p1: Vector3 = a.lerp(b, t1) + Vector3(0.0, -sag * 4.0 * t1 * (1.0 - t1), 0.0)
		var d: Vector3 = p1 - p0
		var seg_len: float = d.length()
		var bas: Basis = Basis.looking_at(d / seg_len, Vector3.UP).scaled(Vector3(1.0, 1.0, seg_len))
		xfs.append(Transform3D(bas, (p0 + p1) * 0.5))
	add_multibox(Vector3(thick, thick, 1.0), xfs, mat, false)

# ---------- vegetation ----------

func add_pine(pos: Vector3, h: float, mat: Material, trunk_mat: Material, yaw: float, solid: bool = true) -> void:
	add_box(pos + Vector3(0.0, 1.6, 0.0), Vector3(0.42, 3.2, 0.42), trunk_mat, Vector3.ZERO, solid, solid)
	var tiers: int = 4
	var th: float = (h - 2.4) * 0.38
	var step: float = (h - 2.4 - th) / float(tiers - 1)
	for i in tiers:
		var r: float = h * 0.17 * (1.0 - float(i) * 0.2)
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = r
		cone.height = th
		cone.radial_segments = 8
		cone.rings = 1
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = pos + Vector3(0.0, 2.4 + float(i) * step + th * 0.5, 0.0)
		mi.rotation.y = yaw + float(i) * 0.6
		add_child(mi)

func add_leafy(pos: Vector3, h: float, mat: Material, trunk_mat: Material, rng: RandomNumberGenerator, solid: bool = true) -> void:
	add_box(pos + Vector3(0.0, h * 0.4, 0.0), Vector3(0.5, h * 0.8, 0.5), trunk_mat, Vector3.ZERO, solid, solid)
	for i in 3:
		var r: float = h * rng.randf_range(0.30, 0.40)
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = r
		sph.height = r * 1.7
		sph.radial_segments = 9
		sph.rings = 5
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = sph
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var off: Vector3 = Vector3(rng.randf_range(-1.1, 1.1), 0.0, rng.randf_range(-1.1, 1.1)) if i > 0 else Vector3.ZERO
		mi.position = pos + Vector3(0.0, h * 0.85 + float(i) * 0.4, 0.0) + off
		add_child(mi)

# Visual-only bush (low dark sphere, no collision).
func add_bush(pos: Vector3, r: float, mat: Material) -> void:
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = r
	sph.height = r * 1.3
	sph.radial_segments = 8
	sph.rings = 4
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = sph
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0.0, r * 0.45, 0.0)
	add_child(mi)

# ---------- vehicles ----------

# Muted multi-box sedan, ~4.3 m long (local Z), 1.8 wide, one 1.4 m collider box.
func add_car(pos: Vector3, yaw_deg: float, color: Color) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var paint: StandardMaterial3D = flat(color, 0.35, 0.55)
	var glass: StandardMaterial3D = flat(Color(0.03, 0.04, 0.055), 0.12, 0.3)
	var dark: StandardMaterial3D = flat(Color(0.05, 0.05, 0.055), 0.8)
	var parts: Array = [
		[Vector3(1.78, 0.62, 4.3), Vector3(0.0, 0.55, 0.0), paint],
		[Vector3(1.6, 0.5, 2.2), Vector3(0.0, 1.1, 0.25), paint],
		[Vector3(1.62, 0.38, 2.0), Vector3(0.0, 1.1, 0.25), glass],
		[Vector3(1.82, 0.22, 0.14), Vector3(0.0, 0.34, 2.2), dark],
		[Vector3(1.82, 0.22, 0.14), Vector3(0.0, 0.34, -2.2), dark]]
	for p: Array in parts:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box_mesh(p[0] as Vector3)
		mi.material_override = p[2] as Material
		mi.position = p[1] as Vector3
		root.add_child(mi)
	var wheel: CylinderMesh = CylinderMesh.new()
	wheel.top_radius = 0.32
	wheel.bottom_radius = 0.32
	wheel.height = 0.24
	wheel.radial_segments = 10
	for sx: float in [-0.88, 0.88]:
		for sz: float in [-1.4, 1.4]:
			var w: MeshInstance3D = MeshInstance3D.new()
			w.mesh = wheel
			w.material_override = dark
			w.position = Vector3(sx, 0.32, sz)
			w.rotation_degrees.z = 90.0
			root.add_child(w)
	var body: StaticBody3D = make_body()
	body.set_meta("surface", "metal")
	body.position = Vector3(0.0, 0.7, 0.0)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.8, 1.4, 4.3)
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	nav_add_box(Vector3(1.8, 1.4, 4.3), Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0)), pos + Vector3(0.0, 0.7, 0.0)))

# Boxy white cargo van (~5.2 m), one 2.3 m collider. Local -Z is the cab.
func add_van(pos: Vector3, yaw_deg: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var paint: StandardMaterial3D = flat(Color(0.6, 0.61, 0.6), 0.5, 0.2)
	var rusty: StandardMaterial3D = flat(Color(0.34, 0.22, 0.16), 0.8, 0.3)
	var dark: StandardMaterial3D = flat(Color(0.05, 0.05, 0.055), 0.8)
	var glass: StandardMaterial3D = flat(Color(0.035, 0.045, 0.065), 0.15, 0.3)
	var parts: Array = [
		[Vector3(2.1, 1.75, 3.7), Vector3(0.0, 1.25, 0.65), paint],
		[Vector3(2.1, 1.05, 1.5), Vector3(0.0, 0.9, -1.9), paint],
		[Vector3(1.9, 0.5, 0.06), Vector3(0.0, 1.55, -2.62), glass],
		[Vector3(0.06, 0.45, 1.1), Vector3(1.05, 1.5, -1.9), glass],
		[Vector3(0.06, 0.45, 1.1), Vector3(-1.05, 1.5, -1.9), glass],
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
