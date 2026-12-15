class_name SimAI
extends RefCounted
## Einfache Heuristik-AI (ohne Zufall, daher reproduzierbar). Ersatz für Controller_AI des Originals.
## Je Tick: 1. aus Gefahrenzonen fliehen, 2. Bombe legen, wenn sie eine Box oder einen Gegner trifft
## und ein Fluchtweg existiert, 3. Extras einsammeln, 4. zu einer sinnvollen Bombenposition laufen.
## Gefahr wird zeitlich bewertet: Eine Gefahrenzelle darf nur betreten werden, wenn man sie vor der Detonation wieder verlässt.
## Nicht berücksichtigt: Kick, Glove, Eis, Pfeile, Fallen und Löcher als Wegpunkte (sie gelten als Hindernis).

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const MAX_PICKUP_DISTANCE := 8
# Entscheidungsintervall; hält die Kosten niedrig und die Reaktion trotzdem schnell.
const THINK_MS := 50
# Zeitreserve vor einer Detonation, in ms.
const SAFETY_MS := 150
# Maximaler Versatz (in Pixeln) zur Zellmitte, bei dem die KI auf einem sicheren Feld stehen bleibt.
const CENTER_TOLERANCE := 8

var player_id := 0
var _think_timer_ms := 0
var _last_cell := Vector2i(-1, -1)
var _prev_cell := Vector2i(-1, -1)
var _ping_pong_count := 0
var _stuck_ms := 0
var _dir_offset := 0
var _tabu_cells: Dictionary = {}


func _init(p_player_id: int = 0) -> void:
	player_id = p_player_id
	_dir_offset = posmod(p_player_id - 1, DIRECTIONS.size())


# Setzt Bewegung und legt ggf. eine Bombe für den eigenen Spieler. Pro Tick aufrufen.
func update(world: SimWorld, dt_ms: int) -> void:
	var player: SimPlayer = world.players.get(player_id)
	if player == null or not player.alive or player.is_falling():
		if player != null:
			world.set_move_dir(player_id, Vector2i.ZERO)
		return
	_decay_tabu(dt_ms)
	_track_loop_state(world, player, dt_ms)
	_think_timer_ms -= dt_ms
	if _think_timer_ms > 0:
		return
	_think_timer_ms = THINK_MS
	var dir := decide(world, player)
	world.set_move_dir(player_id, -dir if player.disease == SimExtra.Type.REVERSE else dir)
	if player.can_remote and _should_detonate_remote(world, player):
		world.action_special(player_id)


# Liefert die gewünschte Laufrichtung (ZERO = stehen). Kann dabei eine Bombe legen.
func decide(world: SimWorld, player: SimPlayer) -> Vector2i:
	var danger := danger_cells(world)
	var here := player.cell
	if danger.has(here):
		# Taktik B: Auf dem Rückzug eine zweite Bombe legen, wenn genug Zeit ist und ein Gegner in Reichweite ist
		if player.can_place_bomb() and player.active_bombs >= 1 and world.bomb_at(here) == null \
				and int(danger.get(here, 0)) > 1400 and _enemy_nearby(world, player, here, _effective_power(player) + 3) \
				and _has_escape(world, player, here, danger):
			world.action_bomb(player_id)
			return Vector2i.ZERO
		var flee := _search(world, player, here, func(c: Vector2i) -> bool: return not danger.has(c), false, danger)
		return flee[0]
	# Taktik A: Offensiver Kick auf eine angrenzende Bombe in Richtung eines Gegners
	if player.can_kick:
		var kick_dir := _offensive_kick_dir(world, player, here, danger)
		if kick_dir != Vector2i.ZERO:
			return kick_dir
	if player.can_glove and world.bomb_at(here) != null:
		for step in range(2, SimConstants.THROW_FIELDS + 1):
			var target := here + player.facing * step
			if not world.board.in_bounds(target) or world.board.is_blocking(target):
				break
			if world.is_enemy_in(target, player_id):
				world.action_bomb(player_id)
				return Vector2i.ZERO
	if _should_use_line_bomb(world, player, danger):
		world.action_special(player_id)
		return Vector2i.ZERO
	if _bomb_is_useful(world, player, here) and _has_escape(world, player, here, danger):
		world.action_bomb(player_id)
		return Vector2i.ZERO
	var endgame := not _has_boxes(world)
	var pickup := _search(world, player, here, func(c: Vector2i) -> bool: return _is_good_extra(world, c),
		true, danger, MAX_PICKUP_DISTANCE, true)
	if pickup[0] != Vector2i.ZERO:
		return pickup[0]
	if player.can_place_bomb():
		var hunt := _search(world, player, here, func(c: Vector2i) -> bool:
			return _bomb_is_useful(world, player, c, endgame) and _has_escape(world, player, c, danger),
			true, danger, 1000, true)
		if hunt[0] != Vector2i.ZERO:
			return hunt[0]
	var approach := _search(world, player, here, func(c: Vector2i) -> bool:
		for dir in DIRECTIONS:
			if world.is_enemy_in(c + dir, player_id):
				return true
		return false, true, danger, 1000, true)
	if approach[0] != Vector2i.ZERO:
		return approach[0]
	return _center_dir(world, player, here)


func _decay_tabu(dt_ms: int) -> void:
	if _tabu_cells.is_empty():
		return
	var expired: Array[Vector2i] = []
	for c: Vector2i in _tabu_cells:
		var rem: int = int(_tabu_cells[c]) - dt_ms
		if rem <= 0:
			expired.append(c)
		else:
			_tabu_cells[c] = rem
	for c in expired:
		_tabu_cells.erase(c)


func _track_loop_state(world: SimWorld, player: SimPlayer, dt_ms: int) -> void:
	if player.cell != _last_cell:
		if _last_cell != Vector2i(-1, -1) and player.cell == _prev_cell and not danger_cells(world).has(player.cell):
			_ping_pong_count += 1
			if _ping_pong_count >= 3:
				_tabu_cells[_last_cell] = 1800
				_dir_offset = (_dir_offset + 1) % DIRECTIONS.size()
				_ping_pong_count = 0
		else:
			_ping_pong_count = 0
		_prev_cell = _last_cell
		_last_cell = player.cell
		_stuck_ms = 0
	else:
		_stuck_ms += dt_ms
		if _stuck_ms >= 2000:
			_dir_offset = (_dir_offset + 1) % DIRECTIONS.size()
			_stuck_ms = 0


func _center_dir(world: SimWorld, player: SimPlayer, here: Vector2i) -> Vector2i:
	if world.board.get_tile(here) == SimTile.Type.ICE or world.ice_age_mode:
		return Vector2i.ZERO
	var delta := here * int(SimConstants.CELL_SIZE) - player.pos
	if abs(delta.x) > CENTER_TOLERANCE and abs(delta.x) >= abs(delta.y):
		return Vector2i(signi(delta.x), 0)
	if abs(delta.y) > CENTER_TOLERANCE:
		return Vector2i(0, signi(delta.y))
	return Vector2i.ZERO


# Zeit in ms bis zur Detonation je gefährdeter Zelle (kleinster Wert). Laufende Explosionen zählen als 0.
# Liegt eine Bombe im Wirkungsbereich einer früheren, detoniert sie nach BOMB_CHAIN_DELAY_MS (Kettenreaktion).
func danger_cells(world: SimWorld) -> Dictionary:
	var danger: Dictionary = {}
	for explosion in world.explosions:
		for cell in explosion.cells:
			danger[cell] = 0
	var fuses: Array = []
	for bomb in world.bombs:
		if not bomb.flying:
			fuses.append([bomb.cell, bomb.power, maxi(bomb.timer_ms, 0), bomb.pierce])
	for pass_index in fuses.size():
		var changed := false
		for source in fuses:
			for cell in blast_cells(world, source[0], source[1], source[3]):
				for other in fuses:
					if other[0] == cell and other[2] > source[2] + SimConstants.BOMB_CHAIN_DELAY_MS:
						other[2] = source[2] + SimConstants.BOMB_CHAIN_DELAY_MS
						changed = true
		if not changed:
			break
	for source in fuses:
		_merge_blast(world, danger, source[0], source[1], source[2], source[3])
	return danger


static func _merge_blast(world: SimWorld, danger: Dictionary, origin: Vector2i, power: int,
		fuse_ms: int, pierce := false) -> void:
	for cell in blast_cells(world, origin, power, pierce):
		danger[cell] = mini(danger.get(cell, fuse_ms), fuse_ms)


# Zellen, die eine Bombe mit gegebener Stärke trifft (Ursprung eingeschlossen); Pierce durchdringt Boxen.
# Extras zählen konservativ nicht als Hindernis: Wer das Extra aufsammelt, steht danach in der Flamme.
static func blast_cells(world: SimWorld, origin: Vector2i, power: int, pierce := false) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [origin]
	for dir in DIRECTIONS:
		for step in range(1, power + 1):
			var cell := origin + dir * step
			if not world.board.in_bounds(cell):
				break
			if world.board.is_blocking(cell):
				if pierce and SimTile.is_destructible(world.board.get_tile(cell)):
					cells.append(cell)
					continue
				break
			cells.append(cell)
	return cells


func _walkable(world: SimWorld, cell: Vector2i, own_cell: Vector2i) -> bool:
	if not world.board.in_bounds(cell) or world.board.is_blocking(cell):
		return false
	var tile := world.board.get_tile(cell)
	if SimTile.is_hole(tile) or tile == SimTile.Type.TRAP:
		return false
	if world.extras.has(cell) and not _is_good_extra(world, cell):
		return false
	if cell != own_cell:
		if world.is_other_player_in(cell, player_id):
			return false
		var bomb := world.bomb_at(cell)
		if bomb != null:
			var player: SimPlayer = world.players.get(player_id)
			if player != null and player.can_kick:
				var kick_dir := cell - own_cell
				if kick_dir.length_squared() == 1:
					var behind := cell + kick_dir
					if world.board.in_bounds(behind) and not world.board.is_blocking(behind) and world.bomb_at(behind) == null:
						return true
			return false
	return true


# Ermittelt das Ziel beim Schlittern über Eis in Richtung dir.
static func slide_destination(world: SimWorld, start: Vector2i, dir: Vector2i) -> Vector2i:
	var curr := start
	while world.board.in_bounds(curr) and world.board.get_tile(curr) == SimTile.Type.ICE:
		var next := curr + dir
		if not world.board.in_bounds(next) or world.board.is_blocking(next) or world.bomb_at(next) != null:
			break
		curr = next
		if world.board.get_tile(curr) != SimTile.Type.ICE:
			break
	return curr


# Breitensuche vom Start zum nächsten Ziel. Rückgabe: [erste Richtung, Weglänge]; Weglänge -1, wenn nichts erreichbar ist.
# strict: Gefahrenzellen sind tabu. Sonst darf eine Gefahrenzelle betreten werden, wenn man sie rechtzeitig wieder verlässt.
func _search(world: SimWorld, player: SimPlayer, start: Vector2i, is_goal: Callable,
		strict: bool, danger: Dictionary, max_distance := 1000, use_tabu := false) -> Array:
	var cell_ms := int(SimConstants.CELL_SIZE * 1000.0 / player.speed())
	var first: Dictionary = {start: Vector2i.ZERO}
	var distance: Dictionary = {start: 0}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if cell != start and is_goal.call(cell):
			return [first[cell], distance[cell]]
		if distance[cell] >= max_distance:
			continue
		for d_idx in range(DIRECTIONS.size()):
			var dir := DIRECTIONS[(d_idx + _dir_offset) % DIRECTIONS.size()]
			var next := cell + dir
			if use_tabu and _tabu_cells.has(next):
				continue
			if not _walkable(world, next, player.cell):
				continue
			var dest := next
			if world.board.get_tile(next) == SimTile.Type.ICE:
				var curr := next
				var slide_steps := 0
				while world.board.in_bounds(curr):
					var ct := world.board.get_tile(curr)
					if SimTile.is_hole(ct) or ct == SimTile.Type.TRAP:
						break
					slide_steps += 1
					var cand_steps: int = distance[cell] + slide_steps
					if not first.has(curr) and not (danger.has(curr) and (strict or (cand_steps + 1) * cell_ms / 2 + SAFETY_MS >= danger[curr])):
						first[curr] = dir if cell == start else first[cell]
						distance[curr] = cand_steps
						queue.append(curr)
					if ct != SimTile.Type.ICE:
						break
					var ahead := curr + dir
					if not world.board.in_bounds(ahead) or world.board.is_blocking(ahead) or world.bomb_at(ahead) != null:
						break
					curr = ahead
				continue
			if first.has(dest):
				continue
			var steps: int = distance[cell] + 1
			if danger.has(dest) and (strict or (steps + 1) * cell_ms / 2 + SAFETY_MS >= danger[dest]):
				continue
			first[dest] = dir if cell == start else first[cell]
			distance[dest] = steps
			queue.append(dest)
			if SimTile.is_portal(world.board.get_tile(dest)):
				var partner := world.board.find_portal_partner(dest)
				if world.board.in_bounds(partner) and not first.has(partner) and _walkable(world, partner, player.cell):
					if not (danger.has(partner) and (strict or (steps + 2) * cell_ms / 2 + SAFETY_MS >= danger[partner])):
						first[partner] = first[dest]
						distance[partner] = steps + 1
						queue.append(partner)
	return [Vector2i.ZERO, -1]


func _is_good_extra(world: SimWorld, cell: Vector2i) -> bool:
	if not world.extras.has(cell):
		return false
	var type: int = world.extras[cell]
	return type not in SimExtra.ALL_DISEASES


func _effective_power(player: SimPlayer) -> int:
	return 1 if player.disease == SimExtra.Type.WEAK_FLAME else player.power


# Eine Bombe lohnt sich, wenn ihre Flammen eine Box oder einen lebenden Gegner erreichen,
# oder einen nahen Gegner im Kreuzfeuer/Engpass einschnüren (im Endgame ohne Boxen aggressiver).
func _bomb_is_useful(world: SimWorld, player: SimPlayer, cell: Vector2i, endgame := false) -> bool:
	if not player.can_place_bomb() or world.bomb_at(cell) != null:
		return false
	var eff_power := _effective_power(player)
	for dir in DIRECTIONS:
		for step in range(1, eff_power + 1):
			var target := cell + dir * step
			if not world.board.in_bounds(target):
				break
			if world.board.is_blocking(target):
				if SimTile.is_destructible(world.board.get_tile(target)):
					return true
				if not player.can_pierce:
					break
			if world.is_enemy_in(target, player_id):
				return true
	# Trap- & Kreuzfeuer-Heuristik gegen bewegliche Gegner
	var new_blast := blast_cells(world, cell, eff_power, player.can_pierce)
	var blast_set: Dictionary = {}
	for bc in new_blast:
		blast_set[bc] = true
	var max_range := eff_power + (3 if endgame else 2)
	for pid in world.players:
		if pid == player_id:
			continue
		var enemy: SimPlayer = world.players[pid]
		if not enemy.alive:
			continue
		if player.team > 0 and enemy.team == player.team:
			continue
		var manhattan := absi(enemy.cell.x - cell.x) + absi(enemy.cell.y - cell.y)
		if manhattan > max_range:
			continue
		var safe_exits := 0
		var cuts_off := false
		for d in DIRECTIONS:
			var adj := enemy.cell + d
			if blast_set.has(adj):
				cuts_off = true
			elif _walkable(world, adj, enemy.cell) and not blast_set.has(adj) and world.bomb_at(adj) == null:
				safe_exits += 1
		if cuts_off and (safe_exits <= 1 or (player.active_bombs >= 1 and manhattan <= eff_power + 2)):
			return true
		if player.max_bombs >= 2 and manhattan <= eff_power + 1:
			return true
		if endgame and manhattan <= eff_power + 2 and (cuts_off or player.active_bombs >= 1):
			return true
	return false


func _has_boxes(world: SimWorld) -> bool:
	for y in world.board.height:
		for x in world.board.width:
			if world.board.get_tile(Vector2i(x, y)) == SimTile.Type.BOX:
				return true
	return false


func _enemy_nearby(world: SimWorld, player: SimPlayer, cell: Vector2i, max_dist: int) -> bool:
	for pid in world.players:
		if pid == player_id:
			continue
		var enemy: SimPlayer = world.players[pid]
		if not enemy.alive:
			continue
		if player.team > 0 and enemy.team == player.team:
			continue
		if absi(enemy.cell.x - cell.x) + absi(enemy.cell.y - cell.y) <= max_dist:
			return true
	return false


func _offensive_kick_dir(world: SimWorld, player: SimPlayer, here: Vector2i, danger: Dictionary) -> Vector2i:
	for dir in DIRECTIONS:
		var bcell := here + dir
		if not world.board.in_bounds(bcell):
			continue
		var bomb := world.bomb_at(bcell)
		if bomb == null or bomb.flying:
			continue
		if danger.has(bcell) and int(danger[bcell]) < 500:
			continue
		var behind := bcell + dir
		if not world.board.in_bounds(behind) or world.board.is_blocking(behind) or world.bomb_at(behind) != null:
			continue
		var cursor := behind
		var perp := Vector2i(-dir.y, dir.x)
		while world.board.in_bounds(cursor) and not world.board.is_blocking(cursor) and world.bomb_at(cursor) == null:
			if world.is_enemy_in(cursor, player_id) \
					or world.is_enemy_in(cursor + perp, player_id) \
					or world.is_enemy_in(cursor - perp, player_id):
				return dir
			cursor += dir
	return Vector2i.ZERO


func _should_detonate_remote(world: SimWorld, player: SimPlayer) -> bool:
	var has_remote := false
	for b in world.bombs:
		if b.owner_id == player_id and b.remote and not b.flying:
			has_remote = true
			break
	if not has_remote:
		return false
	var danger := danger_cells(world)
	if danger.has(player.cell):
		return false
	for b in world.bombs:
		if b.owner_id != player_id or not b.remote or b.flying:
			continue
		for cell in blast_cells(world, b.cell, b.power, b.pierce):
			if world.is_enemy_in(cell, player_id):
				return true
			if world.board.in_bounds(cell) and SimTile.is_destructible(world.board.get_tile(cell)):
				return true
	# Fallback: wenn alle Bomben-Slots belegt sind, Platz freimachen
	return not player.can_place_bomb()


# Gibt es nach dem Legen einer Bombe auf `cell` rechtzeitig eine sichere Zelle?
# Der Weg darf durch die neue Flammenzone führen, solange er sie vor der Detonation verlässt.
func _has_escape(world: SimWorld, player: SimPlayer, cell: Vector2i, danger: Dictionary) -> bool:
	var combined := danger.duplicate()
	var fuse_ms := _bomb_fuse_ms(world, player)
	_merge_blast(world, combined, cell, _effective_power(player), fuse_ms, player.can_pierce)
	var result := _search(world, player, cell, func(c: Vector2i) -> bool: return not combined.has(c),
		false, combined)
	return result[1] > 0


func _bomb_fuse_ms(world: SimWorld, player: SimPlayer) -> int:
	var fuse_ms := maxi(1000, int(roundi(world.bomb_countdown_ms * 0.6))) if world.hyper_mode else world.bomb_countdown_ms
	return mini(fuse_ms, SimConstants.SHORT_FUSE_MS) if player.disease == SimExtra.Type.SHORT_FUSE else fuse_ms


func _should_use_line_bomb(world: SimWorld, player: SimPlayer, danger: Dictionary) -> bool:
	if not player.can_line_bomb or player.facing == Vector2i.ZERO \
			or player.disease == SimExtra.Type.REVERSE \
			or not world.bombs.is_empty() or not world.explosions.is_empty():
		return false
	var bomb_cells := _line_bomb_cells(world, player)
	if bomb_cells.size() < 2:
		return false
	var useful := false
	for cell in bomb_cells:
		if _bomb_is_useful(world, player, cell):
			useful = true
			break
	if not useful:
		return false

	var combined := danger.duplicate()
	var blocked := {}
	var fuse_ms := _bomb_fuse_ms(world, player)
	for cell in bomb_cells:
		blocked[cell] = true
		_merge_blast(world, combined, cell, _effective_power(player), fuse_ms, player.can_pierce)
	return _has_line_bomb_escape(world, player, combined, blocked)


func _line_bomb_cells(world: SimWorld, player: SimPlayer) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var cursor := player.cell
	for _slot in range(player.max_bombs - player.active_bombs):
		if not world.board.in_bounds(cursor) or world.board.is_blocking(cursor) \
				or SimTile.is_hole(world.board.get_tile(cursor)) or world.is_other_player_in(cursor, player_id):
			break
		cells.append(cursor)
		cursor += player.facing
	return cells


func _has_line_bomb_escape(world: SimWorld, player: SimPlayer, danger: Dictionary,
		blocked: Dictionary) -> bool:
	var cell_ms := int(SimConstants.CELL_SIZE * 1000.0 / player.speed())
	var cell := player.cell
	for distance in range(1, world.board.width + world.board.height):
		cell -= player.facing
		if blocked.has(cell) or not _walkable(world, cell, player.cell) \
				or world.board.get_tile(cell) == SimTile.Type.ICE:
			return false
		if not danger.has(cell):
			return true
		if (distance + 1) * cell_ms / 2 + SAFETY_MS >= danger[cell]:
			return false
	return false
