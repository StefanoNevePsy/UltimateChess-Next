extends RefCounted

# Per-search state lives on this object. Use one instance per worker thread.
const Rules = preload("res://rules.gd")
const PRICE := [0, 100, 320, 335, 505, 930, 20000]
const MATE := 100000
const BUDGET_MS := [90, 260, 640, 1300]
const DEPTH := [1, 2, 4, 6]
const TACTICAL_PLIES := [0, 0, 1, 3]

var _game: Rules
var _deadline: int
var _expired: bool
var _skill: int
var _killers: Dictionary
var _rng := RandomNumberGenerator.new()
var completed_depth: int


func choose(fen: String, level: int) -> String:
	_skill = clampi(level, 0, 3)
	_deadline = Time.get_ticks_msec() + BUDGET_MS[_skill]
	_expired = false
	_killers = {}
	completed_depth = 0
	_game = Rules.new(fen)
	var moves := _game.legal()
	if moves.is_empty():
		return ""
	if moves.size() == 1:
		return moves[0]
	# Don't let the enumeration order decide tied moves in casual play.
	if _skill <= 1:
		for i in range(moves.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp: String = moves[i]
			moves[i] = moves[j]
			moves[j] = tmp
	_order(moves, 0)
	var best: String = moves[0]
	for depth in range(1, DEPTH[_skill] + 1):
		var alpha := -MATE
		var candidate := best
		for move in moves:
			if Time.get_ticks_msec() >= _deadline:
				return best
			_game.push(move)
			var score := -_search(depth - 1, -MATE, -alpha, 1)
			_game.pop()
			if _expired:
				return best
			if score == MATE - 1:
				return move
			if _skill == 0:
				score += _rng.randi_range(-130, 130)
			if score > alpha:
				alpha = score
				candidate = move
				if depth == 1:
					best = move
		# Never replace a completed iteration with a partial, biased one.
		completed_depth = depth
		best = candidate
		if alpha >= MATE - 30:
			break
		moves.erase(best)
		moves.push_front(best)
	return best


func _search(depth: int, alpha: int, beta: int, ply: int) -> int:
	if Time.get_ticks_msec() >= _deadline:
		_expired = true
		return 0
	var moves := _game.legal()
	if moves.is_empty():
		return -MATE + ply if _game.in_check() else 0
	if _game.result(moves) != "":
		return 0

	var tactical := false
	if depth <= 0:
		var score := _evaluate()
		if depth <= -TACTICAL_PLIES[_skill]:
			return score
		# Continue exchanges so a defended piece does not look free.
		# In check, search all evasions instead of standing pat.
		tactical = not _game.in_check()
		if tactical:
			if score >= beta:
				return score
			alpha = maxi(alpha, score)
	_order(moves, ply, tactical)
	for move in moves:
		_game.push(move)
		var value := -_search(depth - 1, -beta, -alpha, ply + 1)
		_game.pop()
		if _expired:
			return 0
		if value >= beta:
			if not tactical:
				_killers[ply] = move
			return value
		alpha = maxi(alpha, value)
	return alpha


func _order(moves: Array, ply: int, captures_only := false) -> void:
	# Stable insertion sort, calculating each capture priority just once.
	var scores := PackedInt32Array()
	scores.resize(moves.size())
	var count := 0
	var killer: String = _killers.get(ply, "")
	for move: String in moves:
		var src := Rules.idx(move.left(2))
		var dst := Rules.idx(move.substr(2, 2))
		var piece := absi(_game.board[src])
		var victim := absi(_game.board[dst])
		if piece == 1 and dst == _game.ep:
			victim = 1
		var priority := 0
		if victim:
			priority = PRICE[victim] * 16 - piece
		if move.length() == 5:
			priority += 16000 if move[4] == "q" else 900
		if not priority:
			if captures_only:
				continue
			if move == killer:
				priority = 500
		var j := count
		while j > 0 and scores[j - 1] < priority:
			moves[j] = moves[j - 1]
			scores[j] = scores[j - 1]
			j -= 1
		moves[j] = move
		scores[j] = priority
		count += 1
	moves.resize(count)


func _evaluate() -> int:
	var board := _game.board
	var total := 0
	var material := 0
	var king_centre := 0
	var shelter := 0
	var light_bishops := 0
	var dark_bishops := 0
	for i in 64:
		var p := board[i]
		if p == 0:
			continue
		var signum := 1 if p > 0 else -1
		var piece := absi(p)
		var file := i & 7
		var rank := i >> 3 if p > 0 else 7 - (i >> 3)
		var centre := 7 - absi(2 * file - 7) - absi(2 * rank - 7)
		var value: int = PRICE[piece]
		if piece > 1 and piece < 6:
			material += value
		match piece:
			1:
				value += rank * rank * 2 + centre * 3
			2:
				value += centre * 7
			3:
				value += centre * 3
				if p > 0:
					light_bishops += 1
				else:
					dark_bishops += 1
			4:
				if rank == 6:
					value += 25
			5:
				value += centre
			6:
				king_centre += signum * centre * 6
				shelter += signum * (35 if rank == 0 and file in [2, 6] else -rank * 10)
		total += signum * value
	total += king_centre if material < 2200 else shelter
	if light_bishops >= 2:
		total += 28
	if dark_bishops >= 2:
		total -= 28
	return total if _game.white else -total
