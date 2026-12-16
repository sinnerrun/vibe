class_name ObjectKit
extends MapKit
# The node every placed object becomes: a MapKit in object-local space, so an asset builder can use
# all the MapKit helpers (boxes, wedges, fences, trees, cars...). Nav faces are collected in local
# space and transformed by global_transform when the level is assembled.

const MATERIALS: Array[String] = ["asphalt", "concrete", "plaster", "brick", "iron", "soil", "steel", "rust", "wood", "fabric"]

var uid: int = 0
var asset_id: String = ""
var for_editor: bool = false
var sc: Vector3 = Vector3.ONE
var collide: bool = true
var nav_on: bool = true
var missing: bool = false

func mat(name: String) -> Material:
	match name:
		"asphalt":
			return pbr("asphalt_02", 2.5, 0.36)
		"concrete":
			return pbr("brushed_concrete_04", 2.5)
		"plaster":
			return pbr("yellow_plaster", 3.5)
		"brick":
			return pbr("red_brick_floor", 1.6)
		"iron":
			return pbr("rusty_corrugated_iron", 1.5)
		"soil":
			return pbr("forest_ground_06", 3.0)
		"steel":
			return flat(Color(0.13, 0.14, 0.16), 0.55, 0.6)
		"rust":
			return flat(Color("4A2E25"), 0.8, 0.4)
		"wood":
			return flat(Color(0.2, 0.14, 0.09), 0.9)
		"fabric":
			return flat(Color(0.2, 0.22, 0.26), 0.95)
		"glass":
			return flat(Color(0.035, 0.045, 0.065), 0.15, 0.3)
	return flat(Color(0.5, 0.5, 0.5), 0.8)

# Box that honours the object's Collision / Navigation switches.
func obox(center: Vector3, size: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = true) -> Node3D:
	return add_box(center, size, material, rot_deg, collide, collide and nav_on, shadow)

# Decorative box: never collides, never part of the navmesh.
func dbox(center: Vector3, size: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = false) -> Node3D:
	return add_box(center, size, material, rot_deg, false, false, shadow)
