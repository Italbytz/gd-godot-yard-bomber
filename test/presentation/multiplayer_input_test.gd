extends GdUnitTestSuite

const MultiplayerInputManager = preload("res://addons/multiplayer_input/multiplayer_input_manager.gd")
const PlayerInputSlot = preload("res://addons/multiplayer_input/player_slot.gd")

func test_multiplayer_input_manager_initialization_and_slots() -> void:
	var mgr := MultiplayerInputManager.new()
	add_child(mgr)
	auto_free(mgr)
	
	assert_int(mgr.slots.size()).is_equal(4)
	# Wenn keine Controller verbunden sind, fallen Slots auf Tastatur-Layouts zurück
	mgr.auto_assign_slots([])
	assert_int(mgr.slots[0].device_type).is_equal(PlayerInputSlot.DeviceType.KEYBOARD_WASD)
	assert_int(mgr.slots[1].device_type).is_equal(PlayerInputSlot.DeviceType.KEYBOARD_ARROWS)
	assert_int(mgr.slots[2].device_type).is_equal(PlayerInputSlot.DeviceType.KEYBOARD_IJKL)
	assert_int(mgr.slots[3].device_type).is_equal(PlayerInputSlot.DeviceType.NONE)

func test_multiplayer_input_manager_joypad_assignment() -> void:
	var mgr := MultiplayerInputManager.new()
	add_child(mgr)
	auto_free(mgr)
	
	# Simulation von 2 Controllern
	mgr.auto_assign_slots([0, 1])
	assert_int(mgr.slots[0].device_type).is_equal(PlayerInputSlot.DeviceType.JOYPAD)
	assert_int(mgr.slots[0].joypad_id).is_equal(0)
	assert_int(mgr.slots[1].device_type).is_equal(PlayerInputSlot.DeviceType.JOYPAD)
	assert_int(mgr.slots[1].joypad_id).is_equal(1)
	assert_int(mgr.slots[2].device_type).is_equal(PlayerInputSlot.DeviceType.KEYBOARD_WASD)
	assert_int(mgr.slots[3].device_type).is_equal(PlayerInputSlot.DeviceType.KEYBOARD_ARROWS)

func test_multiplayer_input_slot_directional_vectors() -> void:
	var slot := PlayerInputSlot.new(0, PlayerInputSlot.DeviceType.NONE, -1)
	assert_vector(slot.get_move_vector()).is_equal(Vector2.ZERO)

