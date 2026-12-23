extends GdUnitTestSuite
## Testet das Spieler- und Team-Untermenü: Steuerungsauswahl (Tastatur, Gamepad, AI, Aus),
## Namensbearbeitung, Teamauswahl und Scrollen.

func test_match_rankings_include_all_human_teammates() -> void:
	var game = load("res://presentation/main.gd").new()
	game._rankings = load("res://addons/arcade_ui/arcade_rankings.gd").new("test_clan_%d" % Time.get_ticks_usec())
	game._menu.config.names[0] = "Alpha"
	game._menu.config.names[1] = "Beta"
	game._menu.config.slots[1] = GameConfig.Controller.KEYBOARD_2
	game._menu.config.slots[2] = GameConfig.Controller.AI
	game._match.match_winner = 3
	game._match.winning_team = 1
	game._match.teams = {1: 1, 2: 1, 3: 1}
	game._match.points = {1: 2, 2: 3}
	game._match.kills = {1: 4, 2: 1}
	game._match.rounds_played = 5
	game._record_match_rankings()
	var entries: Array = game._rankings.get_entries("wins", false, -1, "points")
	game._rankings.reset_all()
	game._menu._text.free()
	game._menu._preview.free()
	game._menu.free()
	game._scoreboard._text.free()
	game._scoreboard.free()
	game._bgm.free()
	game.free()
	assert_int(entries.size()).is_equal(2)
	assert_str(entries[0]["name"]).is_equal("Beta")
	assert_int(entries[0]["stats"]["wins"]).is_equal(1)
	assert_int(entries[1]["stats"]["wins"]).is_equal(1)
	assert_int(entries[1]["stats"]["kills"]).is_equal(4)


func _menu() -> GameMenu:
	var catalog := MapCatalog.new()
	var menu := GameMenu.new()
	menu.catalog = catalog
	add_child(menu)
	auto_free(menu)
	menu.open()
	menu._enter_submenu(GameMenu.Mode.PLAYERS)
	return menu


func test_player_submenu_row_count_and_navigation() -> void:
	var menu := _menu()
	assert_int(menu._row_count()).is_equal(GameConfig.SLOT_COUNT * 3)


func test_player_controller_cycling() -> void:
	var menu := _menu()
	# Slot 0 steht per Default auf KEYBOARD_1
	assert_int(menu.config.slots[0]).is_equal(GameConfig.Controller.KEYBOARD_1)

	# Steuerung von Slot 0 ist Zeile 0
	menu._row = 0
	menu._change(1)
	# Nach KEYBOARD_1 folgt KEYBOARD_2
	assert_int(menu.config.slots[0]).is_equal(GameConfig.Controller.KEYBOARD_2)

	# Enter / Accept schaltet ebenfalls weiter
	menu._accept()
	assert_int(menu.config.slots[0]).is_equal(GameConfig.Controller.PAD_1)

	# Rückwärts schalten
	menu._change(-1)
	assert_int(menu.config.slots[0]).is_equal(GameConfig.Controller.KEYBOARD_2)


func test_player_off_and_active_slots() -> void:
	var menu := _menu()
	# Slot 2 ist standardmäßig OFF
	assert_int(menu.config.slots[2]).is_equal(GameConfig.Controller.OFF)
	assert_bool(menu.config.active_slots().has(2)).is_false()

	# Zeile für Slot 2 Steuerung ist 2 * 3 = 6
	menu._row = 6
	menu._change(1)
	# Slot 2 erhält einen freien Controller (KEYBOARD_2)
	assert_int(menu.config.slots[2]).is_not_equal(GameConfig.Controller.OFF)
	assert_bool(menu.config.active_slots().has(2)).is_true()

	# Bis zu OFF durchschalten
	while menu.config.slots[2] != GameConfig.Controller.OFF:
		menu._change(1)
	assert_int(menu.config.slots[2]).is_equal(GameConfig.Controller.OFF)
	assert_bool(menu.config.active_slots().has(2)).is_false()


func test_player_name_and_team_rows() -> void:
	var menu := _menu()
	# Zeile 1 ist Name von Slot 0
	menu._row = 1
	menu._accept()
	assert_bool(menu._editing).is_true()
	assert_str(menu._edit_kind).is_equal("name")
	assert_int(menu._edit_slot).is_equal(0)
	menu._editing = false

	# Zeile 2 ist Team von Slot 0
	menu._row = 2
	assert_int(menu.config.teams[0]).is_equal(0)
	menu._change(1)
	assert_int(menu.config.teams[0]).is_equal(1)
	menu._accept()
	assert_int(menu.config.teams[0]).is_equal(2)


func test_player_menu_rendering_and_scrolling() -> void:
	var menu := _menu()
	menu._render()
	assert_str(menu._text.text).contains(I18n.text("MENU_PLAYERS_TITLE"))
	assert_str(menu._text.text).contains(I18n.text("MENU_CONTROLLER"))

	# Zu Slot 6 navigieren (Zeile 6 * 3 = 18)
	menu._row = 18
	menu._render()
	assert_int(menu._player_first_slot).is_greater(0)
	assert_str(menu._text.text).contains("%s 7" % I18n.text("MENU_PLACE"))
