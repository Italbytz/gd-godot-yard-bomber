extends Node2D
## Spielbarer Prototyp: lädt eine Karte, speist die Simulation und liest Eingaben.
## Startmenü (Esc öffnet es): Steuerung je Platz (Tastatur 1/2, Gamepad 1-8, AI), Kartenauswahl, Punkte.
## Tastatur 1: WASD + Leertaste, Tastatur 2: Pfeiltasten + Enter, Gamepad: D-Pad/linker Stick + A.
## R: Runde neu starten, F5: neues Match, M: Mute. (N = nächste Karte, F1/F3: Testhilfen, nicht in der Bedienung genannt.)

const MAP_DIR := "res://maps"
const USER_MAP_DIR := "user://maps"
const SETTINGS_PATH := "user://settings.cfg"
const PAD_DEADZONE := 0.5
const CONTINUE_LOCK_MS := 800
const INTRO_DURATION_S := 0.9
const HURRY_LIMIT_MS := 20000
const HURRY_BEEP_INTERVAL_MS := 900

const ClanBomberTouchOverlay = preload("res://presentation/clanbomber_touch_overlay.gd")
const ArcadeNav = preload("res://addons/arcade_ui/arcade_nav.gd")
const ArcadeTheme = preload("res://addons/arcade_ui/arcade_theme.gd")
const ArcadeDefaults = preload("res://addons/arcade_ui/arcade_defaults.gd")
const ArcadeLeaderboard = preload("res://addons/arcade_ui/arcade_leaderboard.gd")
const ArcadeRankings = preload("res://addons/arcade_ui/arcade_rankings.gd")
const ArcadeMenuShell = preload("res://addons/arcade_ui/arcade_menu_shell.gd")
const ArcadeLogoIntro = preload("res://addons/arcade_ui/arcade_logo_intro.gd")
const ArcadePlayerCard = preload("res://addons/arcade_ui/arcade_player_card.gd")
const ArcadePauseOverlay = preload("res://addons/arcade_ui/arcade_pause_overlay.gd")
const ArcadeMatchOverOverlay = preload("res://addons/arcade_ui/arcade_match_over_overlay.gd")
const ArcadeNameModal = preload("res://addons/arcade_ui/arcade_name_modal.gd")
const ArcadeCountdownOverlay = preload("res://addons/arcade_ui/arcade_countdown_overlay.gd")
const ArcadeAnnouncement = preload("res://addons/arcade_ui/arcade_announcement.gd")
const ArcadeHudBar = preload("res://addons/arcade_ui/arcade_hud_bar.gd")
const ArcadeSeriesOverlay = preload("res://addons/arcade_ui/arcade_series_overlay.gd")
const ArcadeThemes = preload("res://addons/arcade_ui/arcade_themes.gd")
const PlayerInputSlot = preload("res://addons/multiplayer_input/player_slot.gd")

@onready var view3d: ArenaView3D = $ArenaView3D
@onready var sfx: Sfx = $Sfx
@onready var hud: Label = get_node_or_null("UI/Hud")
@onready var banner: Label = get_node_or_null("UI/Banner")

var _touch_overlay: ClanBomberTouchOverlay
var _catalog := MapCatalog.new()
var _rotation := MapRotation.new()
var _rng := RandomNumberGenerator.new()
var _current_map := ""
var _world: SimWorld
var _clock_ms := 0.0
var _match := SimMatch.new()
var _scoreboard := Scoreboard.new()
var _round_over := false
var _intro := false
var _fast_forward := false
var _ff_btn: Button
var _hurry_started := false
var _hurry_beep_at := 0
var _hurry_threshold_ms := HURRY_LIMIT_MS
var _continue_unlock_at := 0
var _menu := GameMenu.new()
var _couch_lb := ArcadeLeaderboard.new("clanbomber")
var _rankings := ArcadeRankings.new("clanbomber")
var _lb_view: ArcadeLeaderboardView
var _shell: ArcadeMenuShell
var _pause_overlay: ArcadePauseOverlay
var _pause_theme_btn: Button
var _match_over_overlay: ArcadeMatchOverOverlay
var _name_modal: ArcadeNameModal
var _hud_bar: ArcadeHudBar
var _countdown_overlay: ArcadeCountdownOverlay
var _announcement: ArcadeAnnouncement
var _series_overlay: ArcadeSeriesOverlay
var _hud_player_ids: Array[int] = []
var _sudden_death_announced := false
var _slot_cards: Array[ArcadePlayerCard] = []
var _map_preview_cache: Dictionary = {}
var _map_idx: int = 0
var _map_name_lbl: Label
var _map_thumb_rect: TextureRect
var _map_toggle_btn: Button
var _map_order_btn: Button
var _map_dir_dialog: FileDialog
var _match_pts_btn: Button
var _series_controls: Dictionary = {}
var _series_mode: int = 1 # ArcadeTournament.Mode.FIRST_TO
var _fixed_rounds_target: int = 0
var _match_time_btn: Button
var _match_bomb_btn: Button
var _match_diseases_btn: Button
var _match_pos_btn: Button
var _match_shake_btn: Button
var _match_theme_btn: Button
var _match_mods_btn: Button
var _match_extras_btn: Button
var _mods_box: VBoxContainer
var _mods_mode_btn: Button
var _mods_blackout_btn: Button
var _mods_hyper_btn: Button
var _mods_maxpower_btn: Button
var _mods_ice_btn: Button
var _mods_back_btn: Button
var _extras_box: VBoxContainer
var _extras_preset_btn: Button
var _extras_toggle_btns: Dictionary = {}
var _extras_back_btn: Button
var _match_main_controls: Array[Control] = []
var _mods_submenu_open := false
var _extras_submenu_open := false
var _help_rich: RichTextLabel
var _help_tab_idx := 0
var _lb_lbl: Label
var _ais: Dictionary = {}
var _bgm := AudioStreamPlayer.new()
var _menu_music: AudioStream
var _game_music: AudioStream
var _theme_music: Dictionary = {}
var _hurry_music: AudioStream
var _blackout_music: AudioStream
var _round_blackout := false
const THEME_MUSIC_PATHS := {
	"classic": "res://assets/audio/music/music_standard.ogg",
	"kingston_yard": "res://assets/audio/music/music_negril.ogg",
	"soundsystem_yard": "res://assets/audio/music/music_kingston.ogg",
	"cyber_neon": "res://assets/audio/music/music_shibuya.ogg",
}
var _vignette: TextureRect


func _ready() -> void:
	var has_qa_shot := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			has_qa_shot = true
			break
	if not has_qa_shot:
		add_child(ArcadeLogoIntro.new())
	_setup_audio()
	add_child(_bgm)
	_menu_music = _load_looping_stream("res://assets/audio/music/music_menu.ogg")
	_game_music = _load_looping_stream("res://assets/audio/music/music_standard.ogg")
	for tid in THEME_MUSIC_PATHS.keys():
		var t_mpath := str(THEME_MUSIC_PATHS[tid])
		if ResourceLoader.exists(t_mpath):
			_theme_music[tid] = _load_looping_stream(t_mpath)
	_hurry_music = _load_looping_stream("res://assets/audio/music/music_hurry.ogg")
	_blackout_music = _load_looping_stream("res://assets/audio/music/music_blackout.ogg")
	_rng.randomize()
	var had_settings := FileAccess.file_exists(SETTINGS_PATH)
	_menu.config.load_from(SETTINGS_PATH, [] as Array[String])
	var slot_modes: Array[Dictionary] = []
	if not had_settings:
		slot_modes = ArcadeDefaults.detect_slot_modes(4)
	else:
		var saved_modes: Array[Dictionary] = []
		for i in range(4):
			var ctrl: int = _menu.config.slots[i]
			if ctrl >= GameConfig.Controller.PAD_1 and ctrl <= GameConfig.Controller.PAD_4:
				saved_modes.append({"kind": "gamepad", "device": ctrl - GameConfig.Controller.PAD_1})
			elif ctrl == GameConfig.Controller.KEYBOARD_1 or ctrl == GameConfig.Controller.KEYBOARD_2:
				saved_modes.append({"kind": "keyboard", "device": 0 if ctrl == GameConfig.Controller.KEYBOARD_1 else 1})
			else:
				saved_modes.append({"kind": "bot", "device": -1})
		slot_modes = ArcadeDefaults.reconcile_slot_modes(saved_modes)
	for i in range(4):
		if slot_modes[i]["kind"] == "gamepad":
			_menu.config.slots[i] = GameConfig.Controller.PAD_1 + int(slot_modes[i]["device"])
		elif slot_modes[i]["kind"] == "keyboard":
			_menu.config.slots[i] = GameConfig.Controller.KEYBOARD_1 if int(slot_modes[i]["device"]) == 0 else GameConfig.Controller.KEYBOARD_2
		else:
			_menu.config.slots[i] = GameConfig.Controller.AI
	_menu.config.external_map_dir = GameConfig.ensure_default_map_dir(_menu.config.external_map_dir)
	_menu.config.save_to(SETTINGS_PATH)
	_rebuild_catalog()
	_setup_vignette()
	var shared_theme := ArcadeTheme.build()
	_scoreboard.theme = shared_theme
	_menu.theme = shared_theme
	_menu.visible = false
	$UI.add_child(_scoreboard)
	$UI.add_child(_menu)
	_touch_overlay = ClanBomberTouchOverlay.new()
	_touch_overlay.name = "ClanBomberTouchOverlay"
	_touch_overlay.bomb_pressed.connect(_on_touch_bomb)
	_touch_overlay.pause_pressed.connect(_on_touch_pause)
	$UI.add_child(_touch_overlay)
	_build_fast_forward_ui()
	_build_couch_ui()
	_menu.start_requested.connect(_start_match)
	_menu.resume_requested.connect(_resume_game)
	_menu.quit_requested.connect(_quit_game)
	_menu.audio_changed.connect(_apply_audio_config)
	_menu.map_dir_changed.connect(_on_map_dir_changed)
	_apply_audio_config()
	if view3d:
		view3d.set_theme(_menu.config.arena_theme)
		view3d.set_blackout(_menu.config.blackout_mode)
	_open_menu()
	_handle_qa_cli_args()


func _handle_qa_cli_args() -> void:
	var shot_path := ""
	var map_name := ""
	var theme_arg := ""
	var wait_sec := 1.2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_path = arg.substr(7)
		elif arg.begins_with("--map="):
			map_name = arg.substr(6)
		elif arg.begins_with("--theme="):
			theme_arg = arg.substr(8)
		elif arg.begins_with("--wait="):
			wait_sec = maxf(0.1, float(arg.substr(7)))
	if shot_path.is_empty():
		return
	if not map_name.is_empty() and _catalog:
		if not _catalog.names.has(map_name) and _catalog.names.has(map_name + ".map"):
			map_name += ".map"
		if _catalog.names.has(map_name):
			_menu.config.map_pool = [map_name]
	if not theme_arg.is_empty():
		_menu.config.arena_theme = theme_arg
		if view3d:
			view3d.set_theme(theme_arg)
	if not _menu.config.is_startable():
		_menu.config.slots[0] = GameConfig.Controller.AI
		_menu.config.slots[1] = GameConfig.Controller.AI
	_start_match()
	await get_tree().create_timer(wait_sec).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(shot_path)
		print("[QA] Saved screenshot to %s (err=%d)" % [shot_path, err])
	get_tree().quit(0)


# Bündelt die mitgelieferten, den konfigurierten externen und den benutzerdefinierten Kartenordner.
func _rebuild_catalog() -> void:
	var dirs: Array[String] = [MAP_DIR]
	var external := _expanded_path(_menu.config.external_map_dir)
	if not external.is_empty():
		dirs.append(external)
	dirs.append(USER_MAP_DIR)
	_catalog = MapCatalog.load_dirs(dirs)
	_menu.catalog = _catalog
	var known: Array[String] = []
	for map in _menu.config.map_pool:
		if _catalog.names.has(map):
			known.append(map)
	_menu.config.map_pool = known
	if _menu.config.map_pool.is_empty():
		_menu.config.map_pool = _catalog.names.duplicate()


func _expanded_path(path: String) -> String:
	var value := path.strip_edges()
	var home := OS.get_environment("HOME") if OS.has_environment("HOME") else OS.get_environment("USERPROFILE")
	if not home.is_empty():
		if value == "~":
			return home
		elif value.begins_with("~/") or value.begins_with("~\\"):
			return home.path_join(value.substr(2))
	return value


func _on_map_dir_changed(_path: String) -> void:
	_menu.config.save_to(SETTINGS_PATH)
	_rebuild_catalog()
	_menu.refresh()


func _setup_audio() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var idx := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		var idx := AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	_bgm.bus = "Music"


func _apply_audio_config() -> void:
	var music_bus := AudioServer.get_bus_index("Music")
	if music_bus >= 0:
		AudioServer.set_bus_mute(music_bus, not _menu.config.is_music_enabled())
		AudioServer.set_bus_volume_db(music_bus, _menu.config.music_db())
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus >= 0:
		AudioServer.set_bus_mute(sfx_bus, not _menu.config.is_sfx_enabled())
		AudioServer.set_bus_volume_db(sfx_bus, _menu.config.sfx_db())
	if view3d != null and view3d.effects != null:
		view3d.effects.shake_multiplier = _menu.config.shake_multiplier()


func _setup_vignette() -> void:
	_vignette = TextureRect.new()
	_vignette.name = "TensionVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var grad := Gradient.new()
	grad.colors = [Color(0.85, 0.05, 0.05, 0.0), Color(0.95, 0.02, 0.02, 0.85)]
	grad.offsets = [0.42, 1.0]
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(1.0, 1.0)
	grad_tex.width = 256
	grad_tex.height = 256
	_vignette.texture = grad_tex
	_vignette.modulate.a = 0.0
	$UI.add_child(_vignette)


func _load_looping_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


func _game_music_for_theme(theme_id: String) -> AudioStream:
	if _round_blackout and _blackout_music != null:
		return _blackout_music
	if _theme_music.has(theme_id) and _theme_music[theme_id] != null:
		return _theme_music[theme_id]
	return _game_music


func _play_music(stream: AudioStream, volume_db := -8.0) -> void:
	if stream == null or _bgm.stream == stream:
		return
	if DisplayServer.get_name() == "headless":
		return  # keine Musik in Tests/CI -> keine offenen Playbacks beim Beenden
	_bgm.stream = stream
	_bgm.volume_db = volume_db
	_bgm.play()


func _open_menu() -> void:
	if _touch_overlay:
		_touch_overlay.set_gameplay_active(false)
	if _pause_overlay:
		_pause_overlay.visible = false
		get_tree().paused = false
	if _match_over_overlay:
		_match_over_overlay.visible = false
	if _series_overlay:
		_series_overlay.visible = false
	if _hud_bar:
		_hud_bar.visible = false
	if _announcement:
		_announcement.visible = false
	_set_fast_forward(false)
	if view3d != null and view3d.effects != null:
		view3d.effects.cancel_hitstop()
	if _vignette != null:
		_vignette.modulate.a = 0.0
	_stop_all_rumble()
	_menu.is_game_active = (_world != null and not _round_over and not _scoreboard.visible)
	_play_music(_menu_music, -8.0)
	_refresh_couch_shell()
	if _shell:
		_shell.visible = true
		_shell.show_page(ArcadeMenuShell.Page.MAIN)


func _resume_game() -> void:
	if _shell:
		_shell.visible = false
	if _touch_overlay:
		_touch_overlay.set_gameplay_active(true)
	_set_fast_forward(false)
	if view3d != null and view3d.effects != null:
		view3d.effects.cancel_hitstop()
	_menu.config.save_to(SETTINGS_PATH)
	_play_music(_game_music_for_theme(_menu.config.arena_theme), -10.0)


func _on_touch_pause() -> void:
	if _pause_overlay and _pause_overlay.visible:
		_pause_overlay.close()
	elif _world != null and not _round_over and not _scoreboard.visible and (_shell == null or not _shell.visible):
		if _pause_overlay:
			_pause_overlay.open()
		else:
			_open_menu()


func _quit_game() -> void:
	_menu.config.save_to(SETTINGS_PATH)
	ArcadeDefaults.quit_cleanly(get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_menu.config.save_to(SETTINGS_PATH)


func _populate_rankings(_box: VBoxContainer = null) -> void:
	if _lb_view:
		_lb_view.refresh()


func _record_match_rankings() -> void:
	var active_count := 0
	for slot in GameConfig.SLOT_COUNT:
		if _menu.config.slots[slot] != GameConfig.Controller.OFF:
			active_count += 1
	var opponents := maxi(1, active_count - 1)
	for slot in GameConfig.SLOT_COUNT:
		if _menu.config.slots[slot] != GameConfig.Controller.OFF and _menu.config.slots[slot] != GameConfig.Controller.AI:
			var id := slot + 1
			var won := _match.match_winner == id or (_match.winning_team > 0 and _match.team_of(id) == _match.winning_team)
			_rankings.record_result(_menu.config.name_of(slot), {
				"wins": int(won),
				"kills": _match.kills_of(id),
				"points": _match.points_of(id),
				"rounds": _match.rounds_played,
				"opponents": opponents,
			})


# Anzeigenamen der Spieler (Spieler-ID = Platz + 1).
func _names() -> Dictionary:
	var result: Dictionary = {}
	for slot in GameConfig.SLOT_COUNT:
		result[slot + 1] = _menu.config.name_of(slot)
	return result


func _player_name(id: int) -> String:
	return _menu.config.name_of(id - 1)


# Lädt die Karte für die nächste Runde: mit `advance` die nächste Karte der Kartenauswahl (zufällig oder der
# Reihe nach laut Menü), sonst dieselbe Karte neu.
func _load_map(advance: bool) -> void:
	if _match.state == SimMatch.State.MATCH_OVER:
		var winner_name := _player_name(_match.match_winner) if _match.match_winner > 0 else ""
		var lb_box_node := _shell.find_child("LbBox", true, false) as VBoxContainer if _shell else null
		if lb_box_node:
			_populate_rankings(lb_box_node)
		if _match_over_overlay:
			var wtxt := "🏆 SIEGER: %s 🏆" % winner_name if winner_name != "" else "🏆 MATCH VORBEI 🏆"
			_match_over_overlay.open(wtxt, "", "▶ REMATCH", _build_bomber_standings())
			return
		_match.reset()
	_match.start_next_round()
	_scoreboard.visible = false
	var config := _menu.config
	var playable := _catalog.playable(config.active_slots())
	if playable.is_empty():
		banner.text = I18n.text("MENU_BLOCKER_NO_MAP") if TranslationServer.get_locale().begins_with("de") else "No suitable map found"
		return
	var map_name := _current_map
	if advance or not playable.has(map_name):
		var pool := config.effective_pool(playable)
		map_name = _rotation.next(pool, _rng) if config.random_order else _rotation.next_in_order(pool)
	if not _try_load_map(map_name):
		if TranslationServer.get_locale().begins_with("de"):
			banner.text = "Karte %s konnte nicht geladen werden" % map_name.get_basename()
		else:
			banner.text = "Map %s could not be loaded" % map_name.get_basename()


func _try_load_map(map_name: String) -> bool:
	var path := _catalog.file_path(map_name)
	if path.is_empty() or not FileAccess.file_exists(path):
		path = "%s/%s" % [MAP_DIR, map_name]
	var text := FileAccess.get_file_as_string(path)
	var data := MapParser.parse(text, _rng)
	if not data.is_valid():
		return false
	var config := _menu.config
	var active := config.active_slots()
	for slot in active:
		if not data.starts.has(slot):
			return false
	_world = SimWorld.new(SimBoard.from_map(data), _rng)
	_world.round_time_ms = config.round_time_ms()
	_world.bomb_countdown_ms = config.bomb_countdown_ms
	_world.disabled_extras = config.disabled_extras_list()
	_hurry_threshold_ms = mini(HURRY_LIMIT_MS, maxi(3000, _world.round_time_ms - 5000))
	_ais.clear()
	var starts := data.start_cells(active, config.random_positions, _rng)
	for slot in active:
		var team := config.effective_team(slot)
		var start: Vector2i = starts[slot]
		_world.add_player(slot + 1, start, team)
		_match.set_team(slot + 1, team)
		if config.slots[slot] == GameConfig.Controller.AI:
			_ais[slot + 1] = SimAI.new(slot + 1)
	_match.register_players(_world.players.keys())
	var active_mods := config.resolve_round_mods(_rng)
	_world.apply_round_mods(active_mods)
	_current_map = map_name
	_connect_sounds()
	view3d.bind(_world)
	_round_blackout = bool(active_mods["blackout"])
	if _round_blackout and not _world.disabled_extras.has(SimExtra.Type.BLACKOUT):
		_world.disabled_extras.append(SimExtra.Type.BLACKOUT)
	view3d.set_blackout(_round_blackout)
	view3d.set_ice_age(bool(active_mods["ice_age"]))
	_play_music(_game_music_for_theme(_menu.config.arena_theme), -10.0)
	view3d.effects.shake_multiplier = _menu.config.shake_multiplier()
	view3d.play_intro(INTRO_DURATION_S)
	_intro = true
	_round_over = false
	_hurry_started = false
	_sudden_death_announced = false
	_hurry_beep_at = 0
	if _vignette != null:
		_vignette.modulate.a = 0.0
	if _series_overlay:
		_series_overlay.visible = false
	if hud:
		hud.visible = false
	if banner:
		banner.visible = false
	if _hud_bar:
		var h_names: Array[String] = []
		var h_cols: Array[Color] = []
		_hud_player_ids.clear()
		for slot in active:
			var pid := slot + 1
			_hud_player_ids.append(pid)
			h_names.append(_player_name(pid))
			h_cols.append(ArenaView3D.PLAYER_COLORS[slot % ArenaView3D.PLAYER_COLORS.size()])
		_hud_bar.setup_slots(h_names, h_cols, _hud_player_ids.size())
		_hud_bar.set_compact(true)
		_hud_bar.set_center_subtitle(map_name.get_basename().to_upper())
		_hud_bar.set_arcade_accent(ArcadeThemes.accent_color(_menu.config.arena_theme))
		for hi in range(_hud_player_ids.size()):
			var pid := _hud_player_ids[hi]
			_hud_bar.set_score(hi, int(_match.points.get(pid, 0)))
		_sync_hud_player_statuses()
		_hud_bar.set_timer(_world.round_time_ms / 1000.0)
		_hud_bar.visible = true
	if _countdown_overlay:
		_countdown_overlay.start(["3", "2", "1", "GO!"], 0.38)
	if _announcement:
		var mod_tags := _format_active_mods(active_mods)
		var sub := I18n.text("BANNER_MAP_BY") % data.author
		if mod_tags != "":
			sub = "%s  •  %s" % [mod_tags, sub]
		_announcement.show_banner(map_name.get_basename(), sub, ArcadeThemes.accent_color(_menu.config.arena_theme), 1.6 if mod_tags != "" else 1.4)
	_showing_map_banner = true
	_update_countdown()
	return true


func _physics_process(delta: float) -> void:
	if _world == null or _scoreboard.visible or _menu.visible or (_shell != null and _shell.visible) or (_pause_overlay != null and _pause_overlay.visible) or (_match_over_overlay != null and _match_over_overlay.visible) or (_series_overlay != null and _series_overlay.visible):
		return
	if _intro:
		if view3d.is_intro_running():
			_update_countdown()
			return
		_intro = false
		_showing_map_banner = false
		sfx.play("land")
		sfx.play("voice/go")
	_apply_human_input()
	_clock_ms += delta * 1000.0
	var whole := int(_clock_ms)
	_clock_ms -= whole
	while whole > 0:
		var step_ms := mini(whole, 20)
		whole -= step_ms
		for ai: SimAI in _ais.values():
			ai.update(_world, step_ms)
		_world.tick(step_ms)
	_update_hurry()
	_update_countdown()
	_check_round_end()
	_update_fast_forward_state()


func _input(event: InputEvent) -> void:
	var menu_active := _menu.visible or _scoreboard.visible \
		or (_shell != null and _shell.visible) \
		or (_pause_overlay != null and _pause_overlay.visible) \
		or (_match_over_overlay != null and _match_over_overlay.visible) \
		or (_series_overlay != null and _series_overlay.visible) \
		or (_name_modal != null and _name_modal.visible)
	if menu_active and not ArcadeNav.is_primary_joypad_event(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return

	var is_cancel := false
	if event is InputEventKey:
		var k := event as InputEventKey
		var code := k.physical_keycode if k.keycode == 0 else k.keycode
		if code == KEY_ESCAPE:
			is_cancel = true
	elif event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if b.button_index == JOY_BUTTON_START:
			is_cancel = true

	if is_cancel or event.is_action_pressed("ui_cancel"):
		if _name_modal and _name_modal.visible:
			return
		if _pause_overlay and _pause_overlay.visible:
			return
		if _match_over_overlay and _match_over_overlay.visible:
			return
		if _scoreboard.visible:
			_scoreboard.visible = false
			_open_menu()
			get_viewport().set_input_as_handled()
			return
		if _shell and _shell.visible:
			if _shell.current_page != ArcadeMenuShell.Page.MAIN:
				_shell.show_page(ArcadeMenuShell.Page.MAIN)
			elif _menu.is_game_active:
				_resume_game()
			get_viewport().set_input_as_handled()
			return
		if _world != null:
			_set_fast_forward(false)
			if _touch_overlay:
				_touch_overlay.set_gameplay_active(false)
			if _pause_overlay:
				_pause_overlay.open()
			else:
				_open_menu()
			get_viewport().set_input_as_handled()
			return

	if _scoreboard.visible:
		_handle_scoreboard_input(event)
		return

	if _shell != null and _shell.visible and _shell.current_page == ArcadeMenuShell.Page.MATCH:
		var step := -1 if event.is_action_pressed("ui_left") else (1 if event.is_action_pressed("ui_right") else 0)
		if step != 0 and _adjust_match_option(get_viewport().gui_get_focus_owner(), step, false):
			sfx.play("ui_select", -8.0)
			get_viewport().set_input_as_handled()
			return

	if (_shell != null and _shell.visible) or (_pause_overlay != null and _pause_overlay.visible) or (_match_over_overlay != null and _match_over_overlay.visible) or (_series_overlay != null and _series_overlay.visible):
		return
	if _menu.visible:
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
			if ArcadeNav.activate_focused(get_viewport()):
				get_viewport().set_input_as_handled()
				return
		return
	if _world == null or _intro:
		return

	if _can_fast_forward():
		var toggle_ff := false
		if event is InputEventKey:
			var ff_key := event as InputEventKey
			var ff_code := ff_key.physical_keycode if ff_key.keycode == 0 else ff_key.keycode
			if ff_code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				toggle_ff = true
		elif event is InputEventJoypadButton:
			if (event as InputEventJoypadButton).button_index == JOY_BUTTON_A:
				toggle_ff = true
		if toggle_ff:
			_toggle_fast_forward()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.keycode == 0 else key.keycode
		match code:
			KEY_SPACE:
				_bomb_for_controller(GameConfig.Controller.KEYBOARD_1)
			KEY_E:
				_special_for_controller(GameConfig.Controller.KEYBOARD_1)
			KEY_ENTER, KEY_KP_ENTER:
				_bomb_for_controller(GameConfig.Controller.KEYBOARD_2)
			KEY_SHIFT:
				if key.location == KEY_LOCATION_RIGHT:
					_special_for_controller(GameConfig.Controller.KEYBOARD_2)
			KEY_KP_0:
				_special_for_controller(GameConfig.Controller.KEYBOARD_2)
			KEY_O:
				if _touch_overlay:
					var active = _touch_overlay.toggle_touch_overlay()
					banner.text = I18n.text("BANNER_TOUCH") % I18n.text("STATE_ON" if active else "STATE_OFF")
			KEY_M:
				_menu.config.toggle_music_mute()
				_apply_audio_config()
				banner.text = I18n.text("BANNER_MUSIC") % _menu.config.music_label()
			KEY_F4:
				_menu.config.toggle_sfx_mute()
				_apply_audio_config()
				banner.text = I18n.text("BANNER_SFX") % _menu.config.sfx_label()
				if _menu.config.is_sfx_enabled():
					sfx.play("ui_select")
			KEY_N:
				_load_map(true)  # Testhilfe: nächste Karte der Auswahl
			KEY_R:
				_load_map(false)
			KEY_F5:
				_match.reset()
				_load_map(false)
			KEY_F3:
				_world.round_time_ms = mini(_world.round_time_ms, 2000)
			KEY_F1:
				_debug_spawn_extras()
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if button.button_index == JOY_BUTTON_A:
			_bomb_for_controller(GameConfig.Controller.PAD_1 + button.device)
		elif button.button_index == JOY_BUTTON_B:
			_special_for_controller(GameConfig.Controller.PAD_1 + button.device)


func _handle_scoreboard_input(event: InputEvent) -> void:
	if _scoreboard.is_match_over():
		_handle_match_over_input(event)
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.keycode == 0 else key.keycode
		if Time.get_ticks_msec() >= _continue_unlock_at and code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_continue_after_scoreboard()
		elif code == KEY_F5:
			_match.reset()
			_load_map(false)
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if button.button_index == JOY_BUTTON_A and Time.get_ticks_msec() >= _continue_unlock_at:
			_continue_after_scoreboard()


# Sieger-Bildschirm: ↑↓ wählen zwischen I18n.text("SCOREBOARD_NEW_MATCH") und I18n.text("SCOREBOARD_BACK_TO_MENU"), Leertaste/Enter/A bestätigt.
func _handle_match_over_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		_scoreboard.move_selection(-1)
		sfx.play("ui_select", -8.0)
	elif event.is_action_pressed("ui_down"):
		_scoreboard.move_selection(1)
		sfx.play("ui_select", -8.0)
	elif Time.get_ticks_msec() >= _continue_unlock_at and _is_confirm(event):
		match _scoreboard.selected_action():
			Scoreboard.Action.NEW_MATCH:
				_start_match()
			Scoreboard.Action.MENU:
				sfx.play("ui_select")
				_scoreboard.visible = false
				_open_menu()
	elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F5:
		_start_match()


func _is_confirm(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.keycode == 0 else key.keycode
		return code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == JOY_BUTTON_A
	return false


func _continue_after_scoreboard() -> void:
	sfx.play("ui_select")
	_load_map(true)


# Neues Match mit den Menüeinstellungen; die Karten laufen nach der Kartenauswahl (zufällig oder der Reihe nach),
# nach jeder Runde folgt die nächste.
func _start_match() -> void:
	if _menu == null or not _menu.config.is_startable():
		sfx.play("ui_back")
		_refresh_couch_shell()
		return
	if _shell:
		_shell.visible = false
	if _pause_overlay:
		_pause_overlay.visible = false
		get_tree().paused = false
	if _match_over_overlay:
		_match_over_overlay.visible = false
	_scoreboard.visible = false
	if _touch_overlay:
		_touch_overlay.set_gameplay_active(true)
	_set_fast_forward(false)
	if view3d != null and view3d.effects != null:
		view3d.effects.cancel_hitstop()
	_stop_all_rumble()
	var config := _menu.config
	config.save_to(SETTINGS_PATH)
	_menu.is_game_active = true
	_match = SimMatch.new(config.points_to_win)
	_rotation.reset()
	_current_map = ""
	_load_map(true)
	_play_music(_game_music_for_theme(_menu.config.arena_theme), -10.0)
	sfx.play("ui_select")


func _get_touch_player_slot() -> int:
	var config := _menu.config
	var kb1_slot := config.slots.find(GameConfig.Controller.KEYBOARD_1)
	if kb1_slot >= 0:
		return kb1_slot
	for slot in GameConfig.SLOT_COUNT:
		if config.slots[slot] != GameConfig.Controller.AI and config.slots[slot] != GameConfig.Controller.OFF:
			return slot
	return 0


func _on_touch_bomb() -> void:
	var slot := _get_touch_player_slot()
	if slot >= 0 and slot < GameConfig.SLOT_COUNT:
		_world.action_bomb(slot + 1)


func _bomb_for_controller(controller: int) -> void:
	var slot := _menu.config.slots.find(controller)
	if slot >= 0:
		_world.action_bomb(slot + 1)


func _special_for_controller(controller: int) -> void:
	var slot := _menu.config.slots.find(controller)
	if slot >= 0:
		_world.action_special(slot + 1)


func _vector_to_dir4(v: Vector2) -> Vector2i:
	if v.length() < 0.2:
		return Vector2i.ZERO
	if absf(v.x) > absf(v.y):
		return Vector2i(int(signf(v.x)), 0)
	return Vector2i(0, int(signf(v.y)))


func _apply_human_input() -> void:
	var config := _menu.config
	var touch_slot := _get_touch_player_slot()
	for slot in GameConfig.SLOT_COUNT:
		var direction := Vector2i.ZERO
		match config.slots[slot]:
			GameConfig.Controller.KEYBOARD_1:
				direction = _axis(KEY_A, KEY_D, KEY_W, KEY_S)
			GameConfig.Controller.KEYBOARD_2:
				direction = _axis(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN)
			GameConfig.Controller.PAD_1, GameConfig.Controller.PAD_2, GameConfig.Controller.PAD_3, GameConfig.Controller.PAD_4, GameConfig.Controller.PAD_5, GameConfig.Controller.PAD_6, GameConfig.Controller.PAD_7, GameConfig.Controller.PAD_8:
				direction = _pad_axis(config.pad_device(slot))
			_:
				continue
		if slot == touch_slot and _touch_overlay and _touch_overlay.current_direction != Vector2i.ZERO:
			direction = _touch_overlay.current_direction
		_world.set_move_dir(slot + 1, direction)


# D-Pad hat Vorrang vor dem linken Stick; der Stick läuft nur auf einer Achse (4 Richtungen, wie die Simulation).
func _pad_axis(device: int) -> Vector2i:
	var x := int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT))
	var y := int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP))
	if x != 0 or y != 0:
		return Vector2i(x, y)
	var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if stick.length() < PAD_DEADZONE:
		return Vector2i.ZERO
	if absf(stick.x) > absf(stick.y):
		return Vector2i(int(signf(stick.x)), 0)
	return Vector2i(0, int(signf(stick.y)))


func _axis(left: Key, right: Key, up: Key, down: Key) -> Vector2i:
	var x := int(Input.is_physical_key_pressed(right)) - int(Input.is_physical_key_pressed(left))
	var y := int(Input.is_physical_key_pressed(down)) - int(Input.is_physical_key_pressed(up))
	return Vector2i(x, y)


func _on_player_died(player_id: int, _killer_id: int) -> void:
	banner.text = I18n.text("BANNER_PLAYER_DIED") % _player_name(player_id)
	sfx.play("death")
	if view3d != null and view3d.effects != null:
		view3d.effects.hitstop(0.065, 0.05)
	_rumble_player(player_id, 0.9, 0.7, 0.4)


func _connect_sounds() -> void:
	_world.player_died.connect(_on_player_died)
	_world.player_falling.connect(func(id: int) -> void:
		banner.text = I18n.text("BANNER_PLAYER_FELL") % _player_name(id)
		sfx.play("death", -2.0)
		_rumble_player(id, 0.5, 0.5, 0.25))
	_world.bomb_placed.connect(func(_b: SimBomb) -> void: sfx.play("bomb_place", -4.0))
	_world.bomb_exploded.connect(func(_b: SimBomb, e: SimExplosion) -> void:
		sfx.play("explosion")
		if view3d != null and view3d.effects != null:
			view3d.effects.hitstop(0.035, 0.05)
		_rumble_explosion(e.origin))
	_world.box_destroyed.connect(func(_c: Vector2i) -> void: sfx.play("box_break", -6.0))
	_world.extra_collected.connect(func(_id: int, type: int) -> void:
		sfx.play("disease" if type in ArenaView3D.DISEASES else "extra_pickup"))
	_world.bomb_kicked.connect(func(_b: SimBomb) -> void: sfx.play("kick"))
	_world.bomb_thrown.connect(func(_b: SimBomb) -> void: sfx.play("throw"))
	_world.bomb_landed.connect(func(_b: SimBomb) -> void: sfx.play("land"))
	_world.bomb_trapped.connect(func(_b: SimBomb) -> void: sfx.play("trap"))
	_world.player_teleported.connect(func(_id: int, _from: Vector2i, _to: Vector2i) -> void: sfx.play("throw", -4.0))
	_world.sudden_death_started.connect(func() -> void:
		banner.text = I18n.text("SUDDEN_DEATH") + "!"
		sfx.play("voice/hurry_up"))
	_world.tile_vanishing.connect(func(_c: Vector2i) -> void: sfx.play("box_break", -3.0))


func _stop_all_rumble() -> void:
	for dev in 8:
		Input.stop_joy_vibration(dev)


func _rumble_player(slot_or_id: int, weak: float, strong: float, duration: float) -> void:
	var mult := _menu.config.shake_multiplier()
	if mult <= 0.0:
		return
	var slot := slot_or_id - 1 if slot_or_id > 0 else slot_or_id
	var dev := _menu.config.pad_device(slot)
	if dev >= 0:
		Input.start_joy_vibration(dev, weak * mult, strong * mult, duration)


func _rumble_explosion(origin: Vector2i) -> void:
	var mult := _menu.config.shake_multiplier()
	if mult <= 0.0 or _world == null:
		return
	for id: int in _world.players:
		var player: SimPlayer = _world.players[id]
		if not player.alive:
			continue
		var dev := _menu.config.pad_device(id - 1)
		if dev < 0:
			continue
		var dist := origin.distance_to(player.cell)
		if dist <= 8.0:
			var factor := clampf(1.0 - (dist / 8.0), 0.0, 1.0)
			Input.start_joy_vibration(dev, 0.40 * factor * mult, 0.65 * factor * mult, 0.18)


func _update_hurry() -> void:
	if _round_over or _world == null:
		if _vignette != null:
			_vignette.modulate.a = 0.0
		return
	if _world.is_sudden_death():
		if _hurry_started:
			_hurry_started = false
			if banner:
				banner.modulate = Color.WHITE
		if not _sudden_death_announced:
			_sudden_death_announced = true
			if _announcement:
				_announcement.show_banner(I18n.text("SUDDEN_DEATH") + "!", "", Color(1.0, 0.25, 0.25), 1.7)
		if _vignette != null:
			_vignette.modulate.a = 0.0
		return

	if _vignette != null:
		if _world.round_time_ms <= 10000:
			var progress := 1.0 - (_world.round_time_ms / 10000.0)
			var freq: float = 1.6 + progress * 2.2
			var pulse: float = absf(sin(Time.get_ticks_msec() * 0.001 * TAU * freq))
			_vignette.modulate.a = (0.18 + 0.38 * progress) * pulse
		else:
			_vignette.modulate.a = 0.0

	if _world.round_time_ms > _hurry_threshold_ms:
		return
	if not _hurry_started:
		_hurry_started = true
		if _hurry_music != null:
			_play_music(_hurry_music, -8.0)
		if _announcement:
			_announcement.show_banner(I18n.text("HURRY_UP"), "", Color(1.0, 0.72, 0.2), 1.5)
		_hurry_beep_at = 0
	if Time.get_ticks_msec() >= _hurry_beep_at:
		_hurry_beep_at = Time.get_ticks_msec() + HURRY_BEEP_INTERVAL_MS
		sfx.play("ui_select", -6.0)
	var blink := 0.45 + 0.55 * absf(sin(Time.get_ticks_msec() / 180.0))
	banner.modulate = Color(1.0, 0.85, 0.3, blink)


var _showing_map_banner := false

func _update_countdown() -> void:
	if _world == null or _round_over:
		return
	if _hud_bar:
		if _world.is_sudden_death():
			_hud_bar.set_center_text("SUDDEN")
		else:
			_hud_bar.set_timer(_world.round_time_ms / 1000.0)
		_sync_hud_player_statuses()


func _mini_meter(cur: int, start_val: int, max_val: int) -> String:
	const WIDTH := 4
	var span := maxi(1, max_val - start_val)
	var progress := clampi(cur - start_val, 0, span)
	var filled := 0
	if progress >= span:
		filled = WIDTH
	elif progress > 0:
		filled = clampi(roundi(float(progress) / float(span) * float(WIDTH)), 1, WIDTH - 1)
	return "▮".repeat(filled) + "▯".repeat(WIDTH - filled)


func _sync_hud_player_statuses() -> void:
	if _hud_bar == null or _world == null:
		return
	for hi in range(_hud_player_ids.size()):
		var pid := _hud_player_ids[hi]
		var p: SimPlayer = _world.players.get(pid)
		if p == null or not p.alive:
			_hud_bar.set_status(hi, "💀 AUS", Color(0.62, 0.66, 0.74, 0.70))
			continue
		var txt := "💣%s  🔥%s  ⚡%s" % [
			_mini_meter(p.max_bombs, SimConstants.START_BOMBS, SimConstants.MAX_BOMBS),
			_mini_meter(p.power, SimConstants.START_POWER, SimConstants.MAX_POWER),
			_mini_meter(p.skateboards, 0, SimConstants.MAX_SKATEBOARDS),
		]
		if p.can_kick:
			txt += "  🥾"
		if p.can_glove:
			txt += "  🧤"
		if p.can_pierce:
			txt += "  🗡️"
		if p.can_line_bomb:
			txt += "  🧨"
		if p.has_shield:
			txt += "  🛡️"
		if p.can_remote:
			txt += "  📡"
		var col := Color(0.84, 0.90, 0.98, 0.92)
		match p.disease:
			SimExtra.Type.OVERDRIVE:
				txt += "  ☣️⚡RASEN"
				col = Color(1.0, 0.45, 0.38, 0.98)
			SimExtra.Type.REVERSE:
				txt += "  ☣️🔀VERKEHRT"
				col = Color(1.0, 0.45, 0.38, 0.98)
			SimExtra.Type.AUTOBOMB:
				txt += "  ☣️💣DAUERBOMBE"
				col = Color(1.0, 0.45, 0.38, 0.98)
			SimExtra.Type.SLOW:
				txt += "  ☣️🐌SCHLEICH"
				col = Color(1.0, 0.45, 0.38, 0.98)
			SimExtra.Type.NO_BOMB:
				txt += "  ☣️🚫LADEHEMM"
				col = Color(1.0, 0.45, 0.38, 0.98)
			SimExtra.Type.SHORT_FUSE:
				txt += "  ☣️⏱️KURZ-LUNTE"
				col = Color(1.0, 0.45, 0.38, 0.98)
			SimExtra.Type.WEAK_FLAME:
				txt += "  ☣️🕯️MINIFLAMME"
				col = Color(1.0, 0.45, 0.38, 0.98)
		_hud_bar.set_status(hi, txt, col)


func _check_round_end() -> void:
	if _round_over or not _match.update(_world):
		return
	_round_over = true
	_hurry_started = false
	if _touch_overlay:
		_touch_overlay.set_gameplay_active(false)
	if _vignette != null:
		_vignette.modulate.a = 0.0
	_set_fast_forward(false)
	if view3d != null and view3d.effects != null:
		view3d.effects.cancel_hitstop()
	_stop_all_rumble()
	banner.modulate = Color.WHITE
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.offset_left = 8.0
	banner.offset_right = -8.0
	banner.text = ""
	_continue_unlock_at = Time.get_ticks_msec() + CONTINUE_LOCK_MS
	if _fixed_rounds_target > 0 and _match.rounds_played >= _fixed_rounds_target and _match.state != SimMatch.State.MATCH_OVER:
		_match.state = SimMatch.State.MATCH_OVER
		var best_id := 0
		var best_sc := -1
		for pid in _match.points.keys():
			if int(_match.points[pid]) > best_sc:
				best_sc = int(_match.points[pid])
				best_id = pid
		_match.match_winner = best_id
	if _match.state == SimMatch.State.MATCH_OVER:
		var winner_name := _player_name(_match.match_winner) if _match.match_winner > 0 else ""
		_record_match_rankings()
		var lb_box_node := _shell.find_child("LbBox", true, false) as VBoxContainer if _shell else null
		if lb_box_node:
			_populate_rankings(lb_box_node)
		if _match_over_overlay:
			var wtxt := "🏆 SIEGER: %s 🏆" % winner_name if winner_name != "" else "🏆 MATCH VORBEI 🏆"
			_match_over_overlay.open(wtxt, "", "▶ REMATCH", _build_bomber_standings())
			return
		sfx.play("voice/you_win")
	elif _match.last_winners.is_empty():
		sfx.play("voice/its_a_tie")
	else:
		sfx.play("round_end")

	if not _match.last_winners.is_empty() and view3d != null and view3d.effects != null:
		for wid: int in _match.last_winners:
			var wpos := view3d.player_world_pos(wid)
			if wpos != Vector3.ZERO:
				view3d.effects.confetti(wpos)
		view3d.effects.hitstop(0.55, 0.35)

	if _hud_bar:
		_hud_bar.visible = false
	if _series_overlay:
		var subtitle := ""
		if not _match.last_winners.is_empty():
			var w_names: Array[String] = []
			for wid: int in _match.last_winners:
				w_names.append(_player_name(wid))
			subtitle = "🏆 RUNDE GEWONNEN: %s" % ", ".join(w_names)
		else:
			subtitle = "UNENTSCHIEDEN!"
		_series_overlay.open(_match.rounds_played, _build_bomber_standings(), subtitle)
	else:
		_scoreboard.show_result(_match, _names())


# Testhilfe (F1): legt jeden Extra-Typ in eine Reihe neben Spieler 1.
func _debug_spawn_extras() -> void:
	var origin: Vector2i = _world.players[1].cell
	var type := 0
	for cell in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		var target: Vector2i = origin + cell
		if not _world.board.is_blocking(target) and type < 8:
			_world.extras[target] = type
		type += 1


func _build_couch_ui() -> void:
	_hud_bar = ArcadeHudBar.new()
	_hud_bar.visible = false
	$UI.add_child(_hud_bar)

	_announcement = ArcadeAnnouncement.new()
	$UI.add_child(_announcement)

	_countdown_overlay = ArcadeCountdownOverlay.new()
	$UI.add_child(_countdown_overlay)

	_series_overlay = ArcadeSeriesOverlay.new()
	_series_overlay.next_round_pressed.connect(_continue_after_scoreboard)
	_series_overlay.lobby_pressed.connect(_open_menu)
	$UI.add_child(_series_overlay)

	_shell = ArcadeMenuShell.new("YARD BOMBER")
	_shell.auto_lobby_music = false
	_shell.apply_theme_preset(ArcadeTheme.Preset.CRIMSON)
	if _shell._title_lbl:
		_shell._title_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.18))
	_shell.start_requested.connect(_start_match)
	_shell.master_volume_changed.connect(func(v: float) -> void:
		AudioServer.set_bus_volume_db(0, -80.0 if v <= 0.001 else linear_to_db(v))
	)
	_shell.music_volume_changed.connect(func(v: float) -> void:
		var mb := AudioServer.get_bus_index(&"Music")
		if mb >= 0:
			AudioServer.set_bus_mute(mb, v <= 0.001)
			AudioServer.set_bus_volume_db(mb, -80.0 if v <= 0.001 else linear_to_db(v))
	)
	_shell.sfx_volume_changed.connect(func(v: float) -> void:
		var sb := AudioServer.get_bus_index(&"SFX")
		if sb >= 0:
			AudioServer.set_bus_mute(sb, v <= 0.001)
			AudioServer.set_bus_volume_db(sb, -80.0 if v <= 0.001 else linear_to_db(v))
	)
	_shell.touch_toggled.connect(func() -> void:
		if _touch_overlay:
			_touch_overlay.toggle_touch_overlay()
	)
	$UI.add_child(_shell)

	# Subpage: PLAYERS (4 ArcadePlayerCards mit Name, Team, Steuerung)
	_slot_cards.clear()
	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 14)
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shell.players_box.add_child(cards_row)
	for i in range(4):
		var pcol: Color = ArenaView3D.PLAYER_COLORS[i]
		var card := ArcadePlayerCard.new(i, pcol, true)
		card.custom_minimum_size = Vector2(205, 310)
		card.name_clicked.connect(func(idx: int) -> void:
			if _name_modal:
				_name_modal.open(idx, _menu.config.name_of(idx), _couch_lb.data.get("recent_names", []))
		)
		card.team_toggled.connect(_cycle_clan_team)
		card.control_cycled.connect(_cycle_clan_ctrl)
		cards_row.add_child(card)
		card.set_title("SPIELER %d" % (i + 1), pcol)
		_slot_cards.append(card)

	# Subpage: ARENA (Karten-Pool mit Filter & Vorschau via ArcadeArenaPicker)
	var picker := ArcadeArenaPicker.new()
	picker.name = "ClanArenaPicker"
	picker.min_enabled = 0
	_shell.arena_box.add_child(picker)
	picker.set_extra_actions([
		{"id": "order", "label": "REIHENFOLGE: ZUFÄLLIG" if _menu.config.random_order else "REIHENFOLGE: DER REIHE NACH"},
		{"id": "dir", "label": "KARTENORDNER"},
	])
	picker.pool_changed.connect(func(enabled_ids: Array[String]) -> void:
		_menu.config.map_pool = enabled_ids.duplicate()
		_menu.config.save_to(SETTINGS_PATH)
		_refresh_couch_shell()
	)
	picker.action_pressed.connect(func(action_id: String) -> void:
		if action_id == "order":
			_menu.config.random_order = not _menu.config.random_order
			_menu.config.save_to(SETTINGS_PATH)
			_refresh_couch_shell()
		elif action_id == "dir" and _map_dir_dialog:
			_map_dir_dialog.current_dir = _expanded_path(_menu.config.external_map_dir)
			_map_dir_dialog.popup_centered_ratio(0.65)
	)

	_map_dir_dialog = FileDialog.new()
	_map_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_map_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_map_dir_dialog.use_native_dialog = true
	_map_dir_dialog.dir_selected.connect(func(d: String) -> void:
		_menu.config.external_map_dir = d
		_on_map_dir_changed(d)
		_map_idx = 0
		_sync_clan_arena_picker()
		_refresh_couch_shell()
	)
	$UI.add_child(_map_dir_dialog)

	_sync_clan_arena_picker()
	_shell.wire_arena_picker(picker, ArcadeMenuShell.Page.ARENA)

	# Subpage: MATCH & REGELN
	const ArcadeTournament = preload("res://addons/arcade_ui/arcade_tournament.gd")
	_series_controls = ArcadeTournament.build_match_controls(_shell.match_box, ArcadeTournament.Mode.FIRST_TO, clampi(_menu.config.points_to_win, 2, 10), 2, 10, func(m: int, tgt: int) -> void:
		_series_mode = m
		_fixed_rounds_target = tgt if m == ArcadeTournament.Mode.FIXED_ROUNDS else 0
		_menu.config.points_to_win = 1 if m == ArcadeTournament.Mode.SINGLE else (99 if m == ArcadeTournament.Mode.FIXED_ROUNDS else tgt)
		_menu.config.save_to(SETTINGS_PATH)
		_refresh_couch_shell()
	)
	_match_pts_btn = _series_controls["mode_btn"]
	var _match_target_btn: Button = _series_controls["target_btn"]

	_match_time_btn = Button.new()
	_match_time_btn.custom_minimum_size = Vector2(400, 44)
	_match_time_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_time_btn.pressed.connect(func() -> void: _adjust_match_option(_match_time_btn, 1, true))
	_shell.match_box.add_child(_match_time_btn)

	_match_bomb_btn = Button.new()
	_match_bomb_btn.custom_minimum_size = Vector2(400, 44)
	_match_bomb_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_bomb_btn.pressed.connect(func() -> void: _adjust_match_option(_match_bomb_btn, 1, true))
	_shell.match_box.add_child(_match_bomb_btn)

	_match_diseases_btn = Button.new()
	_match_diseases_btn.custom_minimum_size = Vector2(400, 44)
	_match_diseases_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_diseases_btn.pressed.connect(func() -> void: _adjust_match_option(_match_diseases_btn, 1, true))
	_shell.match_box.add_child(_match_diseases_btn)

	_match_pos_btn = Button.new()
	_match_pos_btn.custom_minimum_size = Vector2(400, 44)
	_match_pos_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_pos_btn.pressed.connect(func() -> void: _adjust_match_option(_match_pos_btn, 1, true))
	_shell.match_box.add_child(_match_pos_btn)

	_match_shake_btn = Button.new()
	_match_shake_btn.custom_minimum_size = Vector2(400, 44)
	_match_shake_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_shake_btn.pressed.connect(func() -> void: _adjust_match_option(_match_shake_btn, 1, true))
	_shell.match_box.add_child(_match_shake_btn)

	_match_theme_btn = Button.new()
	_match_theme_btn.custom_minimum_size = Vector2(400, 44)
	_match_theme_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_theme_btn.pressed.connect(func() -> void: _adjust_match_option(_match_theme_btn, 1, true))
	_shell.match_box.add_child(_match_theme_btn)

	_match_mods_btn = Button.new()
	_match_mods_btn.custom_minimum_size = Vector2(400, 44)
	_match_mods_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_mods_btn.pressed.connect(func() -> void: _set_mods_submenu(true))
	_shell.match_box.add_child(_match_mods_btn)

	_match_extras_btn = Button.new()
	_match_extras_btn.custom_minimum_size = Vector2(400, 44)
	_match_extras_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_match_extras_btn.pressed.connect(func() -> void: _set_extras_submenu(true))
	_shell.match_box.add_child(_match_extras_btn)

	_match_main_controls = [_match_pts_btn, _match_target_btn, _match_time_btn, _match_bomb_btn, _match_diseases_btn, _match_pos_btn, _match_shake_btn, _match_theme_btn, _match_mods_btn, _match_extras_btn]
	_build_mods_submenu()
	_build_extras_submenu()
	_shell.wire_subpage_focus(ArcadeMenuShell.Page.MATCH, _match_main_controls)

	# Subpage: HILFE
	_shell.enable_help_page("HILFE")
	_build_help_page()

	# Subpage: EXTRA (Bestenliste)
	_shell.enable_extra_page("BESTENLISTE")
	const ArcadeLeaderboardView = preload("res://addons/arcade_ui/arcade_leaderboard_view.gd")
	_lb_view = ArcadeLeaderboardView.new()
	_lb_view.setup(_rankings, {}, "kill_rate", "points_per_round", null, true, {
		"highscores": {
			"metric": "kill_rate",
			"tie_breaker": "points_per_round",
			"columns": {"kill_rate": "K/R·G", "kills": "KILLS", "points": "PUNKTE", "rounds": "RUNDEN"},
			"options": {"min_wins": 1},
		},
		"eternal": {
			"metric": "damped_win_rate",
			"tie_breaker": "wins",
			"columns": {"win_rate": "SIEG-%", "wins": "SIEGE", "kills": "KILLS", "points": "PUNKTE"},
		},
	})
	_shell.extra_box.add_child(_lb_view)
	_shell.wire_subpage_focus(ArcadeMenuShell.Page.EXTRA, [_lb_view.toggle_btn, _lb_view.reset_btn])

	# Pause & MatchOver & NameModal
	_pause_overlay = ArcadePauseOverlay.new()
	_pause_theme_btn = _pause_overlay.add_custom_button("ARENA-THEME: %s" % _menu.config.arena_theme_label().to_upper(), func() -> void:
		_menu.config.cycle_arena_theme(1)
		if view3d:
			view3d.set_theme(_menu.config.arena_theme)
		_refresh_couch_shell()
	)
	_pause_overlay.resumed.connect(_resume_game)
	_pause_overlay.restarted.connect(_start_match)
	_pause_overlay.returned_to_lobby.connect(_open_menu)
	_pause_overlay.master_volume_changed.connect(func(v: float) -> void:
		AudioServer.set_bus_volume_db(0, -80.0 if v <= 0.001 else linear_to_db(v))
	)
	_pause_overlay.music_volume_changed.connect(func(v: float) -> void:
		var mb := AudioServer.get_bus_index(&"Music")
		if mb >= 0:
			AudioServer.set_bus_mute(mb, v <= 0.001)
			AudioServer.set_bus_volume_db(mb, -80.0 if v <= 0.001 else linear_to_db(v))
	)
	_pause_overlay.sfx_volume_changed.connect(func(v: float) -> void:
		var sb := AudioServer.get_bus_index(&"SFX")
		if sb >= 0:
			AudioServer.set_bus_mute(sb, v <= 0.001)
			AudioServer.set_bus_volume_db(sb, -80.0 if v <= 0.001 else linear_to_db(v))
	)
	$UI.add_child(_pause_overlay)

	_match_over_overlay = ArcadeMatchOverOverlay.new()
	_match_over_overlay.rematch_pressed.connect(_start_match)
	_match_over_overlay.lobby_pressed.connect(_open_menu)
	$UI.add_child(_match_over_overlay)

	_name_modal = ArcadeNameModal.new()
	_name_modal.name_confirmed.connect(func(idx: int, new_name: String) -> void:
		_menu.config.names[idx] = new_name
		_menu.config.save_to(SETTINGS_PATH)
		_couch_lb.add_recent_name(new_name)
		_refresh_couch_shell()
	)
	$UI.add_child(_name_modal)

	call_deferred("_wire_clan_players_focus")


func _wire_clan_players_focus() -> void:
	if _slot_cards.is_empty() or _shell == null:
		return
	var back_p := _shell.get_back_button(ArcadeMenuShell.Page.PLAYERS)
	var name_btns: Array = []
	var ctrl_btns: Array = []
	var team_btns: Array = []
	for c in _slot_cards:
		name_btns.append(c.name_btn)
		team_btns.append(c.team_btn)
		ctrl_btns.append(c.ctrl_btn)
	ArcadeNav.wire_row_focus(name_btns, true)
	ArcadeNav.wire_row_focus(team_btns, true)
	ArcadeNav.wire_row_focus(ctrl_btns, true)
	for c in _slot_cards:
		c.name_btn.focus_neighbor_bottom = c.name_btn.get_path_to(c.team_btn)
		c.team_btn.focus_neighbor_top = c.team_btn.get_path_to(c.name_btn)
		c.team_btn.focus_neighbor_bottom = c.team_btn.get_path_to(c.ctrl_btn)
		c.ctrl_btn.focus_neighbor_top = c.ctrl_btn.get_path_to(c.team_btn)
		if is_instance_valid(back_p):
			c.name_btn.focus_neighbor_top = c.name_btn.get_path_to(back_p)
			c.ctrl_btn.focus_neighbor_bottom = c.ctrl_btn.get_path_to(back_p)
	if is_instance_valid(back_p):
		back_p.focus_neighbor_top = back_p.get_path_to(_slot_cards[0].ctrl_btn)
		back_p.focus_neighbor_bottom = back_p.get_path_to(_slot_cards[0].name_btn)
		_shell._page_first_focus[ArcadeMenuShell.Page.PLAYERS] = _slot_cards[0].name_btn


func _cycle_clan_ctrl(idx: int) -> void:
	var order := [
		GameConfig.Controller.KEYBOARD_1,
		GameConfig.Controller.KEYBOARD_2,
		GameConfig.Controller.PAD_1,
		GameConfig.Controller.PAD_2,
		GameConfig.Controller.AI,
		GameConfig.Controller.OFF,
	]
	var cur: int = _menu.config.slots[idx]
	var pos := order.find(cur)
	for step in range(1, order.size() + 1):
		var cand: int = order[(pos + step) % order.size()]
		if cand in [GameConfig.Controller.AI, GameConfig.Controller.OFF]:
			_menu.config.slots[idx] = cand
			break
		var taken := false
		for other in GameConfig.SLOT_COUNT:
			if other != idx and _menu.config.slots[other] == cand:
				taken = true
				break
		if not taken:
			_menu.config.slots[idx] = cand
			break
	_menu.config.save_to(SETTINGS_PATH)
	_refresh_couch_shell()


func _cycle_clan_team(idx: int) -> void:
	_menu.config.teams[idx] = (_menu.config.teams[idx] + 1) % (GameConfig.TEAM_COUNT + 1)
	_menu.config.save_to(SETTINGS_PATH)
	_refresh_couch_shell()


func _apply_clan_defaults() -> void:
	var defs := ArcadeDefaults.detect_slot_modes(4)
	for i in range(4):
		if defs[i]["kind"] == "gamepad":
			_menu.config.slots[i] = GameConfig.Controller.PAD_1 + int(defs[i]["device"])
		elif defs[i]["kind"] == "keyboard":
			_menu.config.slots[i] = GameConfig.Controller.KEYBOARD_1
		else:
			_menu.config.slots[i] = GameConfig.Controller.AI
	_menu.config.save_to(SETTINGS_PATH)
	_refresh_couch_shell()


func _sync_clan_arena_picker() -> void:
	if _shell == null:
		return
	var picker := _shell.find_child("ClanArenaPicker", true, false) as ArcadeArenaPicker
	if picker == null:
		return
	var items: Array[Dictionary] = []
	for mname in _catalog.names:
		var mdata: MapData = _catalog.data_of(mname)
		var mpath: String = _catalog.file_path(mname)
		var text: String = FileAccess.get_file_as_string(mpath) if mpath != "" else ""
		var tags: Array[String] = []
		var grid_text := "\n".join(text.split("\n").slice(2))
		if "S" in grid_text:
			tags.append("Eis")
		if "<" in grid_text or ">" in grid_text or "^" in grid_text or "v" in grid_text:
			tags.append("Pfeile")
		if "o" in grid_text:
			tags.append("Fallen")
		if "M" in grid_text:
			tags.append("Schlamm")
		if "T" in grid_text or "U" in grid_text:
			tags.append("Portale")
		if "-" in grid_text:
			tags.append("Löcher")
		if mpath != "" and not mpath.begins_with("res://"):
			tags.append("Extern")
		if mdata and mdata.max_players >= 5:
			tags.append("5+ Spieler")
		if tags.is_empty():
			tags.append("Standard")
		var tex: Texture2D = _get_map_preview_texture(mname, grid_text)
		var author_str := mdata.author if (mdata and mdata.author != "") else "Unbekannt"
		var max_p := mdata.max_players if mdata else 4
		items.append({
			"id": mname,
			"title": mname.get_basename(),
			"tags": tags,
			"subtitle": "von %s  •  %d Spieler" % [author_str, max_p],
			"preview": tex,
			"enabled": _menu.config.map_pool.has(mname),
		})
	picker.set_arenas(items)

func _get_map_preview_texture(mname: String, grid_text: String) -> Texture2D:
	if _map_preview_cache.has(mname):
		return _map_preview_cache[mname]
	var rows := grid_text.split("\n")
	var cols_n := 17
	var rows_n := 13
	var cell := 10
	var img := Image.create(cols_n * cell, rows_n * cell, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.07, 0.11, 1.0))
	for y in range(mini(rows.size(), rows_n)):
		var line := rows[y]
		for x in range(mini(line.length(), cols_n)):
			var ch := line[x]
			var col := Color(0.18, 0.22, 0.29)  # Floor
			match ch:
				"*", "#": col = Color(0.45, 0.49, 0.57)  # Solid wall
				"+": col = Color(0.76, 0.52, 0.26)  # Destructible box
				"-": col = Color(0.04, 0.05, 0.08)  # Void / Abyss
				"S": col = Color(0.55, 0.85, 0.98)  # Ice
				"o": col = Color(0.92, 0.28, 0.28)  # Bomb trap
				"M": col = Color(0.43, 0.30, 0.25)  # Mud
				"T": col = Color(0.00, 0.90, 1.00)  # Portal A
				"U": col = Color(0.88, 0.25, 0.98)  # Portal B
				"R": col = Color(0.68, 0.45, 0.88)  # Random
				"<", ">", "^", "v": col = Color(0.32, 0.68, 0.86)  # Conveyor
				"0": col = Color(0.92, 0.25, 0.25)
				"1": col = Color(0.25, 0.55, 0.95)
				"2": col = Color(0.95, 0.80, 0.20)
				"3": col = Color(0.30, 0.85, 0.40)
				"4", "5", "6", "7": col = Color(0.75, 0.78, 0.84)
			img.fill_rect(Rect2i(x * cell, y * cell, cell - 1, cell - 1), col)
	var tex := ImageTexture.create_from_image(img)
	_map_preview_cache[mname] = tex
	return tex

func _build_bomber_standings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _match == null:
		return rows
	for pid in _match.points.keys():
		var k := _match.kills_of(int(pid))
		rows.append({
			"name": _player_name(int(pid)),
			"score": int(_match.points[pid]),
			"kills": k,
			"detail": "%d Kills" % k,
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		return int(a["kills"]) > int(b["kills"])
	)
	return rows


func _adjust_match_option(control: Control, step: int, wrap: bool) -> bool:
	if control == _match_pts_btn:
		if wrap and step > 0 and _menu.config.points_to_win >= GameConfig.MAX_POINTS:
			_menu.config.points_to_win = GameConfig.MIN_POINTS
		else:
			_menu.config.cycle_points(step)
	elif control == _match_time_btn:
		if wrap and step > 0 and _menu.config.round_time_s >= GameConfig.ROUND_TIMES[-1]:
			_menu.config.round_time_s = GameConfig.ROUND_TIMES[0]
		else:
			_menu.config.cycle_round_time(step)
	elif control == _match_bomb_btn:
		_menu.config.cycle_bomb_countdown(step, wrap)
	elif control == _match_diseases_btn:
		_menu.config.toggle_diseases()
	elif control == _match_pos_btn:
		_menu.config.toggle_random_positions()
	elif control == _match_shake_btn:
		if wrap:
			_menu.config.screen_shake = posmod(_menu.config.screen_shake + step, GameConfig.SHAKE_LEVELS.size())
		else:
			_menu.config.cycle_shake(step)
		_apply_audio_config()
	elif control == _match_theme_btn:
		_menu.config.cycle_arena_theme(step, wrap)
		if view3d:
			view3d.set_theme(_menu.config.arena_theme)
	elif control == _mods_mode_btn:
		_menu.config.cycle_mod_mode(step, wrap)
	elif control == _mods_blackout_btn:
		_menu.config.blackout_mode = not _menu.config.blackout_mode
	elif control == _mods_hyper_btn:
		_menu.config.mod_hyper = not _menu.config.mod_hyper
	elif control == _mods_maxpower_btn:
		_menu.config.mod_max_power = not _menu.config.mod_max_power
	elif control == _mods_ice_btn:
		_menu.config.mod_ice_age = not _menu.config.mod_ice_age
	elif control == _extras_preset_btn:
		_menu.config.cycle_extra_preset(step, wrap)
	else:
		return false
	_menu.config.save_to(SETTINGS_PATH)
	_refresh_couch_shell()
	return true


func _refresh_couch_shell() -> void:
	if _shell == null:
		return
	var humans := 0
	var bots := 0
	for i in range(4):
		var ctrl: int = _menu.config.slots[i]
		if ctrl == GameConfig.Controller.AI:
			bots += 1
		elif ctrl != GameConfig.Controller.OFF:
			humans += 1
		if i < _slot_cards.size():
			var c := _slot_cards[i]
			c.set_player_name(_menu.config.name_of(i))
			var t: int = _menu.config.teams[i]
			c.set_team_text("KEIN TEAM" if t == 0 else "TEAM %s" % GameConfig.TEAM_NAMES[t - 1].to_upper())
			c.set_status(GameConfig.NAMES.get(ctrl, "Aus"))
	var picker := _shell.find_child("ClanArenaPicker", true, false) as ArcadeArenaPicker
	if picker:
		picker.update_extra_action_label("order", "REIHENFOLGE: ZUFÄLLIG" if _menu.config.random_order else "REIHENFOLGE: DER REIHE NACH")
	if _series_controls.has("refresh"):
		(_series_controls["refresh"] as Callable).call()
	if _match_time_btn:
		_match_time_btn.text = "◀ RUNDENZEIT: %d s ▶" % _menu.config.round_time_s
	if _match_bomb_btn:
		_match_bomb_btn.text = "◀ BOMBEN-ZÜNDZEIT: %s ▶" % _menu.config.bomb_countdown_label()
	if _match_diseases_btn:
		_match_diseases_btn.text = "KRANKHEITEN: %s" % _menu.config.diseases_label()
	if _match_pos_btn:
		_match_pos_btn.text = "ZUFÄLLIGE STARTPLÄTZE: %s" % ("AN" if _menu.config.random_positions else "AUS")
	if _match_shake_btn:
		_match_shake_btn.text = "SCREEN-SHAKE: %s" % GameConfig.SHAKE_LEVELS[_menu.config.screen_shake]
	if _match_theme_btn:
		_match_theme_btn.text = "◀ ARENA-THEME: %s ▶" % _menu.config.arena_theme_label().to_upper()
	if _match_mods_btn:
		_match_mods_btn.text = "🎛 SPEZIALMODI (MODS): %s ▶" % _menu.config.mod_summary_label()
	if _match_extras_btn:
		_match_extras_btn.text = "🎁 EXTRAS & KRANKHEITEN: %s ▶" % _menu.config.extra_preset_label()
	if _extras_preset_btn:
		_extras_preset_btn.text = "◀ PRESET: %s ▶" % _menu.config.extra_preset_label()
	for extra_type: int in _extras_toggle_btns:
		var btn: Button = _extras_toggle_btns[extra_type]
		var label_base: String = str(btn.get_meta("label_base", "EXTRA"))
		btn.text = "%s: %s" % [label_base, I18n.text("STATE_ON" if _menu.config.is_extra_enabled(extra_type) else "STATE_OFF")]
	if _mods_mode_btn:
		_mods_mode_btn.text = I18n.text("MODS_MODE_FMT") % _menu.config.mod_mode_label()
	if _mods_blackout_btn:
		_mods_blackout_btn.text = I18n.text("MODS_BLACKOUT_FMT") % I18n.text("STATE_ON" if _menu.config.blackout_mode else "STATE_OFF")
	if _mods_hyper_btn:
		_mods_hyper_btn.text = I18n.text("MODS_HYPER_FMT") % I18n.text("STATE_ON" if _menu.config.mod_hyper else "STATE_OFF")
	if _mods_maxpower_btn:
		_mods_maxpower_btn.text = I18n.text("MODS_MAXPOWER_FMT") % I18n.text("STATE_ON" if _menu.config.mod_max_power else "STATE_OFF")
	if _mods_ice_btn:
		_mods_ice_btn.text = I18n.text("MODS_ICE_FMT") % I18n.text("STATE_ON" if _menu.config.mod_ice_age else "STATE_OFF")
	if _mods_submenu_open or _extras_submenu_open:
		for ctrl in _match_main_controls:
			if is_instance_valid(ctrl):
				ctrl.visible = false
	if _pause_theme_btn:
		_pause_theme_btn.text = I18n.text("PAUSE_ARENA_THEME_FMT") % _menu.config.arena_theme_label().to_upper()
	var startable := _menu.config.is_startable()
	if _shell._start_btn:
		_shell._start_btn.disabled = not startable
		_shell._start_btn.tooltip_text = "" if startable else "Mindestens 2 gegnerische Parteien benötigt."
	if startable:
		_shell.set_summary("%d Mensch(en) + %d KI-Bot(s)   •   Punkte: %d   •   %d s" % [humans, bots, _menu.config.points_to_win, _menu.config.round_time_s])
	else:
		_shell.set_summary("⚠️ MINDESTENS 2 GEGNERISCHE PARTEIEN NÖTIG   •   %d Mensch(en) + %d KI-Bot(s)" % [humans, bots])


func _build_fast_forward_ui() -> void:
	_ff_btn = Button.new()
	_ff_btn.name = "FastForwardButton"
	_ff_btn.focus_mode = Control.FOCUS_NONE
	_ff_btn.visible = false
	_ff_btn.anchor_left = 0.5
	_ff_btn.anchor_right = 0.5
	_ff_btn.anchor_top = 1.0
	_ff_btn.anchor_bottom = 1.0
	_ff_btn.offset_left = -210.0
	_ff_btn.offset_right = 210.0
	_ff_btn.offset_top = -62.0
	_ff_btn.offset_bottom = -16.0
	_ff_btn.add_theme_font_size_override("font_size", 18)
	_ff_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.17, 0.88)
	sb.border_color = Color(1.0, 0.80, 0.25, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	_ff_btn.add_theme_stylebox_override("normal", sb)
	_ff_btn.add_theme_stylebox_override("hover", sb)
	_ff_btn.add_theme_stylebox_override("pressed", sb)
	_ff_btn.pressed.connect(_toggle_fast_forward)
	$UI.add_child(_ff_btn)
	_set_fast_forward(false)


func _can_fast_forward() -> bool:
	if _world == null or _round_over or _intro or _scoreboard.visible:
		return false
	if (_shell != null and _shell.visible) or (_pause_overlay != null and _pause_overlay.visible) or (_match_over_overlay != null and _match_over_overlay.visible) or (_series_overlay != null and _series_overlay.visible):
		return false
	var alive_humans := 0
	var total_alive := 0
	for id: int in _world.players:
		var p: SimPlayer = _world.players[id]
		if p.alive:
			total_alive += 1
			if not _ais.has(id):
				alive_humans += 1
	return alive_humans == 0 and total_alive >= 2


func _set_fast_forward(enabled: bool) -> void:
	_fast_forward = enabled
	Engine.time_scale = 6.0 if _fast_forward else 1.0
	if _ff_btn:
		_ff_btn.text = "⏩ ZEITRAFFER 6× AKTIV  [SPACE / A]" if _fast_forward else "⏩ VORSPULEN (6×)  [SPACE / A]"


func _toggle_fast_forward() -> void:
	if not _can_fast_forward():
		_set_fast_forward(false)
		return
	_set_fast_forward(not _fast_forward)


func _update_fast_forward_state() -> void:
	var can_ff := _can_fast_forward()
	if not can_ff and _fast_forward:
		_set_fast_forward(false)
	if _ff_btn:
		_ff_btn.visible = can_ff


func _build_mods_submenu() -> void:
	if _shell == null:
		return
	_mods_box = VBoxContainer.new()
	_mods_box.visible = false
	_mods_box.add_theme_constant_override("separation", 10)
	_shell.match_box.add_child(_mods_box)

	var make_mod_btn := func() -> Button:
		var b := Button.new()
		b.custom_minimum_size = Vector2(400, 44)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_mods_box.add_child(b)
		return b

	_mods_mode_btn = make_mod_btn.call()
	_mods_mode_btn.pressed.connect(func() -> void: _adjust_match_option(_mods_mode_btn, 1, true))
	_mods_blackout_btn = make_mod_btn.call()
	_mods_blackout_btn.pressed.connect(func() -> void: _adjust_match_option(_mods_blackout_btn, 1, true))
	_mods_hyper_btn = make_mod_btn.call()
	_mods_hyper_btn.pressed.connect(func() -> void: _adjust_match_option(_mods_hyper_btn, 1, true))
	_mods_maxpower_btn = make_mod_btn.call()
	_mods_maxpower_btn.pressed.connect(func() -> void: _adjust_match_option(_mods_maxpower_btn, 1, true))
	_mods_ice_btn = make_mod_btn.call()
	_mods_ice_btn.pressed.connect(func() -> void: _adjust_match_option(_mods_ice_btn, 1, true))
	_mods_back_btn = make_mod_btn.call()
	_mods_back_btn.text = "← ZURÜCK ZU MATCH"
	_mods_back_btn.pressed.connect(func() -> void: _set_mods_submenu(false))


func _set_mods_submenu(show_mods: bool) -> void:
	if _shell == null or _mods_box == null:
		return
	_mods_submenu_open = show_mods
	for ctrl in _match_main_controls:
		if is_instance_valid(ctrl):
			ctrl.visible = not show_mods
	if not show_mods and _series_controls.has("refresh"):
		(_series_controls["refresh"] as Callable).call()
	_mods_box.visible = show_mods
	var focus_list: Array[Control] = []
	if show_mods:
		focus_list = [_mods_mode_btn, _mods_blackout_btn, _mods_hyper_btn, _mods_maxpower_btn, _mods_ice_btn, _mods_back_btn]
	else:
		focus_list = _match_main_controls
	_shell.wire_subpage_focus(ArcadeMenuShell.Page.MATCH, focus_list)
	if not focus_list.is_empty() and is_instance_valid(focus_list[0]):
		focus_list[0].call_deferred("grab_focus")


const EXTRA_TOGGLE_ITEMS := [
	[SimExtra.Type.KICK, "🥾 KICK"],
	[SimExtra.Type.GLOVE, "🧤 HANDSCHUH"],
	[SimExtra.Type.PIERCE_BOMB, "🗡️ DURCHSCHLAG"],
	[SimExtra.Type.LINE_BOMB, "🧨 BOMBENREIHE"],
	[SimExtra.Type.FULL_FIRE, "👑 MAX FLAMME"],
	[SimExtra.Type.SHIELD, "🛡️ SCHUTZSCHILD"],
	[SimExtra.Type.REMOTE_CONTROL, "📡 FERNZÜNDER"],
	[SimExtra.Type.OVERDRIVE, "☣️⚡ RASEN"],
	[SimExtra.Type.REVERSE, "☣️🔀 VERKEHRT"],
	[SimExtra.Type.AUTOBOMB, "☣️💣 DAUERBOMBE"],
	[SimExtra.Type.SLOW, "☣️🐌 SCHLEICHEN"],
	[SimExtra.Type.NO_BOMB, "☣️🚫 LADEHEMMUNG"],
	[SimExtra.Type.SHORT_FUSE, "☣️⏱️ KURZE LUNTE"],
	[SimExtra.Type.WEAK_FLAME, "☣️🕯️ MINIFLAMME"],
	[SimExtra.Type.BLACKOUT, "☣️🌙 BLACKOUT"],
]


func _build_extras_submenu() -> void:
	if _shell == null:
		return
	_extras_box = VBoxContainer.new()
	_extras_box.visible = false
	_extras_box.add_theme_constant_override("separation", 8)
	_shell.match_box.add_child(_extras_box)

	_extras_preset_btn = Button.new()
	_extras_preset_btn.custom_minimum_size = Vector2(460, 42)
	_extras_preset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_extras_preset_btn.pressed.connect(func() -> void: _adjust_match_option(_extras_preset_btn, 1, true))
	_extras_box.add_child(_extras_preset_btn)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_extras_box.add_child(grid)

	_extras_toggle_btns.clear()
	for entry in EXTRA_TOGGLE_ITEMS:
		var extra_type: int = entry[0]
		var label_base: String = entry[1]
		var b := Button.new()
		b.custom_minimum_size = Vector2(226, 36)
		b.set_meta("label_base", label_base)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func() -> void:
			_menu.config.toggle_extra_enabled(extra_type)
			_menu.config.save_to(SETTINGS_PATH)
			_refresh_couch_shell()
		)
		grid.add_child(b)
		_extras_toggle_btns[extra_type] = b

	_extras_back_btn = Button.new()
	_extras_back_btn.custom_minimum_size = Vector2(460, 42)
	_extras_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_extras_back_btn.text = "← ZURÜCK ZU MATCH"
	_extras_back_btn.pressed.connect(func() -> void: _set_extras_submenu(false))
	_extras_box.add_child(_extras_back_btn)


func _set_extras_submenu(show_extras: bool) -> void:
	if _shell == null or _extras_box == null:
		return
	_extras_submenu_open = show_extras
	for ctrl in _match_main_controls:
		if is_instance_valid(ctrl):
			ctrl.visible = not show_extras
	if not show_extras and _series_controls.has("refresh"):
		(_series_controls["refresh"] as Callable).call()
	_extras_box.visible = show_extras
	var focus_list: Array[Control] = []
	if show_extras:
		focus_list.append(_extras_preset_btn)
		for entry in EXTRA_TOGGLE_ITEMS:
			var b: Control = _extras_toggle_btns.get(entry[0])
			if b != null:
				focus_list.append(b)
		focus_list.append(_extras_back_btn)
	else:
		focus_list = _match_main_controls
	_shell.wire_subpage_focus(ArcadeMenuShell.Page.MATCH, focus_list)
	if not focus_list.is_empty() and is_instance_valid(focus_list[0]):
		focus_list[0].call_deferred("grab_focus")


static func _format_active_mods(mods: Dictionary) -> String:
	var tags: Array[String] = []
	if bool(mods.get("blackout", false)):
		tags.append("🌙 BLACKOUT")
	if bool(mods.get("hyper", false)):
		tags.append("⚡ HYPER")
	if bool(mods.get("max_power", false)):
		tags.append("🔥 MAX-POWER")
	if bool(mods.get("ice_age", false)):
		tags.append("❄️ EISZEIT")
	return "  •  ".join(tags)


func _build_help_page() -> void:
	if _shell == null or _shell.help_box == null:
		return
	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 12)
	_shell.help_box.add_child(tab_row)

	var tab1 := Button.new()
	tab1.text = "1. STEUERUNG & FELDER"
	tab1.custom_minimum_size = Vector2(240, 40)
	tab_row.add_child(tab1)

	var tab2 := Button.new()
	tab2.text = "2. EXTRAS & KRANKHEITEN"
	tab2.custom_minimum_size = Vector2(260, 40)
	tab_row.add_child(tab2)

	ArcadeNav.wire_row_focus([tab1, tab2], true)

	_help_rich = RichTextLabel.new()
	_help_rich.bbcode_enabled = true
	_help_rich.fit_content = false
	_help_rich.scroll_active = true
	_help_rich.custom_minimum_size = Vector2(760, 320)
	_help_rich.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_help_rich.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shell.help_box.add_child(_help_rich)

	tab1.pressed.connect(func() -> void: _update_help_content(0))
	tab2.pressed.connect(func() -> void: _update_help_content(1))
	_shell.wire_subpage_focus(ArcadeMenuShell.Page.HELP, [tab1, tab2])
	_update_help_content(0)


func _update_help_content(tab_idx: int) -> void:
	_help_tab_idx = tab_idx
	if _help_rich == null:
		return
	if tab_idx == 0:
		var lines: Array[String] = [
			"[color=#66aaff][b]%s[/b][/color]" % I18n.text("MENU_HELP_TAB_CONTROLS"),
			I18n.text("MENU_HELP_P1"),
			I18n.text("MENU_HELP_P2"),
			I18n.text("MENU_HELP_PAD"),
			"",
			"[color=#ffaa44][b]SPEZIALFELDER:[/b][/color]",
			"  • [b]Eis:[/b] Rutschiger Untergrund (schiebt Bomber & Bomben weiter).",
			"  • [b]Pfeile:[/b] Förderband (lenkt gelegte Bomben in Pfeilrichtung um).",
			"  • [b]Löcher:[/b] Tödlicher Abgrund (im Sudden Death wachsen Löcher von außen ein).",
			"  • [b]Fallen:[/b] Zündet oder schleudert Bomben auf ein zufälliges Feld.",
			"",
			I18n.text("MENU_HELP_SHORTCUTS"),
			I18n.text("MENU_HELP_ESC"),
			I18n.text("MENU_HELP_M"),
			I18n.text("MENU_HELP_F4"),
			I18n.text("MENU_HELP_R"),
			I18n.text("MENU_HELP_F5"),
		]
		_help_rich.text = "\n".join(lines)
	else:
		var lines: Array[String] = [
			"[color=#66ff66][b]%s[/b][/color]" % I18n.text("MENU_HELP_EXTRAS_HEADER"),
			"  [img=26x26]res://assets/textures/drops/token_bomb.png[/img]  [b]%s[/b]: %s" % [I18n.text("EXTRA_BOMB_TITLE"), I18n.text("EXTRA_BOMB_DESC")],
			"  [img=26x26]res://assets/textures/drops/token_power.png[/img]  [b]%s[/b]: %s" % [I18n.text("EXTRA_POWER_TITLE"), I18n.text("EXTRA_POWER_DESC")],
			"  [img=26x26]res://assets/textures/drops/token_skate.png[/img]  [b]%s[/b]: %s" % [I18n.text("EXTRA_SKATE_TITLE"), I18n.text("EXTRA_SKATE_DESC")],
			"  [img=26x26]res://assets/textures/drops/token_kick.png[/img]  [b]%s[/b]: %s" % [I18n.text("EXTRA_KICK_TITLE"), I18n.text("EXTRA_KICK_DESC")],
			"  [img=26x26]res://assets/textures/drops/token_glove.png[/img]  [b]%s[/b]: %s" % [I18n.text("EXTRA_GLOVE_TITLE"), I18n.text("EXTRA_GLOVE_DESC")],
			"",
			"[color=#ff8a80][b]%s[/b][/color]" % I18n.text("MENU_HELP_DISEASES_HEADER"),
			"  [img=26x26]res://assets/textures/drops/token_overdrive.png[/img]  [b]%s[/b]: %s" % [I18n.text("DISEASE_OVERDRIVE_TITLE"), I18n.text("DISEASE_OVERDRIVE_DESC")],
			"  [img=26x26]res://assets/textures/drops/token_reverse.png[/img]  [b]%s[/b]: %s" % [I18n.text("DISEASE_REVERSE_TITLE"), I18n.text("DISEASE_REVERSE_DESC")],
			"  [img=26x26]res://assets/textures/drops/token_autobomb.png[/img]  [b]%s[/b]: %s" % [I18n.text("DISEASE_AUTOBOMB_TITLE"), I18n.text("DISEASE_AUTOBOMB_DESC")],
		]
		_help_rich.text = "\n".join(lines)
