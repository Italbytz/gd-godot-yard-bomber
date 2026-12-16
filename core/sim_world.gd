class_name SimWorld
extends RefCounted

signal bomb_placed(bomb: SimBomb)
signal bomb_exploded(bomb: SimBomb, explosion: SimExplosion)
signal box_destroyed(cell: Vector2i)
signal extra_spawned(cell: Vector2i, type: int)
signal extra_destroyed(cell: Vector2i)
signal bomb_kicked(bomb: SimBomb)
signal bomb_thrown(bomb: SimBomb)
signal bomb_landed(bomb: SimBomb)
signal bomb_trapped(bomb: SimBomb)
signal extra_collected(player_id: int, type: int)
signal player_died(player_id: int, killer_id: int)
signal player_falling(player_id: int)
signal player_teleported(player_id: int, from_cell: Vector2i, to_cell: Vector2i)
signal sudden_death_started
signal blackout_changed(active: bool)
signal tile_vanishing(cell: Vector2i)
signal tile_vanished(cell: Vector2i)

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var board: SimBoard
var rng: RandomNumberGenerator
var players: Dictionary = {}
var bombs: Array[SimBomb] = []
var explosions: Array[SimExplosion] = []
# Vector2i -> SimExtra.Type
var extras: Dictionary = {}
# Extra-Typen, die nicht aus Boxen fallen (z. B. Kick/Glove als Startausrüstung).
var disabled_extras: Array = []

# Verbleibende Rundenzeit; unter 0 beginnt der Sudden Death.
var round_time_ms := SimConstants.ROUND_TIME_MS
var bomb_countdown_ms := SimConstants.BOMB_COUNTDOWN_MS
var hyper_mode := false
var max_power_mode := false
var ice_age_mode := false
var blackout_timer_ms := 0
var observer := SimObserver.new()
# Zelle -> Restzeit in ms, bis ein verschwindendes Feld zum Loch wird.
var vanishing: Dictionary = {}

var _next_bomb_id := 1
# Pfeilfelder: Zelle -> {chill_ms, bomb_id} (letzte Bombe, um Neuankömmlinge zu erkennen).
var _arrow_state: Dictionary = {}
# Vom Strahl getroffene Boxen bleiben bis zum Tick-Ende blockierend; erst dann Drop.
var _pending_boxes: Dictionary = {}


func _init(p_board: SimBoard, p_rng: RandomNumberGenerator = null) -> void:
	board = p_board
	if p_rng == null:
		p_rng = RandomNumberGenerator.new()
		p_rng.seed = 0
	rng = p_rng


func add_player(id: int, cell: Vector2i, team := 0) -> SimPlayer:
	var player := SimPlayer.new()
	player.id = id
	player.team = team
	player.cell = cell
	players[id] = player
	return player


# Setzt die gewünschte Bewegungsrichtung. Diagonale Eingaben werden auf die horizontale Achse reduziert.
func set_move_dir(player_id: int, dir: Vector2i) -> void:
	var player: SimPlayer = players.get(player_id)
	if player == null:
		return
	var clean := Vector2i(signi(dir.x), 0) if dir.x != 0 else Vector2i(0, signi(dir.y))
	if clean != player.move_dir:
		player.move_remainder_milli = 0
	if clean != Vector2i.ZERO:
		player.facing = -clean if player.disease == SimExtra.Type.REVERSE else clean
	player.move_dir = clean


func is_other_player_in(cell: Vector2i, except_id: int) -> bool:
	for id in players:
		var other: SimPlayer = players[id]
		if id != except_id and other.alive and other.cell == cell:
			return true
	return false


# Steht in `cell` ein lebender Gegner von `own_id`? Teamkollegen (gleiches Team > 0) zählen nicht.
func is_enemy_in(cell: Vector2i, own_id: int) -> bool:
	var own: SimPlayer = players.get(own_id)
	for id in players:
		var other: SimPlayer = players[id]
		if id == own_id or not other.alive or other.cell != cell:
			continue
		if own != null and own.team > 0 and other.team == own.team:
			continue
		return true
	return false


func bomb_at(cell: Vector2i) -> SimBomb:
	for bomb in bombs:
		if not bomb.flying and bomb.cell == cell:
			return bomb
	return null


func place_bomb(player_id: int) -> SimBomb:
	var player: SimPlayer = players.get(player_id)
	if player == null:
		return null
	return _spawn_bomb_at(player, player.cell)


func _spawn_bomb_at(player: SimPlayer, cell: Vector2i) -> SimBomb:
	if player == null or not player.can_place_bomb() or player.is_falling():
		return null
	if not board.in_bounds(cell) or board.is_blocking(cell) or SimTile.is_hole(board.get_tile(cell)) or bomb_at(cell) != null:
		return null
	var bomb := SimBomb.new()
	bomb.id = _next_bomb_id
	_next_bomb_id += 1
	bomb.owner_id = player.id
	bomb.cell = cell
	bomb.portal_lock_cell = cell
	bomb.power = 1 if player.disease == SimExtra.Type.WEAK_FLAME else player.power
	bomb.pierce = player.can_pierce
	bomb.remote = player.can_remote and player.disease != SimExtra.Type.SHORT_FUSE
	bomb.timer_ms = maxi(1000, int(roundi(bomb_countdown_ms * 0.6))) if hyper_mode else bomb_countdown_ms
	if player.disease == SimExtra.Type.SHORT_FUSE:
		bomb.timer_ms = mini(bomb.timer_ms, SimConstants.SHORT_FUSE_MS)
	bombs.append(bomb)
	player.active_bombs += 1
	bomb_placed.emit(bomb)
	return bomb


# Bomben-Taste (Taste 1): Mit Handschuh und stehend wird eine Bombe auf der eigenen Zelle geworfen; sonst wird normal eine Bombe gelegt.
func action_bomb(player_id: int) -> SimBomb:
	var player: SimPlayer = players.get(player_id)
	if player == null or not player.alive or player.is_falling():
		return null
	var under := bomb_at(player.cell)
	if under != null:
		if player.can_glove and not player.moved:
			throw_bomb(under, player.facing)
		return null
	return place_bomb(player_id)


# Spezial-Taste (Taste 2): Wenn eigene Fernzünd-Bomben liegen -> zünden; sonst mit Line-Bomb eine Bombenreihe legen.
func action_special(player_id: int) -> bool:
	var player: SimPlayer = players.get(player_id)
	if player == null or not player.alive or player.is_falling():
		return false
	var triggered := false
	for bomb in bombs:
		if bomb.owner_id == player_id and bomb.remote and not bomb.flying:
			bomb.remote = false
			bomb.timer_ms = 0
			triggered = true
	if triggered:
		_detonate_due_bombs()
		_resolve_pending_boxes()
		_apply_explosion_damage()
		return true
	if player.can_line_bomb:
		return _place_bomb_line(player) != null
	return false


func _place_bomb_line(player: SimPlayer) -> SimBomb:
	if player.facing == Vector2i.ZERO:
		return null
	var first_bomb: SimBomb = null
	var cursor := player.cell if bomb_at(player.cell) == null else player.cell + player.facing
	while player.can_place_bomb():
		if is_other_player_in(cursor, player.id):
			break
		var placed := _spawn_bomb_at(player, cursor)
		if placed == null:
			break
		if first_bomb == null:
			first_bomb = placed
		cursor += player.facing
	return first_bomb


func kick_bomb(bomb: SimBomb, dir: Vector2i) -> void:
	bomb.move_dir = dir
	bomb.move_remainder_milli = 0
	bomb_kicked.emit(bomb)


# Wirft die Bombe bis zu THROW_FIELDS Zellen weit. Nur unzerstörbare Wände halten sie vorher an (wie im Original-ClanBomber fliegt sie über Boxen hinweg).
func throw_bomb(bomb: SimBomb, dir: Vector2i) -> bool:
	if bomb.flying:
		return false
	var fields := _free_fields(bomb.cell, dir, SimConstants.THROW_FIELDS)
	if fields == 0:
		return false
	bomb.snap()
	bomb.move_dir = Vector2i.ZERO
	bomb.flying = true
	bomb.fly_dir = dir
	bomb.fly_remaining_px = fields * int(SimConstants.CELL_SIZE)
	bomb.fly_remainder_milli = 0
	bomb_thrown.emit(bomb)
	return true


func _free_fields(origin: Vector2i, dir: Vector2i, max_fields: int) -> int:
	var count := 0
	for i in range(1, max_fields + 1):
		var cell := origin + dir * i
		if not board.in_bounds(cell) or board.get_tile(cell) == SimTile.Type.WALL:
			break
		count += 1
	return count


func tick(dt_ms: int) -> void:
	for player: SimPlayer in players.values():
		if player.shield_grace_ms > 0:
			player.shield_grace_ms = maxi(0, player.shield_grace_ms - dt_ms)
		if player.portal_cooldown_ms > 0:
			player.portal_cooldown_ms = maxi(0, player.portal_cooldown_ms - dt_ms)
	_update_sudden_death(dt_ms)
	_move_players(dt_ms)
	_slide_on_ice(dt_ms)
	_update_portals()
	_update_falling(dt_ms)
	_move_bombs(dt_ms)
	_update_bomb_portals()
	_collect_extras()
	_update_diseases(dt_ms)
	_update_blackout(dt_ms)
	_age_explosions(dt_ms)
	for bomb in bombs:
		if not bomb.flying and not bomb.remote:
			bomb.timer_ms -= dt_ms
	_detonate_due_bombs()
	_resolve_pending_boxes()
	_apply_explosion_damage()


func _move_players(dt_ms: int) -> void:
	for id in players:
		var player: SimPlayer = players[id]
		if not player.alive or player.is_falling() or player.move_dir == Vector2i.ZERO:
			player.moved = false
			continue
		var dir := -player.move_dir if player.disease == SimExtra.Type.REVERSE else player.move_dir
		var eff_speed := player.speed()
		if board.get_tile(player.cell) == SimTile.Type.MUD:
			eff_speed = maxi(SimConstants.MIN_PLAYER_SPEED, eff_speed / 2)
		player.move_remainder_milli += eff_speed * dt_ms
		var span := player.move_remainder_milli / 1000
		player.move_remainder_milli -= span * 1000
		var before := player.pos
		if not SimMovement.advance(self, player, dir, span):
			player.move_remainder_milli = 0
		player.moved = player.pos != before


func apply_round_mods(mods: Dictionary) -> void:
	hyper_mode = bool(mods.get("hyper", false))
	max_power_mode = bool(mods.get("max_power", false))
	ice_age_mode = bool(mods.get("ice_age", false))
	for player: SimPlayer in players.values():
		player.speed_bonus = 45 if hyper_mode else 0
		if max_power_mode:
			player.max_bombs = maxi(player.max_bombs, 4)
			player.skateboards = maxi(player.skateboards, 2)
			player.can_kick = true


func _is_ice_cell(cell: Vector2i) -> bool:
	var t := board.get_tile(cell)
	return t == SimTile.Type.ICE or (ice_age_mode and t == SimTile.Type.GROUND)


# Eis schiebt jede Figur mit 80 px/s in ihre letzte Blickrichtung weiter.
func _slide_on_ice(dt_ms: int) -> void:
	for id in players:
		var player: SimPlayer = players[id]
		if not player.alive or not _is_ice_cell(player.cell):
			player.ice_remainder_milli = 0
			continue
		player.ice_remainder_milli += SimConstants.ICE_SPEED * dt_ms
		var span := player.ice_remainder_milli / 1000
		player.ice_remainder_milli -= span * 1000
		if not SimMovement.advance(self, player, player.facing, span):
			player.ice_remainder_milli = 0


func _has_passable_neighbor(cell: Vector2i) -> bool:
	for dir in DIRECTIONS:
		var nb := cell + dir
		if not board.is_blocking(nb) and not SimTile.is_hole(board.get_tile(nb)):
			return true
	return false


func _update_portals() -> void:
	for id in players:
		var player: SimPlayer = players[id]
		if not player.alive or player.is_falling():
			continue
		var c := player.cell
		if c != player.portal_lock_cell and not SimTile.is_portal(board.get_tile(c)):
			player.portal_lock_cell = Vector2i(-99, -99)
		elif c == player.portal_lock_cell and player.portal_cooldown_ms <= 0 and player.move_dir != Vector2i.ZERO and not _has_passable_neighbor(c):
			player.portal_lock_cell = Vector2i(-99, -99)
		if SimTile.is_portal(board.get_tile(c)) and c != player.portal_lock_cell:
			var partner := board.find_portal_partner(c)
			if partner != Vector2i(-1, -1) and not board.is_blocking(partner) and not SimTile.is_hole(board.get_tile(partner)):
				player.cell = partner
				player.portal_lock_cell = partner
				player.portal_cooldown_ms = 350
				player.move_remainder_milli = 0
				player.ice_remainder_milli = 0
				player_teleported.emit(player.id, c, partner)


func _update_bomb_portals() -> void:
	for bomb in bombs:
		if bomb.flying or bomb.trapped or bomb.trap_flight:
			continue
		var c := bomb.cell
		if c != bomb.portal_lock_cell and not SimTile.is_portal(board.get_tile(c)):
			bomb.portal_lock_cell = Vector2i(-99, -99)
		if bomb.move_dir != Vector2i.ZERO and SimTile.is_portal(board.get_tile(c)) and c != bomb.portal_lock_cell:
			var partner := board.find_portal_partner(c)
			if partner != Vector2i(-1, -1) and not board.is_blocking(partner) and not SimTile.is_hole(board.get_tile(partner)) and bomb_at(partner) == null:
				bomb.cell = partner
				bomb.portal_lock_cell = partner
				bomb.move_remainder_milli = 0


func _move_bombs(dt_ms: int) -> void:
	_update_arrows(dt_ms)
	for bomb in bombs:
		if bomb.trapped or bomb.trap_flight:
			_update_trap(bomb, dt_ms)
			continue
		if not bomb.flying and board.get_tile(bomb.cell) == SimTile.Type.TRAP:
			_trap_bomb(bomb)
			continue
		if bomb.flying:
			_fly(bomb, dt_ms)
		elif bomb.move_dir != Vector2i.ZERO:
			var speed := SimConstants.BOMB_SPEED
			if _is_ice_cell(bomb.cell):
				speed += SimConstants.ICE_SPEED
			bomb.move_remainder_milli += speed * dt_ms
			var span := bomb.move_remainder_milli / 1000
			bomb.move_remainder_milli -= span * 1000
			if not SimMovement.advance_bomb(self, bomb, span):
				bomb.move_dir = Vector2i.ZERO
				bomb.move_remainder_milli = 0
				bomb.snap()


# Landet auf einer Zelle mit einer anderen Bombe, fliegt sie eine Zelle weiter oder schwebt, bis das möglich ist.
func _fly(bomb: SimBomb, dt_ms: int) -> void:
	bomb.fly_remainder_milli += SimConstants.BOMB_SPEED * dt_ms
	var span := mini(bomb.fly_remainder_milli / 1000, bomb.fly_remaining_px)
	bomb.fly_remainder_milli -= bomb.fly_remainder_milli / 1000 * 1000
	bomb.pos += bomb.fly_dir * span
	bomb.fly_remaining_px -= span
	if bomb.fly_remaining_px > 0:
		return
	bomb.snap()
	if bomb_at(bomb.cell) != null:
		if _free_fields(bomb.cell, bomb.fly_dir, 1) == 1:
			bomb.fly_remaining_px = int(SimConstants.CELL_SIZE)
		return
	bomb.flying = false
	bomb_landed.emit(bomb)


func _age_explosions(dt_ms: int) -> void:
	for explosion in explosions:
		explosion.remaining_ms -= dt_ms
	explosions = explosions.filter(func(e: SimExplosion) -> bool: return e.remaining_ms > 0)


func _detonate_due_bombs() -> void:
	while true:
		var due: SimBomb = null
		for bomb in bombs:
			if not bomb.flying and bomb.timer_ms <= 0 and (due == null or bomb.id < due.id):
				due = bomb
		if due == null:
			return
		_detonate(due)


func _detonate(bomb: SimBomb) -> void:
	bombs.erase(bomb)
	var owner: SimPlayer = players.get(bomb.owner_id)
	if owner != null:
		owner.active_bombs -= 1
	var explosion := SimExplosion.new()
	explosion.owner_id = bomb.owner_id
	explosion.origin = bomb.cell
	explosion.cells.append(bomb.cell)
	for dir in DIRECTIONS:
		_cast_ray(explosion, bomb.power, dir, bomb.pierce)
	for cell in explosion.cells:
		_chain_bomb_at(cell)
	explosions.append(explosion)
	bomb_exploded.emit(bomb, explosion)


# Stoppt vor Blockierern und vor Extras; mit Pierce schlägt der Strahl durch zerstörbare Boxen hindurch.
func _cast_ray(explosion: SimExplosion, power: int, dir: Vector2i, pierce := false) -> void:
	for step in range(1, power + 1):
		var cell := explosion.origin + dir * step
		if not board.in_bounds(cell):
			return
		var tile := board.get_tile(cell)
		if SimTile.is_blocking(tile):
			if SimTile.is_destructible(tile):
				_pending_boxes[cell] = true
				if pierce:
					explosion.cells.append(cell)
					continue
			return
		if extras.has(cell):
			extras.erase(cell)
			extra_destroyed.emit(cell)
			return
		explosion.cells.append(cell)


func _chain_bomb_at(cell: Vector2i) -> void:
	for other in bombs:
		if not other.flying and other.cell == cell:
			other.remote = false
			other.timer_ms = mini(other.timer_ms, SimConstants.BOMB_CHAIN_DELAY_MS)


func _resolve_pending_boxes() -> void:
	for cell: Vector2i in _pending_boxes:
		board.set_tile(cell, SimTile.Type.GROUND)
		box_destroyed.emit(cell)
		var drop := SimExtra.roll(rng, disabled_extras)
		if drop != SimExtra.Type.NONE:
			extras[cell] = drop
			extra_spawned.emit(cell, drop)
	_pending_boxes.clear()


func _apply_explosion_damage() -> void:
	for explosion in explosions:
		for player_id in players:
			var player: SimPlayer = players[player_id]
			if player.alive and player.cell in explosion.cells:
				if player.shield_grace_ms > 0:
					continue
				if player.has_shield:
					player.has_shield = false
					player.shield_grace_ms = SimConstants.SHIELD_GRACE_MS
					continue
				player.alive = false
				_drop_collected_extras(player)
				var killer_id := explosion.owner_id
				if killer_id != player.id and players.has(killer_id):
					players[killer_id].kills += 1
				player_died.emit(player.id, killer_id)


# Aufnahme beim Betreten (gerundete Zelle). Jede Aufnahme heilt zuerst eine aktive Krankheit.
func _collect_extras() -> void:
	for id in players:
		var player: SimPlayer = players[id]
		if not player.alive or not extras.has(player.cell):
			continue
		var type: int = extras[player.cell]
		extras.erase(player.cell)
		_cure(player)
		_apply_extra(player, type)
		extra_collected.emit(player.id, type)


func _apply_extra(player: SimPlayer, type: int) -> void:
	match type:
		SimExtra.Type.BOMB:
			if player.max_bombs < SimConstants.MAX_BOMBS:
				player.max_bombs += 1
				player.extra_bombs += 1
		SimExtra.Type.POWER:
			if player.power < SimConstants.MAX_POWER:
				player.power += 1
				player.extra_power += 1
		SimExtra.Type.SKATEBOARD:
			if player.skateboards < SimConstants.MAX_SKATEBOARDS:
				player.skateboards += 1
				player.extra_skateboards += 1
		SimExtra.Type.KICK:
			player.can_kick = true
			player.extra_kick += 1
		SimExtra.Type.GLOVE:
			player.can_glove = true
			player.extra_gloves += 1
		SimExtra.Type.PIERCE_BOMB:
			player.can_pierce = true
			player.extra_pierce += 1
		SimExtra.Type.LINE_BOMB:
			player.can_line_bomb = true
			player.extra_line_bomb += 1
		SimExtra.Type.FULL_FIRE:
			player.power = SimConstants.MAX_POWER
			player.extra_full_fire += 1
		SimExtra.Type.SHIELD:
			player.has_shield = true
			player.extra_shield += 1
		SimExtra.Type.REMOTE_CONTROL:
			player.can_remote = true
			player.extra_remote += 1
		SimExtra.Type.BLACKOUT:
			var was_active := blackout_timer_ms > 0
			blackout_timer_ms = SimConstants.BLACKOUT_DROP_DURATION_MS
			if not was_active:
				blackout_changed.emit(true)
		SimExtra.Type.OVERDRIVE, SimExtra.Type.REVERSE, SimExtra.Type.AUTOBOMB, SimExtra.Type.SLOW, SimExtra.Type.NO_BOMB, SimExtra.Type.SHORT_FUSE, SimExtra.Type.WEAK_FLAME:
			_infect(player, type)


func _infect(player: SimPlayer, type: int) -> void:
	player.disease = type
	player.disease_ms = SimConstants.DISEASE_DURATION_MS
	player.move_remainder_milli = 0


# Beim Heilen taucht das passende Krankheits-Extra wieder auf dem Feld auf.
func _cure(player: SimPlayer) -> void:
	if not player.is_diseased():
		return
	var type := player.disease
	player.disease = SimExtra.Type.NONE
	player.disease_ms = 0
	_spawn_extra_on_free_cell(type)


func _update_blackout(dt_ms: int) -> void:
	if blackout_timer_ms <= 0:
		return
	blackout_timer_ms = maxi(0, blackout_timer_ms - dt_ms)
	if blackout_timer_ms == 0:
		blackout_changed.emit(false)


func _update_diseases(dt_ms: int) -> void:
	for id in players:
		var player: SimPlayer = players[id]
		if not player.alive or not player.is_diseased():
			continue
		player.disease_ms -= dt_ms
		if player.disease_ms <= 0:
			player.disease = SimExtra.Type.NONE
			player.disease_ms = 0
			continue
		if player.disease == SimExtra.Type.AUTOBOMB:
			place_bomb(player.id)
		for other_id in players:
			var other: SimPlayer = players[other_id]
			if other != player and other.alive and not other.is_diseased() and other.cell == player.cell:
				_infect(other, player.disease)


# Eingesammelte Extras fallen beim Tod auf zufällige freie Felder (Startausrüstung nicht).
func _drop_collected_extras(player: SimPlayer) -> void:
	for pair in [
		[SimExtra.Type.BOMB, player.extra_bombs], [SimExtra.Type.POWER, player.extra_power],
		[SimExtra.Type.SKATEBOARD, player.extra_skateboards], [SimExtra.Type.KICK, player.extra_kick],
		[SimExtra.Type.GLOVE, player.extra_gloves], [SimExtra.Type.PIERCE_BOMB, player.extra_pierce],
		[SimExtra.Type.LINE_BOMB, player.extra_line_bomb], [SimExtra.Type.SHIELD, player.extra_shield],
		[SimExtra.Type.REMOTE_CONTROL, player.extra_remote], [SimExtra.Type.FULL_FIRE, player.extra_full_fire],
	]:
		for i in pair[1]:
			_spawn_extra_on_free_cell(pair[0])
	player.extra_bombs = 0
	player.extra_power = 0
	player.extra_skateboards = 0
	player.extra_kick = 0
	player.extra_gloves = 0
	player.extra_pierce = 0
	player.extra_line_bomb = 0
	player.extra_shield = 0
	player.extra_remote = 0
	player.extra_full_fire = 0


func _spawn_extra_on_free_cell(type: int) -> void:
	var free: Array[Vector2i] = []
	for y in board.height:
		for x in board.width:
			var cell := Vector2i(x, y)
			if not board.is_blocking(cell) and not SimTile.is_hole(board.get_tile(cell)) and not extras.has(cell) and bomb_at(cell) == null:
				free.append(cell)
	if free.is_empty():
		return
	var target: Vector2i = free[rng.randi() % free.size()]
	extras[target] = type
	extra_spawned.emit(target, type)


# Pfeil: Eine ruhende oder passende Bombe wird in Pfeilrichtung geschoben. Eine entgegenkommende Bombe
# wird eingerastet und nach 0,5 s umgelenkt.
func _update_arrows(dt_ms: int) -> void:
	for y in board.height:
		for x in board.width:
			var cell := Vector2i(x, y)
			var dir := SimTile.arrow_direction(board.get_tile(cell))
			if dir == Vector2i.ZERO:
				continue
			var bomb := bomb_at(cell)
			var state: Dictionary = _arrow_state.get(cell, {"chill_ms": 0, "bomb_id": 0})
			if bomb == null:
				_arrow_state.erase(cell)
				continue
			var is_new: bool = state.bomb_id != bomb.id
			if bomb.move_dir != Vector2i.ZERO and bomb.move_dir != dir and bomb.move_dir == -dir and is_new:
				bomb.snap()
				bomb.move_dir = Vector2i.ZERO
				bomb.move_remainder_milli = 0
				state.chill_ms = SimConstants.ARROW_CHILL_MS
			if state.chill_ms > 0:
				state.chill_ms -= dt_ms
			elif bomb.move_dir != dir:
				bomb.move_dir = dir
				bomb.move_remainder_milli = 0
			state.bomb_id = bomb.id
			_arrow_state[cell] = state


# Fallen halten die Bombe 1 s außerhalb des Spiels, dann fliegt sie über Wände auf ein zufälliges freies Feld.
func _trap_bomb(bomb: SimBomb) -> void:
	bomb.snap()
	bomb.move_dir = Vector2i.ZERO
	bomb.flying = true
	bomb.trapped = true
	bomb.trap_ms = SimConstants.TRAP_HOLD_MS
	bomb_trapped.emit(bomb)


func _update_trap(bomb: SimBomb, dt_ms: int) -> void:
	if bomb.trapped:
		bomb.trap_ms -= dt_ms
		if bomb.trap_ms > 0:
			return
		var target := _random_passable_cell()
		if target == Vector2i(-1, -1):
			_remove_bomb(bomb)
			return
		bomb.trapped = false
		bomb.trap_flight = true
		bomb.trap_from = bomb.pos
		bomb.trap_to = target * int(SimConstants.CELL_SIZE)
		bomb.trap_elapsed_ms = 0
		var distance := Vector2(bomb.trap_to - bomb.trap_from).length()
		bomb.trap_total_ms = maxi(1, int(distance * 1000.0 / SimConstants.TRAP_FLIGHT_SPEED))
		bomb_thrown.emit(bomb)
		return
	bomb.trap_elapsed_ms += dt_ms
	if bomb.trap_elapsed_ms < bomb.trap_total_ms:
		var t := float(bomb.trap_elapsed_ms) / bomb.trap_total_ms
		bomb.pos = Vector2i((Vector2(bomb.trap_from).lerp(Vector2(bomb.trap_to), t)).round())
		return
	bomb.pos = bomb.trap_to
	bomb.trap_flight = false
	bomb.flying = false
	bomb.timer_ms = SimConstants.TRAP_FUSE_MS
	bomb_landed.emit(bomb)


func is_sudden_death() -> bool:
	return round_time_ms < 0


func _update_sudden_death(dt_ms: int) -> void:
	round_time_ms -= dt_ms
	if round_time_ms < 0:
		observer.step(self, dt_ms)
	for cell: Vector2i in vanishing.keys():
		vanishing[cell] -= dt_ms
		if vanishing[cell] <= 0:
			vanishing.erase(cell)
			board.set_tile(cell, SimTile.Type.NONE)
			tile_vanished.emit(cell)


# Mauern werden zu Boden, Boxen zerbrechen (mit Drop), alles andere verschwindet nach 1 s und wird zum Loch.
func vanish_tile(cell: Vector2i) -> void:
	match board.get_tile(cell):
		SimTile.Type.WALL:
			board.set_tile(cell, SimTile.Type.GROUND)
			tile_vanished.emit(cell)
		SimTile.Type.BOX:
			_pending_boxes[cell] = true
		SimTile.Type.NONE, SimTile.Type.VANISHING, SimTile.Type.HOLE:
			pass
		_:
			board.set_tile(cell, SimTile.Type.VANISHING)
			vanishing[cell] = SimConstants.VANISH_MS
			if extras.has(cell):
				var type: int = extras[cell]
				extras.erase(cell)
				extra_destroyed.emit(cell)
				_spawn_extra_on_free_cell(type)
			tile_vanishing.emit(cell)


# Zufälliges Ziel für den Observer: nicht NONE und nicht schon verschwindend; (-1, -1) falls es keines gibt.
func random_vanishable_cell() -> Vector2i:
	var candidates: Array[Vector2i] = []
	for y in board.height:
		for x in board.width:
			var tile := board.get_tile(Vector2i(x, y))
			if tile != SimTile.Type.NONE and tile != SimTile.Type.VANISHING and tile != SimTile.Type.HOLE:
				candidates.append(Vector2i(x, y))
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[rng.randi() % candidates.size()]


# Wer auf einem Loch steht, stürzt 1 s lang und stirbt dann; Bomben verschwinden ohne Detonation.
func _update_falling(dt_ms: int) -> void:
	for id in players:
		var player: SimPlayer = players[id]
		if not player.alive:
			continue
		var tile := board.get_tile(player.cell) if board.in_bounds(player.cell) else SimTile.Type.NONE
		if not SimTile.is_hole(tile):
			continue
		var is_first := player.fall_ms < 0
		player.fall_ms = SimConstants.FALL_MS if is_first else player.fall_ms - dt_ms
		if is_first:
			player_falling.emit(player.id)
		if player.fall_ms <= 0:
			player.alive = false
			_drop_collected_extras(player)
			player_died.emit(player.id, -1)
	for bomb in bombs.duplicate():
		if not bomb.flying:
			var tile := board.get_tile(bomb.cell) if board.in_bounds(bomb.cell) else SimTile.Type.NONE
			if SimTile.is_hole(tile):
				_remove_bomb(bomb)


func _random_passable_cell() -> Vector2i:
	var free: Array[Vector2i] = []
	for y in board.height:
		for x in board.width:
			var cell := Vector2i(x, y)
			if not board.is_blocking(cell) and not SimTile.is_hole(board.get_tile(cell)):
				free.append(cell)
	if free.is_empty():
		return Vector2i(-1, -1)
	return free[rng.randi() % free.size()]


func _remove_bomb(bomb: SimBomb) -> void:
	bombs.erase(bomb)
	var owner: SimPlayer = players.get(bomb.owner_id)
	if owner != null:
		owner.active_bombs -= 1
