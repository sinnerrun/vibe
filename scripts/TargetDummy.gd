class_name TargetDummy
extends StaticBody3D

@export var max_hp: float = 100.0

var current_hp: float = 100.0
var is_dead: bool = false

var body_mesh_instance: MeshInstance3D
var body_collision: CollisionShape3D
var head_body: StaticBody3D
var head_mesh_instance: MeshInstance3D
var head_collision: CollisionShape3D
var health_label: Label3D

var body_material: StandardMaterial3D
var head_material: StandardMaterial3D
var flash_tween: Tween

func _ready() -> void:
	collision_layer = (1 << 2) # layer 3: enemy
	collision_mask = 0
	current_hp = max_hp
	add_to_group("enemy")

	build_procedural_dummy()

func build_procedural_dummy() -> void:
	# Per-instance materials
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = Color(0.9, 0.35, 0.1)
	body_material.roughness = 0.5

	head_material = StandardMaterial3D.new()
	head_material.albedo_color = Color(0.95, 0.45, 0.15)
	head_material.roughness = 0.5

	# Body Collision & Mesh
	body_collision = CollisionShape3D.new()
	var cap_shape: CapsuleShape3D = CapsuleShape3D.new()
	cap_shape.radius = 0.4
	cap_shape.height = 1.8
	body_collision.shape = cap_shape
	body_collision.position = Vector3(0, 0.9, 0)
	add_child(body_collision)

	body_mesh_instance = MeshInstance3D.new()
	var cap_mesh: CapsuleMesh = CapsuleMesh.new()
	cap_mesh.radius = 0.4
	cap_mesh.height = 1.8
	body_mesh_instance.mesh = cap_mesh
	body_mesh_instance.material_override = body_material
	body_mesh_instance.position = Vector3(0, 0.9, 0)
	add_child(body_mesh_instance)

	# Head StaticBody3D (Layer 4: enemy_head)
	head_body = StaticBody3D.new()
	head_body.name = "Head"
	head_body.collision_layer = (1 << 3) # layer 4: enemy_head
	head_body.collision_mask = 0
	head_body.position = Vector3(0, 1.9, 0)
	add_child(head_body)

	# Forward damage calls on head directly to this dummy
	head_body.set_meta("target_dummy", self)

	head_collision = CollisionShape3D.new()
	var sphere_shape: SphereShape3D = SphereShape3D.new()
	sphere_shape.radius = 0.25
	head_collision.shape = sphere_shape
	head_body.add_child(head_collision)

	head_mesh_instance = MeshInstance3D.new()
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = 0.25
	sphere_mesh.height = 0.5
	head_mesh_instance.mesh = sphere_mesh
	head_mesh_instance.material_override = head_material
	head_body.add_child(head_mesh_instance)

	# Billboard Health Label
	health_label = Label3D.new()
	health_label.position = Vector3(0, 2.35, 0)
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_label.no_depth_test = true
	health_label.text = "100 / 100 HP"
	health_label.font_size = 28
	health_label.outline_size = 6
	health_label.modulate = Color(1.0, 1.0, 1.0)
	add_child(health_label)

func take_damage(amount: float, is_headshot: bool) -> void:
	if is_dead:
		return

	current_hp = maxf(0.0, current_hp - amount)
	update_health_label(is_headshot)
	play_hit_flash()

	if current_hp <= 0.0:
		die()

func update_health_label(is_headshot: bool) -> void:
	var hp_text: String = str(int(current_hp)) + " / " + str(int(max_hp)) + " HP"
	if is_headshot:
		hp_text += " [HEADSHOT!]"
	health_label.text = hp_text

func play_hit_flash() -> void:
	if flash_tween and flash_tween.is_running():
		flash_tween.kill()

	flash_tween = create_tween()
	body_material.emission_enabled = true
	body_material.emission = Color(1.0, 1.0, 1.0)
	body_material.emission_energy_multiplier = 2.5

	head_material.emission_enabled = true
	head_material.emission = Color(1.0, 1.0, 1.0)
	head_material.emission_energy_multiplier = 2.5

	flash_tween.tween_property(body_material, "emission_energy_multiplier", 0.0, 0.12)
	flash_tween.parallel().tween_property(head_material, "emission_energy_multiplier", 0.0, 0.12)
	flash_tween.tween_callback(func() -> void:
		body_material.emission_enabled = false
		head_material.emission_enabled = false
	)

func die() -> void:
	is_dead = true
	visible = false
	# TEMP until SoulOrbs exist: reward the run directly
	get_tree().call_group("run_stats", "on_enemy_killed", global_position)
	body_collision.set_deferred("disabled", true)
	head_collision.set_deferred("disabled", true)

	get_tree().create_timer(3.0).timeout.connect(respawn)

func respawn() -> void:
	current_hp = max_hp
	is_dead = false
	update_health_label(false)

	body_collision.set_deferred("disabled", false)
	head_collision.set_deferred("disabled", false)
	visible = true

	scale = Vector3.ZERO
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
