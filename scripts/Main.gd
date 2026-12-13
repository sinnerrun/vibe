class_name Main
extends Node3D

var player_scene: PackedScene = preload("res://scenes/Player.tscn")
var dummy_scene: PackedScene = preload("res://scenes/TargetDummy.tscn")

var nav_boxes: Array = []

# F11 toggles fullscreen (UI scales via canvas_items stretch, so any resolution works).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F11:
			var win: Window = get_window()
			win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _ready() -> void:
	setup_world_environment()
	setup_lighting()
	setup_level_geometry()
	bake_navigation()
	setup_spawn_and_entities()
	setup_hud()

func setup_world_environment() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()

	# Procedural Sky (Dark Blue Night)
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.04, 0.07, 0.16)
	sky_mat.sky_horizon_color = Color(0.12, 0.15, 0.24)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.05)
	sky_mat.ground_horizon_color = Color(0.08, 0.1, 0.18)

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	# Ambient, Glow, Fog, Tonemap
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.15, 0.2, 0.32)
	env.ambient_light_energy = 0.6

	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.15

	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.08, 0.15)
	env.fog_density = 0.006

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	world_env.environment = env
	add_child(world_env)

func setup_lighting() -> void:
	# Directional Moonlight (cool blue)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.light_color = Color(0.65, 0.75, 1.0)
	moon.light_energy = 0.8
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-50, 140, 0)
	add_child(moon)

	# Accent Lights (Warm OmniLights)
	create_accent_light(Vector3(0, 2.5, -6.5), Color(1.0, 0.7, 0.35), 2.2, 9.0)
	create_accent_light(Vector3(0, 1.1, -13.0), Color(1.0, 0.7, 0.35), 1.5, 6.0)
	create_accent_light(Vector3(18.0, 2.0, -7.0), Color(1.0, 0.65, 0.3), 2.5, 10.0)
	create_accent_light(Vector3(18.0, 3.5, -18.0), Color(1.0, 0.75, 0.4), 2.5, 12.0)
	create_accent_light(Vector3(-12.0, 2.2, -12.0), Color(0.3, 0.8, 1.0), 2.0, 8.0)

func create_accent_light(pos: Vector3, col: Color, energy: float, light_range: float) -> void:
	var omni: OmniLight3D = OmniLight3D.new()
	omni.position = pos
	omni.light_color = col
	omni.light_energy = energy
	omni.omni_range = light_range
	omni.shadow_enabled = true
	add_child(omni)


func setup_level_geometry() -> void:
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.18, 0.2, 0.24)
	floor_mat.roughness = 0.85

	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.13, 0.14, 0.17)
	wall_mat.roughness = 0.9

	var block_mat: StandardMaterial3D = StandardMaterial3D.new()
	block_mat.albedo_color = Color(0.25, 0.28, 0.32)
	block_mat.roughness = 0.65

	var tunnel_mat: StandardMaterial3D = StandardMaterial3D.new()
	tunnel_mat.albedo_color = Color(0.16, 0.17, 0.2)
	tunnel_mat.roughness = 0.7

	# Large Floor (70x70)
	create_csg_box(Vector3(0, -0.5, 0), Vector3(70, 1, 70), floor_mat)

	# Perimeter Walls (6m high)
	create_csg_box(Vector3(0, 3.0, -35.5), Vector3(72, 6, 1), wall_mat) # North
	create_csg_box(Vector3(0, 3.0, 35.5), Vector3(72, 6, 1), wall_mat)  # South
	create_csg_box(Vector3(-35.5, 3.0, 0), Vector3(1, 6, 70), wall_mat) # West
	create_csg_box(Vector3(35.5, 3.0, 0), Vector3(1, 6, 70), wall_mat)  # East

	# Cover Blocks
	create_csg_box(Vector3(-6.0, 0.75, 2.0), Vector3(3.0, 1.5, 1.0), block_mat)
	create_csg_box(Vector3(8.0, 1.0, -2.0), Vector3(4.0, 2.0, 1.0), block_mat)
	create_csg_box(Vector3(12.0, 0.6, 6.0), Vector3(2.5, 1.2, 2.5), block_mat)
	create_csg_box(Vector3(-14.0, 0.8, -10.0), Vector3(3.5, 1.6, 1.0), block_mat)

	# Elevated Platform (top at y = 2.0)
	create_csg_box(Vector3(18.0, 1.0, -18.0), Vector3(10.0, 2.0, 10.0), block_mat)

	# Ramp up to the platform (replaces the old staircase: 0.2 m steps are taller than a
	# capsule can step over, so players and enemies got stuck at the first step).
	# Slope rises 2.0 m over 5.0 m (~21.8 deg, well under the 45 deg floor limit).
	var ramp_angle: float = atan2(2.0, 5.0)
	var ramp_len: float = sqrt(2.0 * 2.0 + 5.0 * 5.0)
	var ramp_normal: Vector3 = Vector3(0.0, cos(ramp_angle), sin(ramp_angle))
	var ramp_center: Vector3 = Vector3(18.0, 1.0, -10.5) - ramp_normal * 0.2
	create_csg_box(ramp_center, Vector3(3.0, 0.4, ramp_len), block_mat, Vector3(rad_to_deg(ramp_angle), 0.0, 0.0))

	# Crouch Tunnel (Exact 1.3m clearance: floor y=0, roof bottom y=1.3)
	# Walls
	create_csg_box(Vector3(-1.25, 1.5, -13.0), Vector3(0.5, 3.0, 10.0), tunnel_mat)
	create_csg_box(Vector3(1.25, 1.5, -13.0), Vector3(0.5, 3.0, 10.0), tunnel_mat)
	# Ceiling: thickness 0.4, center y = 1.3 + 0.2 = 1.5
	create_csg_box(Vector3(0.0, 1.5, -13.0), Vector3(3.0, 0.4, 10.0), tunnel_mat)

# Two navmeshes baked straight from the box list (more reliable than parsing CSG nodes):
#  layer 1 "crawl": agent height 1.0, so the 1.3 m tunnel is walkable (Rusher, Spitter crawl)
#  layer 2 "heavy": radius 0.75 / height 2.5, excludes the tunnel (Brutes route around it)
func bake_navigation() -> void:
	add_nav_region(0.5, 1.0, 1)
	add_nav_region(0.75, 2.5, 2)

func add_nav_region(radius: float, height: float, layer_bits: int) -> void:
	var nav_mesh: NavigationMesh = NavigationMesh.new()
	nav_mesh.agent_radius = radius
	nav_mesh.agent_height = height
	nav_mesh.agent_max_climb = 0.25
	nav_mesh.agent_max_slope = 45.0
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	for entry: Array in nav_boxes:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = entry[1] as Vector3
		# add_faces (CPU triangles) instead of add_mesh, which would read meshes back from the GPU
		source.add_faces(bm.get_faces(), Transform3D(entry[2] as Basis, entry[0] as Vector3))
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = nav_mesh
	region.navigation_layers = layer_bits
	add_child(region)

func create_csg_box(pos: Vector3, box_size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var box: CSGBox3D = CSGBox3D.new()
	box.position = pos
	box.rotation_degrees = rot_deg
	box.size = box_size
	box.material = mat
	box.use_collision = true
	box.collision_layer = 1 # layer 1: world
	box.collision_mask = 0
	add_child(box)
	nav_boxes.append([pos, box_size, Basis.from_euler(rot_deg * PI / 180.0)])

func setup_spawn_and_entities() -> void:
	# Spawn Player
	var player: Player = player_scene.instantiate() as Player
	player.position = Vector3(0.0, 0.1, 14.0)
	add_child(player)

	# Horde director (replaces the old static target dummies)
	var spawner: EnemySpawner = EnemySpawner.new()
	add_child(spawner)

func spawn_dummy(pos: Vector3) -> void:
	var dummy: TargetDummy = dummy_scene.instantiate() as TargetDummy
	dummy.position = pos
	add_child(dummy)

func setup_hud() -> void:
	var hud_script: GDScript = preload("res://scripts/HUD.gd")
	var hud: HUD = HUD.new()
	hud.set_script(hud_script)
	add_child(hud)

	var stats_hud: StatsHUD = StatsHUD.new()
	add_child(stats_hud)

	var level_up: LevelUpUI = LevelUpUI.new()
	add_child(level_up)

	var game_over: GameOverUI = GameOverUI.new()
	add_child(game_over)
