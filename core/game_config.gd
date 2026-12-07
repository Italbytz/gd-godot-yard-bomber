class_name GameConfig
extends RefCounted
## Matcheinstellungen aus dem Menü: Steuerung, Namen und Teams je Spielerplatz, Kartenauswahl samt Reihenfolge,
## Punkte zum Sieg, Sudden-Death-Zeit und Lautstärken. Lässt sich als ConfigFile speichern und laden.

enum Controller { OFF, KEYBOARD_1, KEYBOARD_2, PAD_1, PAD_2, PAD_3, PAD_4, PAD_5, PAD_6, PAD_7, PAD_8, AI }

const SLOT_COUNT := 8
const MIN_POINTS := 1
const MAX_POINTS := 10
const NAMES := {
	Controller.OFF: "Aus",
	Controller.KEYBOARD_1: "Tastatur 1 (WASD, Leertaste)",
	Controller.KEYBOARD_2: "Tastatur 2 (Pfeile, Enter)",
	Controller.PAD_1: "Gamepad 1",
	Controller.PAD_2: "Gamepad 2",
	Controller.PAD_3: "Gamepad 3",
	Controller.PAD_4: "Gamepad 4",
	Controller.PAD_5: "Gamepad 5",
	Controller.PAD_6: "Gamepad 6",
	Controller.PAD_7: "Gamepad 7",
	Controller.PAD_8: "Gamepad 8",
	Controller.AI: "AI",
}

# Teams wie im Original (BomberConfig::team, 0 = kein Team).
const TEAM_COUNT := 4
const TEAM_NAMES: Array[String] = ["Blood", "Gold", "Water", "Leaf"]
const TEAM_COLORS: Array[Color] = [Color("ff8080"), Color("ffd54f"), Color("64b5f6"), Color("81c784")]

const NAME_MAX_LENGTH := 12

# Sudden Death beginnt nach der Rundenzeit (Original: Config::round_time, 5-300 s, Standard 90 s).
const ROUND_TIMES: Array[int] = [15, 30, 45, 60, 75, 90, 120, 150, 180, 240, 300]
const DEFAULT_ROUND_TIME_S := 90

# Bomben-Zündzeit (Original: Config::bomb_countdown).
const BOMB_COUNTDOWNS_MS: Array[int] = [1500, 2500, 3500]
const BOMB_COUNTDOWN_LABELS: Array[String] = ["SCHNELL (1,5 s)", "NORMAL (2,5 s)", "LANGSAM (3,5 s)"]

const VOLUME_LEVELS: Array[String] = ["Aus", "25 %", "50 %", "75 %", "100 %"]
const VOLUME_DBS: Array[float] = [-80.0, -18.0, -10.0, -4.0, 0.0]

var slots: Array[int] = [
	Controller.KEYBOARD_1, Controller.AI, Controller.OFF, Controller.OFF,
	Controller.OFF, Controller.OFF, Controller.OFF, Controller.OFF,
]
var names: Array[String] = ["", "", "", "", "", "", "", ""]
var teams: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
# Karten, die im Match gespielt werden; nach jeder Runde folgt die nächste (zufällig oder der Reihe nach).
var map_pool: Array[String] = []
var random_order := true
# Zusätzlicher Ordner für externe Karten (z. B. das separate Originalkarten-Paket).
var external_map_dir := ""
# Startfelder bei Rundenstart zufällig unter den aktiven Spielern verteilen (Original: random_positions = true).
var random_positions := true
var points_to_win := SimConstants.POINTS_TO_WIN
var round_time_s := DEFAULT_ROUND_TIME_S
var bomb_countdown_ms := SimConstants.BOMB_COUNTDOWN_MS
var diseases_enabled := true

var music_volume: int = 4
var sfx_volume: int = 4
var _last_music_volume: int = 4
var _last_sfx_volume: int = 4
var screen_shake: int = 2 # 0 = Aus (0%), 1 = 50%, 2 = 100%
const SHAKE_LEVELS: Array[String] = ["0 %", "50 %", "100 %"]
const ARENA_THEMES: Array[String] = ["classic", "kingston_yard", "soundsystem_yard", "cyber_neon"]
const ARENA_THEME_NAMES := {
	"classic": "Standard",
	"kingston_yard": "Negril",
	"soundsystem_yard": "Kingston",
	"cyber_neon": "Shibuya",
}
var arena_theme: String = "classic"
enum ModMode { OFF, FIXED, RANDOM }
const MOD_MODE_NAMES: Array[String] = ["AUS", "FEST", "ZUFALL PRO RUNDE"]
var mod_mode: int = ModMode.OFF
var blackout_mode: bool = false
var mod_hyper: bool = false
var mod_max_power: bool = false
var mod_ice_age: bool = false

enum ExtraPreset { CLASSIC, ARCADE_PLUS, CHAOS, CUSTOM }
const EXTRA_PRESET_NAMES: Array[String] = ["KLASSIK", "ARCADE+", "CHAOS", "CUSTOM"]
const ARCADE_PLUS_EXTRAS: Array[int] = [
	SimExtra.Type.POWER, SimExtra.Type.BOMB, SimExtra.Type.SKATEBOARD,
	SimExtra.Type.KICK, SimExtra.Type.GLOVE,
	SimExtra.Type.PIERCE_BOMB, SimExtra.Type.LINE_BOMB,
	SimExtra.Type.OVERDRIVE, SimExtra.Type.REVERSE, SimExtra.Type.AUTOBOMB,
	SimExtra.Type.SLOW, SimExtra.Type.SHORT_FUSE, SimExtra.Type.WEAK_FLAME,
]
var extra_preset: int = ExtraPreset.CLASSIC
var enabled_extras: Dictionary = {}


func _init() -> void:
	apply_extra_preset(ExtraPreset.CLASSIC)


# --- Externe Kartenordner ---

# Ermittelt den kanonischen Benutzer-Dokumentenordner für ClanBomber-Karten.
static func canonical_documents_map_dir() -> String:
	var doc_dir := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if doc_dir.is_empty():
		var home := OS.get_environment("HOME") if OS.has_environment("HOME") else OS.get_environment("USERPROFILE")
		doc_dir = home.path_join("Documents") if not home.is_empty() else ""
	if doc_dir.is_empty():
		return ""
	return doc_dir.path_join("ClanBomber/maps")


# Ermittelt den anwendungsbezogenen Datenordner für ClanBomber-Karten.
static func canonical_appdata_map_dir() -> String:
	var user_data := OS.get_user_data_dir()
	if user_data.is_empty():
		return ""
	return user_data.path_join("maps")


# Kürzt für die Bildschirmanzeige Pfade unter dem Benutzerverzeichnis auf "~/".
static func contract_user_path(path: String) -> String:
	var home := OS.get_environment("HOME") if OS.has_environment("HOME") else OS.get_environment("USERPROFILE")
	if not home.is_empty():
		var norm_home := home.replace("\\", "/")
		var norm_path := path.replace("\\", "/")
		if norm_path == norm_home:
			return "~"
		if norm_path.begins_with(norm_home + "/"):
			return "~/" + norm_path.substr(norm_home.length() + 1)
	return path


# Stellt sicher, dass ein externer Kartenordner konfiguriert und auf der Festplatte vorhanden ist.
# Prüft Umgebungsvariablen, bestehende Ordner und legt beim Erststart Documents/ClanBomber/maps an.
static func ensure_default_map_dir(current_dir: String) -> String:
	var trimmed := current_dir.strip_edges()
	if not trimmed.is_empty():
		return trimmed

	# 1. Umgebungsvariable (z. B. für CI / Entwicklung)
	var env_dir := OS.get_environment("CLANBOMBER_MAPS_DIR").strip_edges()
	if not env_dir.is_empty():
		return env_dir

	# 2. Prüfen, ob Documents/ClanBomber/maps bereits existiert
	var docs_dir := canonical_documents_map_dir()
	if not docs_dir.is_empty() and DirAccess.dir_exists_absolute(docs_dir):
		return contract_user_path(docs_dir)

	# 3. Prüfen, ob AppData/maps bereits existiert
	var app_dir := canonical_appdata_map_dir()
	if not app_dir.is_empty() and DirAccess.dir_exists_absolute(app_dir):
		return app_dir

	# 4. Standard: Documents/ClanBomber/maps anlegen und initialisieren
	if not docs_dir.is_empty():
		var err := DirAccess.make_dir_recursive_absolute(docs_dir)
		if err == OK or DirAccess.dir_exists_absolute(docs_dir):
			_create_readme_if_missing(docs_dir)
			return contract_user_path(docs_dir)

	# 5. Fallback: AppData/maps anlegen
	if not app_dir.is_empty():
		var err := DirAccess.make_dir_recursive_absolute(app_dir)
		if err == OK or DirAccess.dir_exists_absolute(app_dir):
			_create_readme_if_missing(app_dir)
			return app_dir

	return ""


static func _create_readme_if_missing(dir: String) -> void:
	var readme_path := dir.path_join("README.txt")
	if not FileAccess.file_exists(readme_path):
		var file := FileAccess.open(readme_path, FileAccess.WRITE)
		if file != null:
			file.store_string(
				"ClanBomber Maps / Karten\n" +
				"========================\n\n" +
				"Hier zusaetzliche ClanBomber-Karten (.map) ablegen.\n" +
				"Drop additional ClanBomber map files (.map) here.\n\n" +
				"Originalkarten-Paket / Original maps package:\n" +
				"https://github.com/RobinNunkesser/gd-godot-clanbomber-original-maps\n"
			)
			file.close()


# --- Steuerung ---

# Nächste/vorherige Steuerung für einen Platz. Tastatur und Gamepads sind je nur einmal vergebbar.
func cycle_slot(slot: int, step: int) -> void:
	var count := Controller.size()
	var value := slots[slot]
	for attempt in count:
		value = posmod(value + step, count)
		if value == Controller.OFF or value == Controller.AI or not slots.has(value):
			slots[slot] = value
			return


# Spielerplätze (0-basiert), die mitspielen.
func active_slots() -> Array[int]:
	var result: Array[int] = []
	for slot in SLOT_COUNT:
		if slots[slot] != Controller.OFF:
			result.append(slot)
	return result


# Gamepad-Gerätenummer (0-basiert) oder -1, wenn der Platz kein Gamepad nutzt.
func pad_device(slot: int) -> int:
	var controller := slots[slot]
	if controller >= Controller.PAD_1 and controller <= Controller.PAD_8:
		return controller - Controller.PAD_1
	return -1


# --- Namen ---

func default_name(slot: int) -> String:
	return "Spieler %d" % (slot + 1)


func name_of(slot: int) -> String:
	var value := names[slot].strip_edges()
	return default_name(slot) if value.is_empty() else value


func set_name(slot: int, value: String) -> void:
	names[slot] = value.replace("[", "").replace("]", "").strip_edges().left(NAME_MAX_LENGTH)


# --- Teams ---

func cycle_team(slot: int, step: int) -> void:
	teams[slot] = posmod(teams[slot] + step, TEAM_COUNT + 1)


static func team_label(team: int) -> String:
	return "Kein Team" if team <= 0 else "Team " + TEAM_NAMES[team - 1]


# Wie im Original zählt ein Team mit nur einem aktiven Mitglied nicht als Team (ClanBomber::init_game).
func effective_team(slot: int) -> int:
	var team := teams[slot]
	if team <= 0 or slots[slot] == Controller.OFF:
		return 0
	var members := 0
	for other in SLOT_COUNT:
		if slots[other] != Controller.OFF and teams[other] == team:
			members += 1
	return team if members >= 2 else 0


# Anzahl gegnerischer Parteien: ein Team zählt einmal, jeder Einzelspieler für sich (Config::get_number_of_opponents).
func faction_count() -> int:
	var seen_teams: Dictionary = {}
	var count := 0
	for slot in active_slots():
		var team := effective_team(slot)
		if team == 0:
			count += 1
		elif not seen_teams.has(team):
			seen_teams[team] = true
			count += 1
	return count


func is_startable() -> bool:
	return faction_count() >= SimConstants.MIN_PLAYERS_FOR_MATCH


# --- Punkte und Sudden Death ---

func cycle_points(step: int) -> void:
	points_to_win = clampi(points_to_win + step, MIN_POINTS, MAX_POINTS)


func cycle_round_time(step: int) -> void:
	var index := ROUND_TIMES.find(round_time_s)
	if index < 0:
		index = ROUND_TIMES.find(DEFAULT_ROUND_TIME_S)
	round_time_s = ROUND_TIMES[clampi(index + step, 0, ROUND_TIMES.size() - 1)]


func round_time_ms() -> int:
	return round_time_s * 1000


func cycle_bomb_countdown(step: int, wrap: bool = false) -> void:
	var index := BOMB_COUNTDOWNS_MS.find(bomb_countdown_ms)
	if index < 0:
		index = BOMB_COUNTDOWNS_MS.find(SimConstants.BOMB_COUNTDOWN_MS)
	var next_index := posmod(index + step, BOMB_COUNTDOWNS_MS.size()) if wrap else clampi(index + step, 0, BOMB_COUNTDOWNS_MS.size() - 1)
	bomb_countdown_ms = BOMB_COUNTDOWNS_MS[next_index]


func bomb_countdown_label() -> String:
	var index := BOMB_COUNTDOWNS_MS.find(bomb_countdown_ms)
	if index < 0:
		index = BOMB_COUNTDOWNS_MS.find(SimConstants.BOMB_COUNTDOWN_MS)
	return BOMB_COUNTDOWN_LABELS[index]


func toggle_diseases() -> void:
	diseases_enabled = not diseases_enabled


func diseases_label() -> String:
	return "AN" if diseases_enabled else "AUS"


func apply_extra_preset(preset: int) -> void:
	extra_preset = clampi(preset, 0, ExtraPreset.CUSTOM)
	if extra_preset == ExtraPreset.CUSTOM:
		return
	for t in range(SimExtra.ALL_TYPES):
		match extra_preset:
			ExtraPreset.CLASSIC:
				enabled_extras[t] = t in SimExtra.CLASSIC_EXTRAS or t in SimExtra.CLASSIC_DISEASES
			ExtraPreset.ARCADE_PLUS:
				enabled_extras[t] = t in ARCADE_PLUS_EXTRAS
			ExtraPreset.CHAOS:
				enabled_extras[t] = true


func cycle_extra_preset(step: int = 1, wrap := true) -> void:
	var presets := [ExtraPreset.CLASSIC, ExtraPreset.ARCADE_PLUS, ExtraPreset.CHAOS]
	var idx := presets.find(extra_preset)
	if idx < 0:
		apply_extra_preset(ExtraPreset.CLASSIC)
		return
	var next_idx := posmod(idx + step, presets.size()) if wrap else clampi(idx + step, 0, presets.size() - 1)
	apply_extra_preset(presets[next_idx])


func extra_preset_label() -> String:
	return EXTRA_PRESET_NAMES[clampi(extra_preset, 0, EXTRA_PRESET_NAMES.size() - 1)]


func is_extra_enabled(type: int) -> bool:
	return bool(enabled_extras.get(type, false))


func toggle_extra_enabled(type: int) -> void:
	enabled_extras[type] = not is_extra_enabled(type)
	extra_preset = ExtraPreset.CUSTOM


func disabled_extras_list() -> Array[int]:
	var out: Array[int] = []
	for t in range(SimExtra.ALL_TYPES):
		if not is_extra_enabled(t) or (not diseases_enabled and t in SimExtra.ALL_DISEASES):
			out.append(t)
	return out


# --- Karten ---

func order_label() -> String:
	return "Zufällig" if random_order else "Der Reihe nach"


func random_positions_label() -> String:
	return "Zufällig" if random_positions else "Fest"


func toggle_random_positions() -> void:
	random_positions = not random_positions


func select_all(playable: Array[String]) -> void:
	for map in playable:
		if not map_pool.has(map):
			map_pool.append(map)


# Nur diese Karte (Taste S im Original).
func select_only(map: String) -> void:
	map_pool = [map]


func is_in_pool(map: String) -> bool:
	return map_pool.has(map)


func toggle_pool(map: String) -> void:
	if map_pool.has(map):
		map_pool.erase(map)
	else:
		map_pool.append(map)


# Auswahl, aus der das Turnier zieht: ausgewählte Karten, die für die Spielerplätze taugen; ist keine
# davon spielbar, fallen wir auf alle spielbaren Karten zurück, damit ein Match nie an der Auswahl scheitert.
func effective_pool(playable: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for map in playable:
		if map_pool.has(map):
			result.append(map)
	return result if not result.is_empty() else playable


# --- Ton ---

func cycle_music(step: int) -> void:
	music_volume = clampi(music_volume + step, 0, VOLUME_LEVELS.size() - 1)
	if music_volume > 0:
		_last_music_volume = music_volume


func cycle_sfx(step: int) -> void:
	sfx_volume = clampi(sfx_volume + step, 0, VOLUME_LEVELS.size() - 1)
	if sfx_volume > 0:
		_last_sfx_volume = sfx_volume


func music_label() -> String:
	return VOLUME_LEVELS[music_volume]


func sfx_label() -> String:
	return VOLUME_LEVELS[sfx_volume]


func music_db() -> float:
	return VOLUME_DBS[music_volume]


func sfx_db() -> float:
	return VOLUME_DBS[sfx_volume]


func is_music_enabled() -> bool:
	return music_volume > 0


func is_sfx_enabled() -> bool:
	return sfx_volume > 0


func toggle_music_mute() -> void:
	if music_volume > 0:
		_last_music_volume = music_volume
		music_volume = 0
	else:
		music_volume = _last_music_volume if _last_music_volume > 0 else 4


func toggle_sfx_mute() -> void:
	if sfx_volume > 0:
		_last_sfx_volume = sfx_volume
		sfx_volume = 0
	else:
		sfx_volume = _last_sfx_volume if _last_sfx_volume > 0 else 4


# --- Video / Screen Shake ---

func cycle_shake(step: int) -> void:
	screen_shake = clampi(screen_shake + step, 0, SHAKE_LEVELS.size() - 1)


func shake_multiplier() -> float:
	match screen_shake:
		0:
			return 0.0
		1:
			return 0.5
		_:
			return 1.0


func shake_label() -> String:
	return SHAKE_LEVELS[screen_shake]


func cycle_arena_theme(step: int = 1, wrap: bool = true) -> void:
	var idx := ARENA_THEMES.find(arena_theme)
	if idx < 0:
		idx = 0
	if wrap:
		idx = posmod(idx + step, ARENA_THEMES.size())
	else:
		idx = clampi(idx + step, 0, ARENA_THEMES.size() - 1)
	arena_theme = ARENA_THEMES[idx]


func arena_theme_label() -> String:
	return str(ARENA_THEME_NAMES.get(arena_theme, "Standard"))


func cycle_mod_mode(step: int = 1, wrap: bool = true) -> void:
	if wrap:
		mod_mode = posmod(mod_mode + step, MOD_MODE_NAMES.size())
	else:
		mod_mode = clampi(mod_mode + step, 0, MOD_MODE_NAMES.size() - 1)


func mod_mode_label() -> String:
	return MOD_MODE_NAMES[clampi(mod_mode, 0, MOD_MODE_NAMES.size() - 1)]


func mod_summary_label() -> String:
	if mod_mode == ModMode.OFF:
		return "AUS"
	var count := int(blackout_mode) + int(mod_hyper) + int(mod_max_power) + int(mod_ice_age)
	if mod_mode == ModMode.RANDOM:
		return "ZUFALL (%d)" % (4 if count == 0 else count)
	return "%d AKTIV" % count if count > 0 else "FEST (0)"


func resolve_round_mods(rng: RandomNumberGenerator) -> Dictionary:
	var result := {
		"blackout": false,
		"hyper": false,
		"max_power": false,
		"ice_age": false,
	}
	if mod_mode == ModMode.OFF:
		return result
	if mod_mode == ModMode.FIXED:
		result["blackout"] = blackout_mode
		result["hyper"] = mod_hyper
		result["max_power"] = mod_max_power
		result["ice_age"] = mod_ice_age
		return result
	var pool: Array[String] = []
	if blackout_mode:
		pool.append("blackout")
	if mod_hyper:
		pool.append("hyper")
	if mod_max_power:
		pool.append("max_power")
	if mod_ice_age:
		pool.append("ice_age")
	if pool.is_empty():
		pool = ["blackout", "hyper", "max_power", "ice_age"]
	var chosen := pool[rng.randi_range(0, pool.size() - 1)]
	result[chosen] = true
	return result


# --- Speichern und Laden ---

func save_to(path: String) -> Error:
	var file := ConfigFile.new()
	file.set_value("match", "slots", slots)
	file.set_value("match", "names", names)
	file.set_value("match", "teams", teams)
	file.set_value("match", "map_pool", map_pool)
	file.set_value("match", "external_map_dir", external_map_dir)
	file.set_value("match", "random_order", random_order)
	file.set_value("match", "random_positions", random_positions)
	file.set_value("match", "points_to_win", points_to_win)
	file.set_value("match", "round_time_s", round_time_s)
	file.set_value("match", "bomb_countdown_ms", bomb_countdown_ms)
	file.set_value("match", "diseases_enabled", diseases_enabled)
	file.set_value("match", "mod_mode", mod_mode)
	file.set_value("match", "blackout_mode", blackout_mode)
	file.set_value("match", "mod_hyper", mod_hyper)
	file.set_value("match", "mod_max_power", mod_max_power)
	file.set_value("match", "mod_ice_age", mod_ice_age)
	file.set_value("match", "extra_preset", extra_preset)
	var saved_disabled: Array[int] = []
	for t in range(SimExtra.ALL_TYPES):
		if not is_extra_enabled(t):
			saved_disabled.append(t)
	file.set_value("match", "disabled_extras", saved_disabled)
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "sfx", sfx_volume)
	file.set_value("video", "screen_shake", screen_shake)
	file.set_value("video", "arena_theme", arena_theme)
	return file.save(path)


# Fehlende oder ungültige Werte behalten ihren Standard. `known_maps` filtert Karten, die es nicht mehr gibt.
func load_from(path: String, known_maps: Array[String]) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var saved_slots: Array = file.get_value("match", "slots", [])
	if saved_slots.size() > 0 and saved_slots.size() <= SLOT_COUNT:
		var restored: Array[int] = []
		for value in saved_slots:
			restored.append(clampi(int(value), 0, Controller.size() - 1))
		while restored.size() < SLOT_COUNT:
			restored.append(Controller.OFF)
		if _has_unique_devices(restored):
			slots = restored
	var saved_names: Array = file.get_value("match", "names", [])
	for slot in mini(saved_names.size(), SLOT_COUNT):
		set_name(slot, str(saved_names[slot]))
	var saved_teams: Array = file.get_value("match", "teams", [])
	for slot in mini(saved_teams.size(), SLOT_COUNT):
		teams[slot] = clampi(int(saved_teams[slot]), 0, TEAM_COUNT)
	random_order = bool(file.get_value("match", "random_order", random_order))
	random_positions = bool(file.get_value("match", "random_positions", random_positions))
	external_map_dir = str(file.get_value("match", "external_map_dir", external_map_dir)).strip_edges()
	var saved_pool: Array = file.get_value("match", "map_pool", [])
	map_pool = []
	for value in saved_pool:
		# Bei leerer Bekanntliste bleibt die Auswahl erhalten; der Aufrufer validiert sie nach dem Karten-Scan.
		if known_maps.is_empty() or known_maps.has(str(value)):
			map_pool.append(str(value))
	points_to_win = clampi(int(file.get_value("match", "points_to_win", points_to_win)), MIN_POINTS, MAX_POINTS)
	var saved_time := int(file.get_value("match", "round_time_s", round_time_s))
	round_time_s = saved_time if ROUND_TIMES.has(saved_time) else DEFAULT_ROUND_TIME_S
	var saved_countdown := int(file.get_value("match", "bomb_countdown_ms", bomb_countdown_ms))
	bomb_countdown_ms = saved_countdown if BOMB_COUNTDOWNS_MS.has(saved_countdown) else SimConstants.BOMB_COUNTDOWN_MS
	diseases_enabled = bool(file.get_value("match", "diseases_enabled", diseases_enabled))
	mod_mode = clampi(int(file.get_value("match", "mod_mode", mod_mode)), 0, MOD_MODE_NAMES.size() - 1)
	blackout_mode = bool(file.get_value("match", "blackout_mode", blackout_mode))
	mod_hyper = bool(file.get_value("match", "mod_hyper", mod_hyper))
	mod_max_power = bool(file.get_value("match", "mod_max_power", mod_max_power))
	mod_ice_age = bool(file.get_value("match", "mod_ice_age", mod_ice_age))
	var saved_preset := clampi(int(file.get_value("match", "extra_preset", extra_preset)), 0, ExtraPreset.CUSTOM)
	if saved_preset == ExtraPreset.CUSTOM:
		extra_preset = ExtraPreset.CUSTOM
		var saved_disabled: Array = file.get_value("match", "disabled_extras", [])
		for t in range(SimExtra.ALL_TYPES):
			enabled_extras[t] = not saved_disabled.has(t)
	else:
		apply_extra_preset(saved_preset)
	music_volume = clampi(int(file.get_value("audio", "music", music_volume)), 0, VOLUME_LEVELS.size() - 1)
	sfx_volume = clampi(int(file.get_value("audio", "sfx", sfx_volume)), 0, VOLUME_LEVELS.size() - 1)
	screen_shake = clampi(int(file.get_value("video", "screen_shake", screen_shake)), 0, SHAKE_LEVELS.size() - 1)
	var saved_theme := str(file.get_value("video", "arena_theme", arena_theme))
	arena_theme = saved_theme if ARENA_THEMES.has(saved_theme) else "classic"
	if music_volume > 0:
		_last_music_volume = music_volume
	if sfx_volume > 0:
		_last_sfx_volume = sfx_volume


# Tastatur und Gamepads sind je nur einmal vergebbar; eine kaputte Datei darf das nicht aushebeln.
static func _has_unique_devices(values: Array[int]) -> bool:
	var seen: Dictionary = {}
	for value in values:
		if value == Controller.OFF or value == Controller.AI:
			continue
		if seen.has(value):
			return false
		seen[value] = true
	return true
