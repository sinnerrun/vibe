class_name EditorGizmo
extends Node3D
# Transform gizmo: three axis arrows (move), cubes (scale) or rings (rotate), drawn on top of
# the scene at a constant on-screen size. Hit-testing is plain math against the mouse ray, so
# there are no physics bodies to manage.

const COLORS: Array[Color] = [Color(0.95, 0.25, 0.25), Color(0.3, 0.9, 0.3), Color(0.3, 0.5, 1.0)]
const HOVER: Color = Color(1.0, 0.92, 0.2)
const AXES: Array[String] = ["x", "y", "z"]

var tool: String = "move"
var axis_basis: Basis = Basis.IDENTITY
var unit: float = 1.0            # world size of the gizmo (kept constant on screen)
var hover: String = ""
var _parts: Dictionary = {}      # tool -> Array[Node3D] (one per axis)
var _mats: Array[StandardMaterial3D] = []

func _ready() -> void:
	for i in 3:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		m.render_priority = 100
		m.albedo_color = COLORS[i]
		_mats.append(m)
	_parts["move"] = []
	_parts["scale"] = []
	_parts["rotate"] = []
	for i in 3:
		(_parts["move"] as Array).append(make_arrow(i))
		(_parts["scale"] as Array).append(make_scale_handle(i))
		(_parts["rotate"] as Array).append(make_ring(i))
	set_tool("move")

# Local basis that makes the axis-i handle (built along +Y) point along gizmo axis i.
func axis_rot(i: int) -> Basis:
	if i == 0:
		return Basis(Vector3(0, 0, 1), -PI * 0.5)
	if i == 2:
		return Basis(Vector3(1, 0, 0), PI * 0.5)
	return Basis.IDENTITY

func add_mesh(parent: Node3D, mesh: Mesh, i: int, pos: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mats[i]
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func make_arrow(i: int) -> Node3D:
	var n: Node3D = Node3D.new()
	n.basis = axis_rot(i)
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = 0.025
	shaft.bottom_radius = 0.025
	shaft.height = 0.85
	shaft.radial_segments = 8
	add_mesh(n, shaft, i, Vector3(0, 0.425, 0))
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.09
	cone.height = 0.25
	cone.radial_segments = 10
	add_mesh(n, cone, i, Vector3(0, 0.97, 0))
	add_child(n)
	return n

func make_scale_handle(i: int) -> Node3D:
	var n: Node3D = Node3D.new()
	n.basis = axis_rot(i)
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = 0.02
	shaft.bottom_radius = 0.02
	shaft.height = 0.85
	shaft.radial_segments = 8
	add_mesh(n, shaft, i, Vector3(0, 0.425, 0))
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3(0.14, 0.14, 0.14)
	add_mesh(n, cube, i, Vector3(0, 0.95, 0))
	add_child(n)
	return n

func make_ring(i: int) -> Node3D:
	var n: Node3D = Node3D.new()
	n.basis = axis_rot(i)
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.97
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 6
	add_mesh(n, ring, i, Vector3.ZERO)
	add_child(n)
	return n

func set_tool(t: String) -> void:
	tool = t
	for k: String in _parts.keys():
		for n: Node3D in _parts[k] as Array:
			n.visible = (k == t)

func set_hover(h: String) -> void:
	hover = h
	for i in 3:
		_mats[i].albedo_color = HOVER if AXES[i] == h else COLORS[i]

# Place at `pivot`, oriented to `b`, sized so it stays ~constant on screen.
func place(pivot: Vector3, b: Basis, cam: Camera3D) -> void:
	axis_basis = b.orthonormalized()
	unit = maxf(0.2, cam.global_position.distance_to(pivot) * 0.14)
	global_transform = Transform3D(axis_basis * Basis.from_scale(Vector3.ONE * unit), pivot)

func axis_dir(h: String) -> Vector3:
	return axis_basis[AXES.find(h)].normalized()

# Returns "x" / "y" / "z" for the handle under the mouse ray, "" for none.
func hit_test(ray_o: Vector3, ray_d: Vector3) -> String:
	var pivot: Vector3 = global_position
	var best: String = ""
	var best_t: float = INF
	for i in 3:
		var a: Vector3 = axis_basis[i].normalized()
		if tool == "rotate":
			var plane: Plane = Plane(a, a.dot(pivot))
			var p: Variant = plane.intersects_ray(ray_o, ray_d)
			if p == null:
				continue
			var hp: Vector3 = p as Vector3
			if absf(hp.distance_to(pivot) - unit) < unit * 0.11:
				var t: float = ray_o.distance_to(hp)
				if t < best_t:
					best_t = t
					best = AXES[i]
		else:
			var r: Dictionary = closest_on_axis(pivot, a, ray_o, ray_d)
			var s: float = float(r["s"])
			if s > unit * 0.1 and s < unit * 1.2 and float(r["dist"]) < unit * 0.1:
				var t2: float = float(r["t"])
				if t2 < best_t:
					best_t = t2
					best = AXES[i]
	return best

# Closest approach between the axis line (origin o, direction a) and the mouse ray.
# s = distance along the axis, t = distance along the ray, dist = gap between the two lines.
static func closest_on_axis(o: Vector3, a: Vector3, ray_o: Vector3, ray_d: Vector3) -> Dictionary:
	var w: Vector3 = o - ray_o
	var b: float = a.dot(ray_d)
	var d: float = a.dot(w)
	var e: float = ray_d.dot(w)
	var denom: float = 1.0 - b * b
	var s: float = 0.0
	var t: float = 0.0
	if denom > 0.0001:
		s = (b * e - d) / denom
		t = (e - b * d) / denom
	else:
		t = e
	var p1: Vector3 = o + a * s
	var p2: Vector3 = ray_o + ray_d * t
	return {"s": s, "t": t, "dist": p1.distance_to(p2)}
