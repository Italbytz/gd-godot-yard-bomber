class_name ArenaView3D
extends Node3D
## 2.5D-Präsentation mit Kenney-Assets (CC0). Liest nur den Zustand der Simulation. 1 Zelle = 1 Einheit, y ist oben.

const CELL := SimConstants.CELL_SIZE
const PLATFORMER_DIR := "res://assets/models/platformer/"
const CHARACTER_MODELS := ["oozi", "oobi", "oopi", "oodi", "oopi", "oodi", "oozi", "oobi"]
const WALL_SCENE := preload("res://assets/models/mini-dungeon/wall.glb")
const TRAP_SCENE := preload("res://assets/models/mini-dungeon/trap.glb")
const BOX_SCENE := preload("res://assets/models/mini-dungeon/barrel.glb")
const BOMB_SCENE := preload("res://assets/models/custom_bomb.glb")
const FLOOR_SCENE := preload("res://assets/models/mini-dungeon/floor.glb")
const PORTAL_VORTEX_SHADER := preload("res://assets/shaders/portal_vortex.gdshader")
const SHOCKWAVE_SHADER := preload("res://assets/shaders/explosion_shockwave.gdshader")
const NEBULA_BACKDROP_SHADER := preload("res://assets/shaders/nebula_backdrop.gdshader")
const PLAYER_COLORS: Array[Color] = [
	Color("e8504a"), Color("4a90e8"), Color("5bc45b"), Color("e8c84a"),
	Color("b06ae0"), Color("e88a4a"), Color("4ac8c8"), Color("d0d0d0"),
]
const EXTRA_MODELS := {
	SimExtra.Type.POWER: "res://assets/models/mini-dungeon/weapon-sword.glb",
	SimExtra.Type.BOMB: "res://assets/models/mini-dungeon/pot.glb",
	SimExtra.Type.SKATEBOARD: "res://assets/models/mini-dungeon/coin.glb",
	SimExtra.Type.KICK: "res://assets/models/mini-dungeon/weapon-spear.glb",
	SimExtra.Type.GLOVE: "res://assets/models/mini-dungeon/shield-round.glb",
	SimExtra.Type.OVERDRIVE: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.REVERSE: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.AUTOBOMB: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.PIERCE_BOMB: "res://assets/models/mini-dungeon/weapon-spear.glb",
	SimExtra.Type.LINE_BOMB: "res://assets/models/mini-dungeon/pot.glb",
	SimExtra.Type.FULL_FIRE: "res://assets/models/mini-dungeon/weapon-sword.glb",
	SimExtra.Type.SHIELD: "res://assets/models/mini-dungeon/shield-round.glb",
	SimExtra.Type.SLOW: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.NO_BOMB: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.SHORT_FUSE: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.WEAK_FLAME: "res://assets/models/mini-dungeon/potion.glb",
	SimExtra.Type.REMOTE_CONTROL: "res://assets/models/mini-dungeon/weapon-spear.glb",
	SimExtra.Type.BLACKOUT: "res://assets/models/mini-dungeon/potion.glb",
}
const EXTRA_TEXTURES := {
	SimExtra.Type.POWER: "res://assets/textures/drops/token_power.png",
	SimExtra.Type.BOMB: "res://assets/textures/drops/token_bomb.png",
	SimExtra.Type.SKATEBOARD: "res://assets/textures/drops/token_skate.png",
	SimExtra.Type.KICK: "res://assets/textures/drops/token_kick.png",
	SimExtra.Type.GLOVE: "res://assets/textures/drops/token_glove.png",
	SimExtra.Type.OVERDRIVE: "res://assets/textures/drops/token_overdrive.png",
	SimExtra.Type.REVERSE: "res://assets/textures/drops/token_reverse.png",
	SimExtra.Type.AUTOBOMB: "res://assets/textures/drops/token_autobomb.png",
	SimExtra.Type.PIERCE_BOMB: "res://assets/textures/drops/token_pierce.png",
	SimExtra.Type.LINE_BOMB: "res://assets/textures/drops/token_line_bomb.png",
	SimExtra.Type.FULL_FIRE: "res://assets/textures/drops/token_full_fire.png",
	SimExtra.Type.SHIELD: "res://assets/textures/drops/token_shield.png",
	SimExtra.Type.SLOW: "res://assets/textures/drops/token_slow.png",
	SimExtra.Type.NO_BOMB: "res://assets/textures/drops/token_no_bomb.png",
	SimExtra.Type.SHORT_FUSE: "res://assets/textures/drops/token_short_fuse.png",
	SimExtra.Type.WEAK_FLAME: "res://assets/textures/drops/token_weak_flame.png",
	SimExtra.Type.REMOTE_CONTROL: "res://assets/textures/drops/token_remote.png",
	SimExtra.Type.BLACKOUT: "res://assets/textures/drops/token_blackout.png",
}
const EXTRA_COLORS := {
	SimExtra.Type.POWER: Color("ff7043"), SimExtra.Type.BOMB: Color("90a4ae"),
	SimExtra.Type.SKATEBOARD: Color("66bb6a"), SimExtra.Type.KICK: Color("42a5f5"),
	SimExtra.Type.GLOVE: Color("ab47bc"), SimExtra.Type.OVERDRIVE: Color("ffee58"),
	SimExtra.Type.REVERSE: Color("8d6e63"), SimExtra.Type.AUTOBOMB: Color("ec407a"),
	SimExtra.Type.PIERCE_BOMB: Color("ff5252"), SimExtra.Type.LINE_BOMB: Color("26c6da"),
	SimExtra.Type.FULL_FIRE: Color("ffd54f"), SimExtra.Type.SHIELD: Color("29b6f6"),
	SimExtra.Type.SLOW: Color("78909c"), SimExtra.Type.NO_BOMB: Color("ef5350"),
	SimExtra.Type.SHORT_FUSE: Color("ffa726"), SimExtra.Type.WEAK_FLAME: Color("ba68c8"),
	SimExtra.Type.REMOTE_CONTROL: Color("ff1744"),
	SimExtra.Type.BLACKOUT: Color("5c6bc0"),
}
const EXTRA_LETTERS := {
	SimExtra.Type.POWER: "P", SimExtra.Type.BOMB: "B", SimExtra.Type.SKATEBOARD: "S",
	SimExtra.Type.KICK: "K", SimExtra.Type.GLOVE: "G",
	SimExtra.Type.OVERDRIVE: "O", SimExtra.Type.REVERSE: "R", SimExtra.Type.AUTOBOMB: "A",
	SimExtra.Type.PIERCE_BOMB: "X", SimExtra.Type.LINE_BOMB: "L",
	SimExtra.Type.FULL_FIRE: "F", SimExtra.Type.SHIELD: "V",
	SimExtra.Type.SLOW: "T", SimExtra.Type.NO_BOMB: "N",
	SimExtra.Type.SHORT_FUSE: "Z", SimExtra.Type.WEAK_FLAME: "W",
	SimExtra.Type.REMOTE_CONTROL: "D",
	SimExtra.Type.BLACKOUT: "N",
}
const EXTRA_I18N_KEYS := {
	SimExtra.Type.POWER: "PICKUP_POWER",
	SimExtra.Type.BOMB: "PICKUP_BOMB",
	SimExtra.Type.SKATEBOARD: "PICKUP_SKATE",
	SimExtra.Type.KICK: "PICKUP_KICK",
	SimExtra.Type.GLOVE: "PICKUP_GLOVE",
	SimExtra.Type.OVERDRIVE: "PICKUP_OVERDRIVE",
	SimExtra.Type.REVERSE: "PICKUP_REVERSE",
	SimExtra.Type.AUTOBOMB: "PICKUP_AUTOBOMB",
}
const EXTRA_FALLBACK_LABELS := {
	SimExtra.Type.PIERCE_BOMB: "DURCHSCHLAG!",
	SimExtra.Type.LINE_BOMB: "BOMBENREIHE!",
	SimExtra.Type.FULL_FIRE: "MAX FLAMME!",
	SimExtra.Type.SHIELD: "SCHUTZSCHILD!",
	SimExtra.Type.SLOW: "SCHLEICHEN!",
	SimExtra.Type.NO_BOMB: "LADEHEMMUNG!",
	SimExtra.Type.SHORT_FUSE: "KURZE LUNTE!",
	SimExtra.Type.WEAK_FLAME: "MINIFLAMME!",
	SimExtra.Type.REMOTE_CONTROL: "FERNZÜNDER!",
	SimExtra.Type.BLACKOUT: "BLACKOUT!",
}

const DISEASES: Array[int] = [
	SimExtra.Type.OVERDRIVE, SimExtra.Type.REVERSE, SimExtra.Type.AUTOBOMB,
	SimExtra.Type.SLOW, SimExtra.Type.NO_BOMB, SimExtra.Type.SHORT_FUSE, SimExtra.Type.WEAK_FLAME,
	SimExtra.Type.BLACKOUT,
]

var world: SimWorld

var _static_root: Node3D
var _boxes: Dictionary = {}
var _walls: Dictionary = {}
var _tile_roots: Dictionary = {}
var _observer: Node3D
var _bombs: Dictionary = {}
var _extras: Dictionary = {}
var _flames: Dictionary = {}
var _players: Dictionary = {}
var _walk_phase: Dictionary = {}
var _scorch_marks: Dictionary = {}
var _scorch_material: StandardMaterial3D
var _time := 0.0
var _intro_active := false
var _intro_elapsed := 0.0
var _intro_duration := 0.9

var _wall_mesh := BoxMesh.new()
var _box_mesh := BoxMesh.new()
var _bomb_mesh := SphereMesh.new()
var _slab_mesh := BoxMesh.new()
var _materials: Dictionary = {}
var _effects := Effects3D.new()
var _light: DirectionalLight3D
var _env: Environment
var _backdrop: MeshInstance3D
var _backdrop_mat: StandardMaterial3D
var _backdrop_shader_mat: ShaderMaterial
var _backdrop_flash: float = 0.0
var _theme_id: String = "classic"

const BLACKOUT_BACKDROP := {
	"base_color": Color(0.015, 0.02, 0.045),
	"nebula_a": Color(0.04, 0.11, 0.22),
	"nebula_b": Color(0.14, 0.04, 0.20),
	"ribbon_color": Color(0.10, 0.35, 0.60),
	"star_color": Color(0.75, 0.86, 1.0),
	"nebula_gain": 1.0,
	"ribbon_gain": 0.25,
	"star_gain": 0.85,
	"speed": 1.0,
}

const THEMES := {
	"classic": {
		"floor_color": Color.WHITE,
		"floor_texture": "res://assets/textures/tiles/tile_floor.png",
		"sky_texture": "res://assets/textures/sky/sky_clouds.png",
		"wall_scene": "",
		"box_scene": "",
		"light_color": Color.WHITE,
		"light_energy": 1.0,
		"ambient_color": Color(0.75, 0.75, 0.85),
		"ambient_energy": 0.9,
		"bg_color": Color("1b1b24"),
		"glow_intensity": 0.8,
		"glow_bloom": 0.1,
		"arrow_emission": Color("ff9922"),
		"trap_emission": Color("cc2266"),
		"wall_tint": Color.WHITE,
		"box_tint": Color.WHITE,
	},
	"kingston_yard": {
		"floor_color": Color.WHITE,
		"floor_texture": "res://assets/textures/tiles/tile_floor_kingston_yard.png",
		"sky_texture": "res://assets/textures/sky/sky_kingston_yard.png",
		"wall_scene": "res://assets/models/themes/negril_palm_wall.glb",
		"box_scene": "res://assets/models/themes/negril_rum_barrel.glb",
		"box_scale": 1.0,
		"light_color": Color(1.0, 0.92, 0.74),
		"light_energy": 1.35,
		"ambient_color": Color(0.82, 0.78, 0.66),
		"ambient_energy": 1.05,
		"bg_color": Color("182824"),
		"glow_intensity": 0.65,
		"glow_bloom": 0.12,
		"arrow_emission": Color(1.0, 0.82, 0.05),
		"trap_emission": Color(0.0, 0.85, 0.30),
		"wall_tint": Color.WHITE,
		"box_tint": Color.WHITE,
		"slab_tint": Color(0.76, 0.62, 0.40),
	},
	"soundsystem_yard": {
		"floor_color": Color.WHITE,
		"floor_texture": "res://assets/textures/tiles/tile_floor_soundsystem_yard.png",
		"sky_texture": "res://assets/textures/sky/sky_soundsystem_yard.png",
		"wall_scene": "",
		"wall_accent_scene": "res://assets/models/themes/kingston_speaker_wall.glb",
		"box_scene": "res://assets/models/themes/kingston_vinyl_crate.glb",
		"box_scale": 1.0,
		"light_color": Color(1.0, 0.80, 0.54),
		"light_energy": 1.25,
		"ambient_color": Color(0.62, 0.48, 0.40),
		"ambient_energy": 1.05,
		"bg_color": Color("1a141e"),
		"glow_intensity": 0.9,
		"glow_bloom": 0.18,
		"arrow_emission": Color(1.0, 0.55, 0.10),
		"trap_emission": Color(0.95, 0.22, 0.35),
		"wall_tint": Color(0.28, 0.25, 0.28),
		"box_tint": Color.WHITE,
		"slab_tint": Color(0.24, 0.20, 0.22),
		"backdrop_shader": {
			"base_color": Color(0.045, 0.022, 0.035),
			"nebula_a": Color(0.24, 0.09, 0.04),
			"nebula_b": Color(0.16, 0.04, 0.18),
			"ribbon_color": Color(0.75, 0.38, 0.10),
			"star_color": Color(1.0, 0.85, 0.6),
			"nebula_gain": 0.90,
			"ribbon_gain": 0.22,
			"star_gain": 0.0,
			"speed": 0.85,
		},
	},
	"cyber_neon": {
		"floor_color": Color(0.75, 0.78, 0.90),
		"floor_texture": "res://assets/textures/tiles/tile_floor_cyber_neon.png",
		"sky_texture": "res://assets/textures/sky/sky_cyber_neon.png",
		"wall_scene": "",
		"wall_accent_scene": "res://assets/models/themes/shibuya_vending_wall.glb",
		"box_scene": "res://assets/models/themes/shibuya_lantern_crate.glb",
		"box_scale": 1.0,
		"light_color": Color(0.68, 0.52, 0.95),
		"light_energy": 1.05,
		"ambient_color": Color(0.24, 0.20, 0.52),
		"ambient_energy": 1.0,
		"bg_color": Color("070816"),
		"glow_intensity": 0.85,
		"glow_bloom": 0.14,
		"arrow_emission": Color(0.0, 0.78, 0.85),
		"trap_emission": Color(0.85, 0.14, 0.60),
		"wall_tint": Color(0.22, 0.28, 0.56),
		"wall_emission": Color(0.20, 0.14, 0.48),
		"box_tint": Color.WHITE,
		"slab_tint": Color(0.12, 0.14, 0.26),
		"backdrop_shader": {
			"base_color": Color(0.02, 0.022, 0.065),
			"nebula_a": Color(0.03, 0.22, 0.34),
			"nebula_b": Color(0.26, 0.04, 0.24),
			"ribbon_color": Color(0.15, 0.72, 0.92),
			"star_color": Color(0.80, 0.92, 1.0),
			"nebula_gain": 0.95,
			"ribbon_gain": 0.28,
			"star_gain": 0.55,
			"speed": 1.15,
		},
	},
}

var effects: Effects3D:
	get: return _effects


func player_world_pos(player_id: int) -> Vector3:
	if world != null and world.players.has(player_id):
		return _world_pos(Vector2(world.players[player_id].pos))
	return Vector3.ZERO


func _ready() -> void:
	_wall_mesh.size = Vector3(1, 0.6, 1)
	_box_mesh.size = Vector3(0.88, 0.88, 0.88)
	_bomb_mesh.radius = 0.36
	_bomb_mesh.height = 0.72
	_slab_mesh.size = Vector3(1.002, 0.50, 1.002)
	_setup_environment()


func _setup_environment() -> void:
	var camera := Camera3D.new()
	camera.fov = 45.0
	camera.current = true
	add_child(camera)
	var center := Vector3(SimConstants.GRID_WIDTH / 2.0, 0.0, SimConstants.GRID_HEIGHT / 2.0)
	var pitch := deg_to_rad(78.0)
	camera.position = center + Vector3(0, sin(pitch), cos(pitch)) * 17.5
	camera.rotation.x = -pitch
	add_child(_effects)
	_effects.attach_camera(camera)
	_light = DirectionalLight3D.new()
	_light.rotation_degrees = Vector3(-60, -30, 0)
	_light.shadow_enabled = true
	add_child(_light)
	_env = Environment.new()
	var sky_tex := load("res://assets/textures/sky/sky_clouds.png") as Texture2D
	if sky_tex != null:
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = sky_tex
		var sky := Sky.new()
		sky.sky_material = sky_mat
		_env.background_mode = Environment.BG_SKY
		_env.sky = sky
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_env.ambient_light_sky_contribution = 0.5
		_env.ambient_light_energy = 0.9
	else:
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color("1b1b24")
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.75, 0.75, 0.85)
		_env.ambient_light_energy = 0.7
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_bloom = 0.1
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	var backdrop_quad := QuadMesh.new()
	backdrop_quad.size = Vector2(58.0, 34.0)
	_backdrop_mat = StandardMaterial3D.new()
	_backdrop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_backdrop_mat.albedo_color = Color(0.62, 0.62, 0.66)
	backdrop_quad.material = _backdrop_mat
	_backdrop = MeshInstance3D.new()
	_backdrop.name = "Backdrop"
	_backdrop.mesh = backdrop_quad
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cam_forward := Vector3(0.0, -sin(pitch), -cos(pitch))
	_backdrop.position = camera.position + cam_forward * 34.0
	_backdrop.rotation.x = -pitch
	add_child(_backdrop)

	_apply_theme_to_environment()


func bind(p_world: SimWorld) -> void:
	world = p_world
	_walk_phase.clear()
	_connect_effects()
	if _observer != null:
		_observer.queue_free()
		_observer = null
	for dict: Dictionary in [_bombs, _extras, _flames, _players]:
		for node: Node in dict.values():
			node.queue_free()
		dict.clear()
	_rebuild_board()
	for id: int in world.players:
		_players[id] = _make_player(id)
	visible = true


func _rebuild_board() -> void:
	_scorch_marks.clear()
	if _static_root != null:
		_static_root.queue_free()
	for dict: Dictionary in [_boxes, _walls, _tile_roots]:
		for node: Node in dict.values():
			node.queue_free()
		dict.clear()
	_static_root = Node3D.new()
	add_child(_static_root)
	if world != null:
		_build_board()
	_center_camera_on_board()


func _center_camera_on_board() -> void:
	if world == null or _effects.camera == null:
		return
	var min_x := world.board.width
	var max_x := -1
	var min_y := world.board.height
	var max_y := -1
	for y in world.board.height:
		for x in world.board.width:
			if world.board.get_tile(Vector2i(x, y)) != SimTile.Type.NONE:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
	var center := Vector3(SimConstants.GRID_WIDTH / 2.0, 0.0, SimConstants.GRID_HEIGHT / 2.0)
	if max_x >= min_x and max_y >= min_y:
		center = Vector3((min_x + max_x + 1) * 0.5, 0.0, (min_y + max_y + 1) * 0.5)
	var pitch := deg_to_rad(78.0)
	var cam_pos := center + Vector3(0, sin(pitch), cos(pitch)) * 17.5
	_effects.set_camera_base(cam_pos)


func _connect_effects() -> void:
	world.bomb_exploded.connect(func(_b: SimBomb, e: SimExplosion) -> void:
		var listener := _nearest_player_cell(e.origin)
		_effects.explosion(e.cells, e.origin, listener)
		_spawn_shockwave(e.origin, e.cells.size())
		_backdrop_flash = minf(1.0, _backdrop_flash + 0.35 + 0.04 * e.cells.size())
		for cell in e.cells:
			_add_scorch_mark(cell)
	)
	world.box_destroyed.connect(func(c: Vector2i) -> void: _effects.box_break(c))
	world.bomb_placed.connect(func(b: SimBomb) -> void: _effects.bomb_placed(_world_pos(Vector2(b.pos))))
	world.bomb_trapped.connect(func(b: SimBomb) -> void: _effects.trap_sprung(b.cell))
	world.tile_vanishing.connect(func(c: Vector2i) -> void: _effects.tile_drop(c))
	world.extra_collected.connect(func(id: int, type: int) -> void:
		var player: SimPlayer = world.players[id]
		var color: Color = EXTRA_COLORS.get(type, Color.WHITE)
		var ppos := _world_pos(Vector2(player.pos))
		_effects.pickup(ppos, color)
		var key: String = EXTRA_I18N_KEYS.get(type, "")
		var txt := I18n.text(key) if not key.is_empty() else str(EXTRA_FALLBACK_LABELS.get(type, ""))
		if not txt.is_empty():
			var text_color: Color = Color("e040fb") if type in DISEASES else color.lightened(0.25)
			_effects.pickup_text(ppos, txt, text_color)
	)
	world.player_died.connect(func(id: int, _k: int) -> void:
		var player: SimPlayer = world.players[id]
		_effects.death(_world_pos(Vector2(player.pos)), PLAYER_COLORS[(id - 1) % PLAYER_COLORS.size()])
		_play_death_animation(id)
	)
	world.blackout_changed.connect(func(active: bool) -> void:
		set_blackout_fx(_base_blackout or active)
	)
	world.bomb_kicked.connect(func(b: SimBomb) -> void:
		var pid := _nearest_player_id(b.cell)
		_trigger_player_action(pid, "attack-kick-right")
	)
	world.bomb_thrown.connect(func(b: SimBomb) -> void:
		var pid := _nearest_player_id(b.cell)
		_trigger_player_action(pid, "holding-both")
	)


func _nearest_player_id(cell: Vector2i) -> int:
	if world == null:
		return -1
	var best_dist := 9999.0
	var best_id := -1
	for id: int in world.players:
		var p: SimPlayer = world.players[id]
		if not p.alive:
			continue
		var dist := cell.distance_to(p.cell)
		if dist < best_dist:
			best_dist = dist
			best_id = id
	return best_id


func _trigger_player_action(id: int, anim_name: String) -> void:
	if not _players.has(id):
		return
	var node: Node3D = _players[id]
	var anims := _animation_player(node)
	if anims != null and anims.has_animation(anim_name):
		anims.play(anim_name)
		anims.queue("idle")
	var model: Node3D = node.get_node_or_null("Model")
	if model != null:
		var tween := create_tween()
		tween.tween_property(model, "position:y", 0.12, 0.08).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(model, "position:y", 0.0, 0.08)


func _play_death_animation(id: int) -> void:
	if not _players.has(id):
		return
	var node: Node3D = _players[id]
	var model: Node3D = node.get_node_or_null("Model")
	var tag: Node3D = node.get_node_or_null("Tag")
	if tag != null:
		tag.visible = false
	var halo := node.get_node_or_null("Halo") as Light3D
	if halo != null:
		halo.visible = false
	if model != null:
		var spot := model.get_node_or_null("Flashlight") as Light3D
		if spot != null:
			spot.visible = false
	if model == null:
		return
	var anims := _animation_player(node)
	if anims != null and anims.has_animation("die"):
		anims.play("die")
	var tween := create_tween().set_parallel(true)
	tween.tween_property(model, "rotation:y", model.rotation.y + TAU * 2.0, 0.45)
	tween.tween_property(node, "position:y", node.position.y + 0.9, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "scale", Vector3.ZERO, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		node.visible = false
	)


func _nearest_player_cell(origin: Vector2i) -> Vector2i:
	if world == null or world.players.is_empty():
		return Vector2i(-1, -1)
	var best_dist := 9999.0
	var best_cell := Vector2i(-1, -1)
	for id: int in world.players:
		var player: SimPlayer = world.players[id]
		if not player.alive:
			continue
		var cell: Vector2i = player.cell
		var dist := origin.distance_to(cell)
		if dist < best_dist:
			best_dist = dist
			best_cell = cell
	return best_cell


func _setup_scorch_material() -> void:
	if _scorch_material != null:
		return
	var grad := Gradient.new()
	grad.colors = [Color(0.08, 0.07, 0.06, 0.85), Color(0.18, 0.14, 0.12, 0.50), Color(0.0, 0.0, 0.0, 0.0)]
	grad.offsets = [0.0, 0.48, 1.0]
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 64
	tex.height = 64

	_scorch_material = StandardMaterial3D.new()
	_scorch_material.albedo_texture = tex
	_scorch_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scorch_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_scorch_material.roughness = 0.95


func _add_scorch_mark(cell: Vector2i) -> void:
	if world == null:
		return
	var tile := world.board.get_tile(cell)
	if tile == SimTile.Type.WALL or tile == SimTile.Type.HOLE or tile == SimTile.Type.NONE:
		return
	if _scorch_marks.has(cell):
		var existing: MeshInstance3D = _scorch_marks[cell]
		if is_instance_valid(existing):
			var mat: Material = existing.get_surface_override_material(0)
			if mat is StandardMaterial3D:
				(mat as StandardMaterial3D).albedo_color.a = minf((mat as StandardMaterial3D).albedo_color.a + 0.35, 0.95)
			return
	_setup_scorch_material()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.96, 0.96)
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	var mat := _scorch_material.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.70)
	quad.set_surface_override_material(0, mat)
	quad.position = Vector3(cell.x + 0.5, 0.03, cell.y + 0.5)
	_static_root.add_child(quad)
	_scorch_marks[cell] = quad

	var tween := create_tween()
	tween.tween_interval(22.0)
	tween.tween_property(mat, "albedo_color:a", 0.0, 12.0)
	tween.tween_callback(func() -> void:
		if _scorch_marks.get(cell) == quad:
			_scorch_marks.erase(cell)
		if is_instance_valid(quad):
			quad.queue_free()
	)


func _build_board() -> void:
	for y in world.board.height:
		for x in world.board.width:
			var cell := Vector2i(x, y)
			var tile := world.board.get_tile(cell)
			if tile == SimTile.Type.WALL:
				_make_wall(cell)
			elif tile != SimTile.Type.NONE:
				_make_tile_root(cell, tile)


func _load_theme_scene(key: String, fallback: PackedScene) -> PackedScene:
	var path := str(_theme_data().get(key, ""))
	if path != "" and ResourceLoader.exists(path):
		var loaded := load(path) as PackedScene
		if loaded != null:
			return loaded
	return fallback


func _is_accent_wall_cell(cell: Vector2i) -> bool:
	if world == null or not _theme_data().has("wall_accent_scene"):
		return false
	if cell.x <= 0 or cell.x >= world.board.width - 1 or cell.y <= 0 or cell.y >= world.board.height - 1:
		return false
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if world.board.get_tile(cell + d) == SimTile.Type.WALL:
			return false
	return true


func _make_wall(cell: Vector2i) -> void:
	var t := _theme_data()
	var use_accent := _is_accent_wall_cell(cell)
	var scene_key := "wall_accent_scene" if use_accent else "wall_scene"
	var wall: Node3D = _load_theme_scene(scene_key, WALL_SCENE).instantiate()
	wall.scale = Vector3(0.98, 1.0, 0.98)
	wall.position = Vector3(cell.x + 0.5, 0, cell.y + 0.5)
	if not use_accent:
		_tint_meshes(wall, t["wall_tint"], t.get("wall_emission", Color.BLACK), 0.0 if _blackout else (0.18 if t.has("wall_emission") else 0.0))
	elif _blackout:
		_tint_meshes(wall, Color.WHITE)
	_static_root.add_child(wall)
	var wall_slab := _make_slab_mesh()
	wall_slab.scale = Vector3(1.0 / 0.98, 1.0, 1.0 / 0.98)
	wall.add_child(wall_slab)
	_walls[cell] = wall


# Boden samt Markierung (Eis, Falle, Pfeil) in einem Knoten, damit er beim Verschwinden als Ganzes schrumpft.
func _make_tile_root(cell: Vector2i, tile: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(cell.x + 0.5, 0, cell.y + 0.5)
	_static_root.add_child(root)
	_tile_roots[cell] = root
	var floor_node := _add_plane(_floor_material(), Vector3.ZERO)
	floor_node.scale = Vector3.ONE * 1.005
	root.add_child(floor_node)
	root.add_child(_make_slab_mesh())
	if _ice_age and tile == SimTile.Type.GROUND:
		root.add_child(_add_plane(_ice_material(), Vector3(0, 0.02, 0)))
	match tile:
		SimTile.Type.BOX:
			var t := _theme_data()
			var crate: Node3D = _load_theme_scene("box_scene", BOX_SCENE).instantiate()
			crate.scale = Vector3.ONE * float(t.get("box_scale", 1.75))
			crate.position = root.position
			_tint_meshes(crate, t["box_tint"], t.get("box_emission", Color.BLACK), 0.0 if _blackout else (0.25 if t.has("box_emission") else 0.0))
			add_child(crate)
			_boxes[cell] = crate
		SimTile.Type.ICE:
			root.add_child(_add_plane(_ice_material(), Vector3(0, 0.025, 0)))
			var glint := CPUParticles3D.new()
			glint.amount = 3
			glint.lifetime = 1.4
			glint.direction = Vector3.UP
			glint.spread = 20.0
			glint.initial_velocity_min = 0.05
			glint.initial_velocity_max = 0.15
			glint.gravity = Vector3.ZERO
			glint.position = Vector3(0, 0.06, 0)
			var gmesh := QuadMesh.new()
			gmesh.size = Vector2(0.06, 0.06)
			var gmat := StandardMaterial3D.new()
			gmat.albedo_color = Color("e0f7fa")
			gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			gmesh.material = gmat
			glint.mesh = gmesh
			root.add_child(glint)
		SimTile.Type.TRAP:
			root.add_child(_add_plane(_trap_material(), Vector3(0, 0.025, 0)))
		SimTile.Type.ARROW_UP:
			var arrow_plane := _add_plane(_arrow_material(), Vector3(0, 0.025, 0))
			arrow_plane.rotation.y = 0.0
			root.add_child(arrow_plane)
		SimTile.Type.ARROW_DOWN:
			var arrow_plane := _add_plane(_arrow_material(), Vector3(0, 0.025, 0))
			arrow_plane.rotation.y = PI
			root.add_child(arrow_plane)
		SimTile.Type.ARROW_LEFT:
			var arrow_plane := _add_plane(_arrow_material(), Vector3(0, 0.025, 0))
			arrow_plane.rotation.y = PI * 0.5
			root.add_child(arrow_plane)
		SimTile.Type.ARROW_RIGHT:
			var arrow_plane := _add_plane(_arrow_material(), Vector3(0, 0.025, 0))
			arrow_plane.rotation.y = -PI * 0.5
			root.add_child(arrow_plane)
		SimTile.Type.MUD:
			root.add_child(_add_plane(_mud_material(), Vector3(0, 0.025, 0)))
		SimTile.Type.PORTAL_A, SimTile.Type.PORTAL_B:
			var pcol := Color("00e5ff") if tile == SimTile.Type.PORTAL_A else Color("e040fb")
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.26
			torus.outer_radius = 0.38
			ring.mesh = torus
			ring.position = Vector3(0, 0.04, 0)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = pcol * (0.35 if _blackout else 1.0)
			rmat.emission_enabled = true
			rmat.emission = pcol
			rmat.emission_energy_multiplier = 0.12 if _blackout else 1.6
			ring.material_override = rmat
			root.add_child(ring)
			var core := MeshInstance3D.new()
			var disc := PlaneMesh.new()
			disc.size = Vector2(0.56, 0.56)
			core.mesh = disc
			core.position = Vector3(0, 0.032, 0)
			var cmat := ShaderMaterial.new()
			cmat.shader = PORTAL_VORTEX_SHADER
			cmat.set_shader_parameter("u_color", pcol)
			cmat.set_shader_parameter("u_phase_offset", 0.0 if tile == SimTile.Type.PORTAL_A else 2.1)
			cmat.set_shader_parameter("u_energy", 0.15 if _blackout else 1.0)
			core.material_override = cmat
			root.add_child(core)


# Mauern verschwinden, neuer Boden entsteht, verschwindende Felder schrumpfen, Löcher sind leer.
func _sync_tiles() -> void:
	for cell: Vector2i in _walls.keys():
		if world.board.get_tile(cell) != SimTile.Type.WALL:
			_walls[cell].queue_free()
			_walls.erase(cell)
	for y in world.board.height:
		for x in world.board.width:
			var cell := Vector2i(x, y)
			var tile := world.board.get_tile(cell)
			if tile != SimTile.Type.WALL and tile != SimTile.Type.NONE and tile != SimTile.Type.VANISHING and not _tile_roots.has(cell):
				_make_tile_root(cell, tile)
	for cell: Vector2i in _tile_roots.keys():
		var root: Node3D = _tile_roots[cell]
		var tile := world.board.get_tile(cell)
		if tile == SimTile.Type.NONE:
			root.queue_free()
			_tile_roots.erase(cell)
		elif tile == SimTile.Type.VANISHING:
			var ratio := clampf(float(world.vanishing.get(cell, 0)) / SimConstants.VANISH_MS, 0.0, 1.0)
			root.scale = Vector3(ratio, 1.0, ratio)




func _make_player(id: int) -> Node3D:
	var root := Node3D.new()
	var model_index := (id - 1) % CHARACTER_MODELS.size()
	var model: Node3D = load(_character_path(CHARACTER_MODELS[model_index])).instantiate()
	model.name = "Model"
	model.scale = Vector3.ONE * 0.85
	if model_index >= 4:
		var tint := PLAYER_COLORS[(id - 1) % PLAYER_COLORS.size()]
		var overlay := _material(Color(tint.r, tint.g, tint.b, 0.5), true)
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_overlay = overlay
	var spot := SpotLight3D.new()
	spot.name = "Flashlight"
	spot.position = Vector3(0.0, 0.72, 0.28)
	spot.rotation = Vector3(deg_to_rad(-18.0), PI, 0.0)
	spot.spot_range = 6.5
	spot.spot_angle = 32.0
	spot.spot_attenuation = 1.15
	spot.light_energy = 6.5
	spot.light_color = Color(1.0, 0.96, 0.86)
	spot.shadow_enabled = true
	spot.visible = _blackout
	model.add_child(spot)
	root.add_child(model)
	var ring := MeshInstance3D.new()
	var torus := CylinderMesh.new()
	torus.top_radius = 0.42
	torus.bottom_radius = 0.42
	torus.height = 0.02
	ring.mesh = torus
	var ring_color: Color = PLAYER_COLORS[(id - 1) % PLAYER_COLORS.size()]
	var team: int = world.players[id].team if world != null and world.players.has(id) else 0
	if team > 0:
		ring_color = GameConfig.TEAM_COLORS[team - 1]
	ring.material_override = _material(ring_color)
	ring.position = Vector3(0, 0.02, 0)
	root.add_child(ring)
	var halo := OmniLight3D.new()
	halo.name = "Halo"
	halo.position = Vector3(0.0, 0.75, 0.0)
	halo.omni_range = 1.45
	halo.omni_attenuation = 1.6
	halo.light_energy = 0.55
	halo.light_color = ring_color.lightened(0.35)
	halo.visible = _blackout
	root.add_child(halo)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 96
	tag.pixel_size = 0.006
	tag.position = Vector3(0, 1.25, 0)
	tag.no_depth_test = true
	tag.visible = not _blackout
	root.add_child(tag)
	add_child(root)
	var animations := _animation_player(root)
	if animations != null:
		animations.play("idle")
	return root


func _character_path(name: String) -> String:
	if name == "human" or name == "orc":
		return "res://assets/models/mini-dungeon/character-%s.glb" % name
	return "%scharacter-%s.glb" % [PLATFORMER_DIR, name]


func _animation_player(root: Node) -> AnimationPlayer:
	return root.find_child("AnimationPlayer", true, false) as AnimationPlayer


func play_intro(duration := 0.9) -> void:
	_intro_active = true
	_intro_elapsed = 0.0
	_intro_duration = maxf(duration, 0.01)


func is_intro_running() -> bool:
	return _intro_active


func _process(delta: float) -> void:
	if world == null:
		return
	if _intro_active:
		_intro_elapsed += delta
		if _intro_elapsed >= _intro_duration:
			_intro_active = false
	_time += delta
	if _backdrop_shader_mat != null and _backdrop_flash > 0.0:
		_backdrop_flash = maxf(0.0, _backdrop_flash - delta * 2.4)
		_backdrop_shader_mat.set_shader_parameter("u_flash", _backdrop_flash)
	if _materials.has("tile_arrow"):
		var arrow_mat: StandardMaterial3D = _materials["tile_arrow"]
		arrow_mat.uv1_offset.y = fposmod(arrow_mat.uv1_offset.y - delta * 1.5, 1.0)
	if _materials.has("tile_trap"):
		var trap_mat: StandardMaterial3D = _materials["tile_trap"]
		trap_mat.emission_energy_multiplier = 0.65 + 0.25 * sin(_time * 3.0)
	_sync_tiles()
	_sync_boxes()
	_sync_observer()
	_sync_bombs()
	_sync_extras()
	_sync_flames()
	_sync_players(delta)


func _sync_observer() -> void:
	if _observer == null:
		_observer = _make_observer()
	_observer.visible = world.is_sudden_death()
	if not _observer.visible:
		return
	var pos := world.observer.position_px() / CELL
	_observer.position = Vector3(pos.x + 0.5, 1.4 + 0.15 * sin(_time * 4.0), pos.y + 0.5)
	_observer.rotation.y = _time * 2.0


func _make_observer() -> Node3D:
	var root := Node3D.new()
	var mesh := _add_mesh(root, _bomb_mesh, _flame_material(), Vector3.ZERO)
	mesh.scale = Vector3.ONE * 0.8
	var label := Label3D.new()
	label.text = "!"
	label.font_size = 128
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 1.0, 0)
	root.add_child(label)
	add_child(root)
	return root


func _sync_boxes() -> void:
	for cell: Vector2i in _boxes.keys():
		if world.board.get_tile(cell) != SimTile.Type.BOX:
			_boxes[cell].queue_free()
			_boxes.erase(cell)


func _sync_bombs() -> void:
	var live: Dictionary = {}
	for bomb in world.bombs:
		live[bomb.id] = true
		if bomb.trapped:
			if _bombs.has(bomb.id):
				_bombs[bomb.id].visible = false
			continue
		var node: Node3D = _bombs.get(bomb.id)
		if node == null:
			node = Node3D.new()
			var model := BOMB_SCENE.instantiate()
			model.name = "Model"
			node.add_child(model)
			var ring_mesh := CylinderMesh.new()
			ring_mesh.top_radius = 0.43
			ring_mesh.bottom_radius = 0.43
			ring_mesh.height = 0.016
			var ring := _add_mesh(node, ring_mesh, _material(Color(0.95, 0.32, 0.12, 0.55), true), Vector3(0, 0.012, 0))
			ring.name = "GridRing"
			add_child(node)
			_bombs[bomb.id] = node
		node.visible = true
		var lift := 0.0
		if bomb.flying or bomb.trap_flight:
			lift = 0.8
		var pulse := 1.0 + 0.08 * sin(bomb.timer_ms * 0.02)
		var age_ms: float = float(SimConstants.BOMB_COUNTDOWN_MS - bomb.timer_ms)
		var scale_vec := Vector3.ONE * 1.20 * pulse
		if age_ms >= 0.0 and age_ms < 180.0:
			var t := age_ms / 180.0
			var squash := exp(-4.0 * t) * cos(t * PI * 2.5)
			var scale_xz := 1.0 + 0.35 * squash
			var scale_y := 1.0 - 0.40 * squash
			scale_vec.x *= scale_xz
			scale_vec.z *= scale_xz
			scale_vec.y *= scale_y
		var model_node: Node3D = node.get_node("Model")
		model_node.scale = scale_vec
		model_node.position = Vector3(0, lift, 0)
		var is_remote: bool = bomb.remote
		if node.get_meta("remote", null) != is_remote:
			node.set_meta("remote", is_remote)
			_apply_bomb_style(node, is_remote)
		var grid_pos := _world_pos(Vector2(bomb.pos))
		node.position = grid_pos
	for id: int in _bombs.keys():
		if not live.has(id):
			_bombs[id].queue_free()
			_bombs.erase(id)


func _sync_extras() -> void:
	for cell: Vector2i in _extras.keys():
		if not world.extras.has(cell) or _extras[cell].get_meta("type") != world.extras[cell]:
			_extras[cell].queue_free()
			_extras.erase(cell)
	for cell: Vector2i in world.extras:
		if not _extras.has(cell):
			_extras[cell] = _make_extra(cell, world.extras[cell])
		var node: Node3D = _extras[cell]
		var phase: float = _time * 3.2 + float(cell.x * 2 + cell.y)
		node.position.y = 0.28 + 0.05 * sin(phase)

		var sprite: Node3D = node.get_node_or_null("Sprite")
		if sprite != null:
			var s: float = 1.0 + 0.06 * sin(phase * 1.6)
			sprite.scale = Vector3(s, s, s)

		if node.has_meta("light"):
			var l: OmniLight3D = node.get_meta("light")
			l.light_energy = 0.65 + 0.30 * sin(phase * 2.0)


func _make_extra(cell: Vector2i, type: int) -> Node3D:
	var root := Node3D.new()
	root.set_meta("type", type)
	root.position = Vector3(cell.x + 0.5, 0.28, cell.y + 0.5)

	var color: Color = EXTRA_COLORS.get(type, Color("ffd54f"))
	var is_disease := type in DISEASES

	var tex_path: String = EXTRA_TEXTURES.get(type, "")
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var sprite := Sprite3D.new()
		sprite.name = "Sprite"
		var tex: Texture2D = load(tex_path)
		sprite.texture = tex
		var tw: float = float(tex.get_width()) if tex != null and tex.get_width() > 0 else 256.0
		sprite.pixel_size = 0.80 / tw
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		root.add_child(sprite)
	else:
		var model: Node3D = load(EXTRA_MODELS.get(type, "res://assets/models/mini-dungeon/potion.glb")).instantiate()
		model.name = "Sprite"
		root.add_child(model)
		_fit_model(model, 0.9)
		if is_disease:
			var tint := _material(color)
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = tint

	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.36
	disc_mesh.bottom_radius = 0.36
	disc_mesh.height = 0.01
	disc.mesh = disc_mesh
	var disc_color: Color = Color("9c27b0") if is_disease else color
	disc.material_override = _glow_material(disc_color)
	disc.position = Vector3(0, -0.25, 0)
	root.add_child(disc)

	var light := OmniLight3D.new()
	light.light_color = disc_color
	light.omni_range = 1.3
	light.light_energy = 0.8
	light.position = Vector3(0, -0.1, 0)
	root.add_child(light)
	root.set_meta("light", light)

	if is_disease:
		var fumes := CPUParticles3D.new()
		fumes.amount = 5
		fumes.lifetime = 0.75
		fumes.direction = Vector3.UP
		fumes.spread = 35.0
		fumes.initial_velocity_min = 0.3
		fumes.initial_velocity_max = 0.6
		fumes.gravity = Vector3(0, 0.4, 0)
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3.ONE * 0.05
		pmesh.material = _glow_material(Color("ba68c8"))
		fumes.mesh = pmesh
		root.add_child(fumes)

	add_child(root)
	return root


# Scales the model so its largest dimension is `size` and centers it on the origin.
func _fit_model(model: Node3D, size: float) -> void:
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = m.global_transform * m.get_aabb() if m.is_inside_tree() else m.transform * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.get_longest_axis_size() <= 0.0:
		return
	var k := size / box.get_longest_axis_size()
	model.scale = Vector3.ONE * k
	model.position = -box.get_center() * k


func _spawn_shockwave(origin: Vector2i, cell_count: int) -> void:
	if not is_inside_tree():
		return
	var wave := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var diam := clampf(2.4 + float(cell_count) * 0.25, 2.8, 7.0)
	plane.size = Vector2(diam, diam)
	wave.mesh = plane
	wave.position = Vector3(origin.x + 0.5, 0.045, origin.y + 0.5)
	var mat := ShaderMaterial.new()
	mat.shader = SHOCKWAVE_SHADER
	mat.set_shader_parameter("u_progress", 0.0)
	wave.material_override = mat
	add_child(wave)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("u_progress", v)
	, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(wave.queue_free)


func _sync_flames() -> void:
	var cells: Dictionary = {}
	for explosion in world.explosions:
		for cell in explosion.cells:
			cells[cell] = true
	for cell: Vector2i in _flames.keys():
		if not cells.has(cell):
			_flames[cell].queue_free()
			_flames.erase(cell)
	for cell: Vector2i in cells:
		if not _flames.has(cell):
			var flame := _make_flame(Vector3(cell.x + 0.5, 0.0, cell.y + 0.5))
			flame.set_meta("born", _time)
			_flames[cell] = flame
		var grow := minf((_time - _flames[cell].get_meta("born")) * 12.0, 1.0)
		var flicker := 1.0 + 0.25 * sin(_time * 25.0 + cell.x * 2.0 + cell.y * 3.0)
		_flames[cell].scale = Vector3(grow, grow * flicker, grow)
		_flames[cell].rotation.y = _time * 3.0 + cell.x


# Flamme: großer orangeroter Kegel, darin gelber und weißer Kern, dazu aufsteigende Funken.
func _make_flame(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var layers := [[0.42, 0.95, Color("ff4d00")], [0.3, 0.75, Color("ffa500")], [0.16, 0.5, Color("fff2a8")]]
	for layer in layers:
		var cone := CylinderMesh.new()
		cone.bottom_radius = layer[0]
		cone.top_radius = 0.02
		cone.height = layer[1]
		cone.radial_segments = 8
		_add_mesh(root, cone, _glow_material(layer[2]), Vector3(0, layer[1] / 2.0, 0))
	var sparks := CPUParticles3D.new()
	sparks.amount = 6
	sparks.lifetime = 0.5
	sparks.direction = Vector3.UP
	sparks.spread = 25.0
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 2.0
	sparks.gravity = Vector3.ZERO
	sparks.position = Vector3(0, 0.3, 0)
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3.ONE * 0.07
	spark_mesh.material = _glow_material(Color("ffd24d"))
	sparks.mesh = spark_mesh
	root.add_child(sparks)
	add_child(root)
	return root


func _sync_players(delta: float) -> void:
	for id: int in _players:
		var player: SimPlayer = world.players[id]
		var node: Node3D = _players[id]
		if not player.alive:
			continue
		node.position = _world_pos(Vector2(player.pos))
		if _intro_active:
			var t := clampf(_intro_elapsed / _intro_duration, 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			var center := Vector3(SimConstants.GRID_WIDTH / 2.0, 0.0, SimConstants.GRID_HEIGHT / 2.0)
			node.position = center.lerp(node.position, t)
		if player.is_falling():
			node.position.y = -1.5 * (1.0 - clampf(float(player.fall_ms) / SimConstants.FALL_MS, 0.0, 1.0))
		var face := Vector2(player.facing)
		var model: Node3D = node.get_node("Model")
		model.rotation.y = atan2(face.x, face.y)

		# Lauf-Bobbing und Vorwärtsneigung
		if not _walk_phase.has(id):
			_walk_phase[id] = 0.0
		if player.moved:
			var spd: float = float(player.speed())
			_walk_phase[id] += delta * (spd / 16.0)
			model.position.y = abs(sin(_walk_phase[id])) * 0.07
			model.rotation.x = deg_to_rad(9.0)
		else:
			_walk_phase[id] = 0.0
			model.position.y = lerpf(model.position.y, 0.0, 10.0 * delta)
			model.rotation.x = lerpf(model.rotation.x, 0.0, 10.0 * delta)

		var anims := _animation_player(node)
		var wanted := "idle"
		if player.moved:
			wanted = "sprint" if player.speed() > 130 else "walk"
		if anims != null and anims.current_animation != wanted:
			if anims.current_animation != "die" and anims.current_animation != "attack-kick-right" and anims.current_animation != "holding-both":
				anims.play(wanted)
		var tag: Label3D = node.get_node("Tag")
		tag.visible = player.alive and player.is_diseased()
		if tag.visible:
			tag.text = EXTRA_LETTERS[player.disease]
			tag.modulate = EXTRA_COLORS[player.disease]


# Pixel (obere linke Ecke eines 40×40-Objekts) -> Mittelpunkt der Figur am Boden.
func _world_pos(pixel: Vector2) -> Vector3:
	return Vector3(pixel.x / CELL + 0.5, 0.0, pixel.y / CELL + 0.5)


func _add_mesh(parent: Node, mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node


func _add_plane(material: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1, 1)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	return node


func _material(color: Color, transparent := false) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_html(true), transparent]
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = material
	return material


func _glow_material(color: Color) -> StandardMaterial3D:
	var key := "glow_%s" % color.to_html(false)
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.5
	_materials[key] = material
	return material


func _flame_material() -> StandardMaterial3D:
	var key := "flame"
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ff9f1c")
	material.emission_enabled = true
	material.emission = Color("ff6a00")
	material.emission_energy_multiplier = 2.0
	_materials[key] = material
	return material


func _ice_material() -> StandardMaterial3D:
	var key := "tile_ice"
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tiles/tile_ice.png") as Texture2D
	if tex != null:
		material.albedo_texture = tex
	material.albedo_color = Color(1.0, 1.0, 1.0, 0.90)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.05
	material.metallic = 0.15
	material.metallic_specular = 0.85
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_materials[key] = material
	return material


func _mud_material() -> StandardMaterial3D:
	var key := "mud_%s" % _theme_id
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tiles/tile_mud.png") as Texture2D
	if tex != null:
		material.albedo_texture = tex
		material.albedo_color = Color(1.0, 1.0, 1.0, 0.96)
	else:
		material.albedo_color = Color("4e342e")
	material.roughness = 0.22
	material.metallic = 0.08
	_materials[key] = material
	return material


func _theme_data() -> Dictionary:
	return THEMES.get(_theme_id, THEMES["classic"])


func set_theme(theme_id: String) -> void:
	var next_id := theme_id if THEMES.has(theme_id) else "classic"
	if _theme_id == next_id:
		return
	_theme_id = next_id
	_materials.clear()
	_apply_theme_to_environment()
	if world != null:
		_rebuild_board()


var _blackout: bool = false
var _base_blackout: bool = false
var _ice_age: bool = false


func set_ice_age(enabled: bool) -> void:
	if _ice_age == enabled:
		return
	_ice_age = enabled
	if world != null:
		_rebuild_board()


func set_blackout(enabled: bool) -> void:
	_base_blackout = enabled
	_apply_blackout_state(enabled, true)


func set_blackout_fx(enabled: bool) -> void:
	_apply_blackout_state(enabled, false)


func _apply_blackout_state(enabled: bool, rebuild_board: bool) -> void:
	if _blackout == enabled:
		return
	_blackout = enabled
	if rebuild_board:
		_materials.clear()
	_apply_theme_to_environment()
	if rebuild_board and world != null:
		_rebuild_board()
	for id: int in _players:
		var node: Node3D = _players[id]
		var alive := world != null and world.players.has(id) and (world.players[id] as SimPlayer).alive
		var halo := node.get_node_or_null("Halo") as Light3D
		if halo != null:
			halo.visible = _blackout and alive
		var tag := node.get_node_or_null("Tag") as Node3D
		if tag != null:
			tag.visible = (not _blackout) and alive
		var model := node.get_node_or_null("Model")
		if model != null:
			var spot := model.get_node_or_null("Flashlight") as Light3D
			if spot != null:
				spot.visible = _blackout and alive


func _apply_theme_to_environment() -> void:
	var t := _theme_data()
	if _blackout:
		if _light != null:
			_light.light_color = Color(0.58, 0.68, 0.92)
			_light.light_energy = 0.08
		if _env != null:
			_env.background_mode = Environment.BG_COLOR
			_env.background_color = Color(0.015, 0.018, 0.03)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_sky_contribution = 0.0
			_env.ambient_light_color = Color(0.28, 0.34, 0.50)
			_env.ambient_light_energy = 0.22
			_env.glow_intensity = 0.35
			_env.glow_bloom = 0.08
			_apply_procedural_backdrop(BLACKOUT_BACKDROP)
			if _backdrop_mat != null:
				_backdrop_mat.albedo_color = Color(0.04, 0.05, 0.08)
		return
	if t.has("backdrop_shader"):
		_apply_procedural_backdrop(t["backdrop_shader"])
	else:
		_backdrop_shader_mat = null
		if _backdrop != null:
			_backdrop.material_override = null
	if _light != null:
		_light.light_color = t["light_color"]
		_light.light_energy = float(t["light_energy"])
	if _env != null:
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if _env.sky != null else Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_sky_contribution = 0.5
		var sky_path := str(t.get("sky_texture", "res://assets/textures/sky/sky_clouds.png"))
		if sky_path != "" and ResourceLoader.exists(sky_path):
			var sky_tex := load(sky_path) as Texture2D
			if sky_tex != null:
				var sky_mat := PanoramaSkyMaterial.new()
				sky_mat.panorama = sky_tex
				var sky := Sky.new()
				sky.sky_material = sky_mat
				_env.background_mode = Environment.BG_SKY
				_env.sky = sky
				if _backdrop_mat != null:
					_backdrop_mat.albedo_texture = sky_tex
					_backdrop_mat.albedo_color = Color(0.62, 0.62, 0.66)
		_env.background_color = t["bg_color"]
		_env.ambient_light_color = t["ambient_color"]
		_env.ambient_light_energy = float(t["ambient_energy"])
		_env.glow_intensity = float(t["glow_intensity"])
		_env.glow_bloom = float(t["glow_bloom"])


func _apply_procedural_backdrop(preset: Dictionary) -> void:
	if _backdrop == null:
		return
	if _backdrop_shader_mat == null:
		_backdrop_shader_mat = ShaderMaterial.new()
		_backdrop_shader_mat.shader = NEBULA_BACKDROP_SHADER
	_backdrop_shader_mat.set_shader_parameter("u_base_color", preset.get("base_color", Color(0.015, 0.02, 0.045)))
	_backdrop_shader_mat.set_shader_parameter("u_nebula_a", preset.get("nebula_a", Color(0.04, 0.11, 0.22)))
	_backdrop_shader_mat.set_shader_parameter("u_nebula_b", preset.get("nebula_b", Color(0.14, 0.04, 0.20)))
	_backdrop_shader_mat.set_shader_parameter("u_ribbon_color", preset.get("ribbon_color", Color(0.10, 0.35, 0.60)))
	_backdrop_shader_mat.set_shader_parameter("u_star_color", preset.get("star_color", Color(0.75, 0.86, 1.0)))
	_backdrop_shader_mat.set_shader_parameter("u_nebula_gain", float(preset.get("nebula_gain", 1.0)))
	_backdrop_shader_mat.set_shader_parameter("u_ribbon_gain", float(preset.get("ribbon_gain", 0.25)))
	_backdrop_shader_mat.set_shader_parameter("u_star_gain", float(preset.get("star_gain", 0.85)))
	_backdrop_shader_mat.set_shader_parameter("u_speed", float(preset.get("speed", 1.0)))
	_backdrop_shader_mat.set_shader_parameter("u_flash", _backdrop_flash)
	_backdrop.material_override = _backdrop_shader_mat


func _tint_meshes(node: Node, tint: Color, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> void:
	if not _blackout and tint == Color.WHITE and emission_energy <= 0.0:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color * tint
					if _blackout:
						dup.emission_enabled = false
						dup.emission_energy_multiplier = 0.0
					elif emission_energy > 0.0:
						dup.metallic = 0.6
						dup.roughness = 0.25
						dup.emission_enabled = true
						dup.emission = emission_col
						dup.emission_energy_multiplier = emission_energy
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_tint_meshes(ch, tint, emission_col, emission_energy)


func _floor_material() -> StandardMaterial3D:
	var key := "tile_floor_%s" % _theme_id
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	var tex_path := str(_theme_data().get("floor_texture", ""))
	if tex_path == "" or not ResourceLoader.exists(tex_path):
		tex_path = "res://assets/textures/tiles/tile_floor.png"
	var tex := load(tex_path) as Texture2D
	if tex != null:
		material.albedo_texture = tex
	material.albedo_color = _theme_data()["floor_color"]
	material.roughness = 0.85
	material.metallic = 0.05
	if _theme_id == "cyber_neon" and tex != null:
		material.uv1_triplanar = false
		material.roughness = 0.35
		material.metallic = 0.45
		if not _blackout:
			material.emission_enabled = true
			material.emission_texture = tex
			material.emission_energy_multiplier = 0.28
	else:
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_materials[key] = material
	return material


func _slab_material() -> StandardMaterial3D:
	var key := "tile_slab_%s" % _theme_id
	if _materials.has(key):
		return _materials[key]
	var t := _theme_data()
	var material := StandardMaterial3D.new()
	var tint: Color = t.get("slab_tint", t.get("wall_tint", Color.WHITE))
	material.albedo_color = tint if t.has("slab_tint") else Color(tint.r * 0.42, tint.g * 0.42, tint.b * 0.42, 1.0)
	material.roughness = 0.85
	if t.has("wall_emission") and not _blackout:
		material.emission_enabled = true
		material.emission = t["wall_emission"]
		material.emission_energy_multiplier = 0.06
	_materials[key] = material
	return material


func _make_slab_mesh() -> MeshInstance3D:
	var slab := MeshInstance3D.new()
	slab.mesh = _slab_mesh
	slab.material_override = _slab_material()
	slab.position = Vector3(0.0, -0.251, 0.0)
	return slab


func _arrow_material() -> StandardMaterial3D:
	var key := "tile_arrow_%s" % _theme_id
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tiles/tile_arrow.png") as Texture2D
	if tex != null:
		material.albedo_texture = tex
	material.albedo_color = Color(0.28, 0.30, 0.35, 1.0) if _blackout else Color.WHITE
	material.roughness = 0.55
	material.metallic = 0.25
	material.metallic_specular = 0.5
	material.emission_enabled = true
	material.emission_texture = tex
	material.emission = _theme_data()["arrow_emission"]
	material.emission_energy_multiplier = 0.05 if _blackout else 0.85
	_materials[key] = material
	return material


func _trap_material() -> StandardMaterial3D:
	var key := "tile_trap_%s" % _theme_id
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tiles/tile_trap.png") as Texture2D
	if tex != null:
		material.albedo_texture = tex
	material.albedo_color = Color(0.32, 0.32, 0.35, 1.0) if _blackout else Color.WHITE
	material.roughness = 0.5
	material.metallic = 0.4
	material.metallic_specular = 0.5
	material.emission_enabled = true
	material.emission_texture = tex
	material.emission = _theme_data()["trap_emission"]
	material.emission_energy_multiplier = 0.05 if _blackout else 0.65
	_materials[key] = material
	return material


func _apply_bomb_style(bomb_node: Node3D, is_remote: bool) -> void:
	var model := bomb_node.get_node_or_null("Model")
	if model != null:
		_set_bomb_model_tint(model, is_remote)
	var ring := bomb_node.get_node_or_null("GridRing") as MeshInstance3D
	if ring != null:
		var ring_color := Color(0.0, 0.82, 1.0, 0.72) if is_remote else Color(0.95, 0.32, 0.12, 0.55)
		ring.material_override = _material(ring_color, true)


func _set_bomb_model_tint(node: Node, is_remote: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				if not is_remote:
					mi.set_surface_override_material(s, null)
				else:
					var base := mi.mesh.surface_get_material(s)
					var dup := (base as StandardMaterial3D).duplicate() as StandardMaterial3D if base is StandardMaterial3D else StandardMaterial3D.new()
					dup.albedo_color = Color(0.18, 0.72, 0.95, 1.0)
					dup.metallic = 0.55
					dup.roughness = 0.25
					dup.emission_enabled = true
					dup.emission = Color(0.0, 0.75, 1.0)
					dup.emission_energy_multiplier = 0.18 if _blackout else 0.55
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_set_bomb_model_tint(ch, is_remote)



