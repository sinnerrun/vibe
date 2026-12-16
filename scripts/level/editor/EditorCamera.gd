class_name EditorCamera
extends Node3D
# Editor camera. MMB drag = orbit, Shift+MMB = pan, wheel = zoom, RMB held = look around with
# WASD / Q / E to fly (Shift = fast). The camera orbits `pivot` at `distance`.

var camera: Camera3D
var pivot: Vector3 = Vector3(0.0, 1.0, 0.0)
var yaw: float = deg_to_rad(25.0)
var pitch: float = deg_to_rad(-35.0)
var distance: float = 22.0
var fly: bool = false
var _orbit: bool = false
var _pan: bool = false

func _ready() -> void:
	camera = Camera3D.new()
	camera.far = 2000.0
	camera.near = 0.1
	camera.fov = 70.0
	add_child(camera)
	camera.current = true
	apply()

func apply() -> void:
	var b: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0))
	camera.global_transform = Transform3D(b, pivot + b.z * distance)

func state() -> Dictionary:
	return {"pivot": pivot, "yaw": yaw, "pitch": pitch, "distance": distance}

func restore(d: Dictionary) -> void:
	if d.is_empty():
		return
	pivot = d["pivot"] as Vector3
	yaw = float(d["yaw"])
	pitch = float(d["pitch"])
	distance = float(d["distance"])
	apply()

func focus_on(aabb: AABB) -> void:
	pivot = aabb.get_center()
	distance = clampf(aabb.size.length() * 1.6, 4.0, 250.0)
	apply()

# Returns true when the event belongs to the camera (so the editor does not also use it).
func handle_event(e: InputEvent) -> bool:
	if e is InputEventMouseButton:
		var mb: InputEventMouseButton = e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_MIDDLE:
				_orbit = mb.pressed and not mb.shift_pressed
				_pan = mb.pressed and mb.shift_pressed
				return true
			MOUSE_BUTTON_RIGHT:
				fly = mb.pressed
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if fly else Input.MOUSE_MODE_VISIBLE
				return true
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					distance = maxf(1.5, distance * 0.88)
					apply()
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					distance = minf(400.0, distance * 1.14)
					apply()
				return true
	elif e is InputEventMouseMotion:
		var mm: InputEventMouseMotion = e as InputEventMouseMotion
		var b: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0))
		if _pan:
			pivot -= b.x * mm.relative.x * 0.0022 * distance
			pivot += b.y * mm.relative.y * 0.0022 * distance
			apply()
			return true
		if _orbit:
			yaw -= mm.relative.x * 0.005
			pitch = clampf(pitch - mm.relative.y * 0.005, -1.5, 1.5)
			apply()
			return true
		if fly:
			var eye: Vector3 = pivot + b.z * distance
			yaw -= mm.relative.x * 0.004
			pitch = clampf(pitch - mm.relative.y * 0.004, -1.5, 1.5)
			var nb: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0))
			pivot = eye - nb.z * distance
			apply()
			return true
	return false

func _process(delta: float) -> void:
	if not fly:
		return
	var b: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var dir: Vector3 = Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		dir -= b.z
	if Input.is_physical_key_pressed(KEY_S):
		dir += b.z
	if Input.is_physical_key_pressed(KEY_A):
		dir -= b.x
	if Input.is_physical_key_pressed(KEY_D):
		dir += b.x
	if Input.is_physical_key_pressed(KEY_E):
		dir += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q):
		dir -= Vector3.UP
	if dir != Vector3.ZERO:
		var speed: float = 14.0 * (3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
		pivot += dir.normalized() * speed * delta
		apply()
