class_name SimExtraPickupTest
extends GdUnitTestSuite


func _world() -> SimWorld:
	var board := SimBoard.empty()
	for x in board.width:
		board.set_tile(Vector2i(x, 0), SimTile.Type.WALL)
		board.set_tile(Vector2i(x, board.height - 1), SimTile.Type.WALL)
	for y in board.height:
		board.set_tile(Vector2i(0, y), SimTile.Type.WALL)
		board.set_tile(Vector2i(board.width - 1, y), SimTile.Type.WALL)
	var world := SimWorld.new(board)
	world.add_player(1, Vector2i(2, 2))
	return world


func _give(world: SimWorld, type: int, cell := Vector2i(2, 2)) -> void:
	world.extras[cell] = type
	world.tick(1)


func test_basic_extras_apply_and_are_consumed() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	_give(world, SimExtra.Type.BOMB)
	_give(world, SimExtra.Type.POWER)
	_give(world, SimExtra.Type.SKATEBOARD)
	_give(world, SimExtra.Type.KICK)
	_give(world, SimExtra.Type.GLOVE)
	assert_int(p.max_bombs).is_equal(SimConstants.START_BOMBS + 1)
	assert_int(p.power).is_equal(SimConstants.START_POWER + 1)
	assert_int(p.skateboards).is_equal(1)
	assert_bool(p.can_kick).is_true()
	assert_bool(p.can_glove).is_true()
	assert_bool(world.extras.is_empty()).is_true()


func test_extras_are_capped() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	p.max_bombs = SimConstants.MAX_BOMBS
	p.power = SimConstants.MAX_POWER
	p.skateboards = SimConstants.MAX_SKATEBOARDS
	_give(world, SimExtra.Type.BOMB)
	_give(world, SimExtra.Type.POWER)
	_give(world, SimExtra.Type.SKATEBOARD)
	assert_int(p.max_bombs).is_equal(SimConstants.MAX_BOMBS)
	assert_int(p.power).is_equal(SimConstants.MAX_POWER)
	assert_int(p.skateboards).is_equal(SimConstants.MAX_SKATEBOARDS)


func test_pickup_signal_and_walking_onto_extra() -> void:
	var world := _world()
	world.extras[Vector2i(3, 2)] = SimExtra.Type.POWER
	var seen: Array = []
	world.extra_collected.connect(func(id: int, type: int) -> void: seen.append([id, type]))
	world.set_move_dir(1, Vector2i.RIGHT)
	for i in 100:
		world.tick(10)
	assert_array(seen).is_equal([[1, SimExtra.Type.POWER]])


func test_dead_player_does_not_collect() -> void:
	var world := _world()
	world.players[1].alive = false
	_give(world, SimExtra.Type.POWER)
	assert_bool(world.extras.has(Vector2i(2, 2))).is_true()


func test_overdrive_adds_speed_and_expires() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	_give(world, SimExtra.Type.OVERDRIVE)
	assert_int(p.speed()).is_equal(90 + 600)
	world.tick(SimConstants.DISEASE_DURATION_MS)
	assert_bool(p.is_diseased()).is_false()
	assert_int(p.speed()).is_equal(90)


func test_reverse_inverts_direction() -> void:
	var world := _world()
	_give(world, SimExtra.Type.REVERSE)
	var start: Vector2i = world.players[1].pos
	world.set_move_dir(1, Vector2i.RIGHT)
	for i in 20:
		world.tick(10)
	assert_int(world.players[1].pos.x).is_less(start.x)


func test_autobomb_places_bombs_whenever_possible() -> void:
	var world := _world()
	_give(world, SimExtra.Type.AUTOBOMB)
	assert_int(world.bombs.size()).is_equal(1)
	world.tick(SimConstants.BOMB_COUNTDOWN_MS)
	assert_bool(world.players[1].alive).is_false()


func test_any_pickup_cures_and_respawns_disease_extra() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	_give(world, SimExtra.Type.REVERSE)
	assert_int(p.disease).is_equal(SimExtra.Type.REVERSE)
	_give(world, SimExtra.Type.POWER)
	assert_bool(p.is_diseased()).is_false()
	assert_int(p.power).is_equal(SimConstants.START_POWER + 1)
	assert_int(world.extras.size()).is_equal(1)
	assert_int(world.extras.values()[0]).is_equal(SimExtra.Type.REVERSE)


func test_new_disease_replaces_old_and_respawns_old_extra() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	_give(world, SimExtra.Type.REVERSE)
	_give(world, SimExtra.Type.OVERDRIVE)
	assert_int(p.disease).is_equal(SimExtra.Type.OVERDRIVE)
	assert_array(world.extras.values()).is_equal([SimExtra.Type.REVERSE])


func test_disease_spreads_on_contact() -> void:
	var world := _world()
	var other := world.add_player(2, Vector2i(2, 2))
	_give(world, SimExtra.Type.OVERDRIVE, Vector2i(5, 5))
	world.players[1].disease = SimExtra.Type.OVERDRIVE
	world.players[1].disease_ms = 5000
	world.tick(1)
	assert_int(other.disease).is_equal(SimExtra.Type.OVERDRIVE)
	assert_int(other.disease_ms).is_greater_equal(SimConstants.DISEASE_DURATION_MS - 1)


func test_death_drops_only_collected_extras() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	p.power = 3
	_give(world, SimExtra.Type.POWER)
	_give(world, SimExtra.Type.KICK)
	var other := world.add_player(2, Vector2i(9, 9))
	other.power = 1
	world.players[1].cell = Vector2i(8, 9)
	world.place_bomb(1)
	world.players[1].cell = Vector2i(9, 9)
	world.players[1].power = 1
	world.tick(SimConstants.BOMB_COUNTDOWN_MS)
	assert_bool(p.alive).is_false()
	assert_int(world.extras.size()).is_equal(2)
	var types: Array = world.extras.values()
	types.sort()
	assert_array(types).is_equal([SimExtra.Type.POWER, SimExtra.Type.KICK])
	assert_int(p.extra_power).is_equal(0)


func test_new_powerups_pierce_line_full_fire_and_shield() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	_give(world, SimExtra.Type.FULL_FIRE)
	assert_int(p.power).is_equal(SimConstants.MAX_POWER)

	_give(world, SimExtra.Type.PIERCE_BOMB)
	assert_bool(p.can_pierce).is_true()
	world.board.set_tile(Vector2i(3, 2), SimTile.Type.BOX)
	world.board.set_tile(Vector2i(4, 2), SimTile.Type.BOX)
	world.place_bomb(1)
	world.tick(SimConstants.BOMB_COUNTDOWN_MS)
	assert_int(world.board.get_tile(Vector2i(3, 2))).is_equal(SimTile.Type.GROUND)
	assert_int(world.board.get_tile(Vector2i(4, 2))).is_equal(SimTile.Type.GROUND)
	assert_bool(p.alive).is_false()

	var w2 := _world()
	var p2: SimPlayer = w2.players[1]
	_give(w2, SimExtra.Type.SHIELD)
	assert_bool(p2.has_shield).is_true()
	w2.place_bomb(1)
	w2.tick(SimConstants.BOMB_COUNTDOWN_MS)
	assert_bool(p2.alive).is_true()
	assert_bool(p2.has_shield).is_false()

	var w3 := _world()
	var p3: SimPlayer = w3.players[1]
	p3.max_bombs = 3
	p3.facing = Vector2i.RIGHT
	_give(w3, SimExtra.Type.LINE_BOMB)
	_give(w3, SimExtra.Type.GLOVE)
	w3.action_special(1)
	assert_int(w3.bombs.size()).is_equal(3)

	var w4 := _world()
	var p4: SimPlayer = w4.players[1]
	_give(w4, SimExtra.Type.REMOTE_CONTROL)
	assert_bool(p4.can_remote).is_true()
	var rb := w4.action_bomb(1)
	assert_bool(rb.remote).is_true()
	w4.tick(SimConstants.BOMB_COUNTDOWN_MS + 1000)
	assert_int(w4.bombs.size()).is_equal(1)
	p4.cell = Vector2i(8, 8)
	assert_bool(w4.action_special(1)).is_true()
	assert_int(w4.bombs.size()).is_equal(0)


func test_new_diseases_slow_no_bomb_short_fuse_and_weak_flame() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	var base_speed := p.speed()
	_give(world, SimExtra.Type.SLOW)
	assert_int(p.speed()).is_less(base_speed)

	_give(world, SimExtra.Type.NO_BOMB)
	assert_bool(p.can_place_bomb()).is_false()
	assert_object(world.place_bomb(1)).is_null()

	_give(world, SimExtra.Type.SHORT_FUSE)
	var b1 := world.place_bomb(1)
	assert_int(b1.timer_ms).is_equal(SimConstants.SHORT_FUSE_MS)

	p.power = 5
	_give(world, SimExtra.Type.WEAK_FLAME)
	var w2 := _world()
	var p2: SimPlayer = w2.players[1]
	p2.power = 5
	_give(w2, SimExtra.Type.WEAK_FLAME)
	var b2 := w2.place_bomb(1)
	assert_int(b2.power).is_equal(1)


func test_full_fire_drops_full_fire_on_death() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	_give(world, SimExtra.Type.FULL_FIRE)
	assert_int(p.power).is_equal(SimConstants.MAX_POWER)
	world.extras.clear()
	world._drop_collected_extras(p)
	assert_int(world.extras.values().count(SimExtra.Type.FULL_FIRE)).is_equal(1)
	assert_int(world.extras.values().count(SimExtra.Type.POWER)).is_equal(0)


func test_blackout_drop_sets_timer_and_expires() -> void:
	var world := _world()
	var p: SimPlayer = world.players[1]
	var states: Array[bool] = []
	world.blackout_changed.connect(func(active: bool) -> void: states.append(active))

	_give(world, SimExtra.Type.BLACKOUT)
	assert_int(world.blackout_timer_ms).is_equal(SimConstants.BLACKOUT_DROP_DURATION_MS - 1)
	assert_bool(p.is_diseased()).is_false()
	assert_array(states).is_equal([true])

	world.tick(SimConstants.BLACKOUT_DROP_DURATION_MS - 2)
	assert_int(world.blackout_timer_ms).is_equal(1)
	assert_array(states).is_equal([true])

	world.tick(1)
	assert_int(world.blackout_timer_ms).is_equal(0)
	assert_array(states).is_equal([true, false])
