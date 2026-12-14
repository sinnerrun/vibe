class_name Main
extends Node3D

var player_scene: PackedScene = preload("res://scenes/Player.tscn")
var dummy_scene: PackedScene = preload("res://scenes/TargetDummy.tscn")

var map: Map1

# Ambient #121722 x 2.0 was the M9 look. #1B2232 is brighter per unit, so 1.7 gives the
# "slight lift" the M10 spec asks for (the spec's literal 0.65 would have darkened the map).
const AMBIENT_ENERGY: float = 1.7
const MOON_ENERGY: float = 0.45

# F11 toggles fullscreen (saved in the options; UI scales via canvas_items stretch).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F11:
			SaveManager.set_setting("fullscreen", not bool(SaveManager.get_setting("fullscreen")))
			SaveManager.apply_window()

func _ready() -> void:
	setup_world_environment()
	setup_lighting()
	setup_level_geometry()
	bake_navigation()
	setup_spawn_and_entities()
	setup_hud()

# Evening / deep twilight: overcast slate-indigo sky, #1B2232 ambient (lifted from #121722 in
# M10 so sedans and the tree belt stay readable), #121722 fog, cold skylight.
static func add_environment(parent: Node3D) -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()

	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.045, 0.06, 0.11)
	sky_mat.sky_horizon_color = Color(0.13, 0.15, 0.23)
	sky_mat.ground_horizon_color = Color(0.1, 0.12, 0.19)
	sky_mat.ground_bottom_color = Color(0.03, 0.035, 0.06)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("1B2232")
	env.ambient_light_energy = AMBIENT_ENERGY

	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.15

	env.fog_enabled = true
	env.fog_light_color = Color("121722")
	env.fog_density = 0.010

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	world_env.environment = env
	parent.add_child(world_env)

	var sky_light: DirectionalLight3D = DirectionalLight3D.new()
	sky_light.light_color = Color(0.55, 0.65, 0.95)
	sky_light.light_energy = MOON_ENERGY
	sky_light.shadow_enabled = true
	sky_light.rotation_degrees = Vector3(-50, 140, 0)
	parent.add_child(sky_light)

func setup_world_environment() -> void:
	add_environment(self)

func setup_lighting() -> void:
	pass   # moonlight lives in add_environment now

func setup_level_geometry() -> void:
	map = Map1.new()
	map.name = "Map1"
	add_child(map)
	map.build()

# Two navmeshes baked from the map's collision faces (no scene parsing):
#  layer 1 "crawl": agent height 1.0, so 1.3 m gaps (pipe rack) are passable (Rusher, Spitter)
#  layer 2 "heavy": radius 0.75 / height 2.5, excludes them (Brutes route around)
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
	source.add_faces(map.nav_faces, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = nav_mesh
	region.navigation_layers = layer_bits
	add_child(region)

func setup_spawn_and_entities() -> void:
	var player: Player = player_scene.instantiate() as Player
	player.position = Map1.PLAYER_SPAWN
	add_child(player)

	# Horde director: spawns at the map's spawn points (arki tunnels + boundary lines)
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

	var pause: PauseUI = PauseUI.new()
	add_child(pause)
