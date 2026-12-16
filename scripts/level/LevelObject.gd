class_name LevelObject
extends Resource
# One placed object in a level. Stored as a native Resource inside LevelData (.tres).
# Position + rotation drive the node transform; scale is NOT a node scale: it is handed to the
# asset's builder, which sizes its geometry and collision with it (Godot physics does not like
# scaled collision shapes). Children (parent_uid) inherit position/rotation only.

@export var uid: int = 0
@export var asset_id: String = ""
@export var object_name: String = ""
@export var parent_uid: int = 0              # 0 = top level
@export var position: Vector3 = Vector3.ZERO
@export var rotation_deg: Vector3 = Vector3.ZERO
@export var scale: Vector3 = Vector3.ONE
@export var props: Dictionary = {}
@export var locked: bool = false

func make_transform() -> Transform3D:
	return Transform3D(Basis.from_euler(rotation_deg * (PI / 180.0)), position)

func set_from_transform(xf: Transform3D) -> void:
	position = xf.origin
	rotation_deg = xf.basis.orthonormalized().get_euler() * (180.0 / PI)

func copy() -> LevelObject:
	var o: LevelObject = LevelObject.new()
	o.uid = uid
	o.asset_id = asset_id
	o.object_name = object_name
	o.parent_uid = parent_uid
	o.position = position
	o.rotation_deg = rotation_deg
	o.scale = scale
	o.props = props.duplicate(true)
	o.locked = locked
	return o
