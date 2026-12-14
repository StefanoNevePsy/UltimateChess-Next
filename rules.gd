extends RefCounted

# a1=0 .. h8=63. Positive pieces are white. UCI is used internally, SAN for display.
const START := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const FILES := "abcdefgh"
const TYPES := ".PNBRQK"
const RIGHTS := "KQkq"
const DIRS := [1,-1,8,-8,9,-9,7,-7]
const JUMPS := [6,-6,10,-10,15,-15,17,-17]
const MASK := {4:12, 60:3, 0:13, 7:14, 56:7, 63:11}
const FULL := [0,1,2,3,4,5,6,7]
const STRAIGHT := [0,1,2,3]
const DIAGONAL := [4,5,6,7]

var board := PackedInt32Array()
var white := true
var ep := -1
var halfmove := 0
var fullmove := 1
var _castle := 0
var _wk := 4
var _bk := 60
var _undo := []
var _keys := []
var _rays := []
var _knights := []
var _names := PackedStringArray()

static func sq(index: int) -> String:
	return FILES[index & 7] + str(1 + (index >> 3))

static func idx(square: String) -> int:
	if square.length() < 2:
		return -1
	var f := square.unicode_at(0) - 97
	var r := square.unicode_at(1) - 49
	return (r << 3) + f if f >= 0 and f <= 7 and r >= 0 and r <= 7 else -1

func _init(position: String = "") -> void:
	board.resize(64)
	for i in 64:
		_names.append(sq(i))
		var rays := []
		for step: int in DIRS:
			var ray := PackedInt32Array()
			var j := i + step
			while j >= 0 and j < 64 and absi((j & 7) - ((j-step) & 7)) <= 1:
				ray.append(j)
				j += step
			rays.append(ray)
		_rays.append(rays)
		var jumps := PackedInt32Array()
		for step: int in JUMPS:
			var j := i + step
			if j >= 0 and j < 64 and absi((j & 7) - (i & 7)) <= 2:
				jumps.append(j)
		_knights.append(jumps)
	var fields := (START if position.is_empty() else position).split(" ", false)
	var at := 56
	for c: String in fields[0]:
		if c == "/":
			at -= 16
		elif c.is_valid_int():
			at += int(c)
		else:
			board[at] = TYPES.find(c.to_upper()) * (1 if c == c.to_upper() else -1)
			if c == "K":
				_wk = at
			if c == "k":
				_bk = at
			at += 1
	white = fields[1] == "w"
	for n in 4:
		if RIGHTS[n] in fields[2]:
			_castle |= 1 << n
	ep = idx(fields[3])
	halfmove = int(fields[4]) if fields.size() > 4 else 0
	fullmove = int(fields[5]) if fields.size() > 5 else 1
	_keys.append(_key())

func _letter(p: int) -> String:
	return TYPES[p] if p > 0 else TYPES[-p].to_lower()

func piece(square: String) -> String:
	var i := idx(square)
	return _letter(board[i]) if i >= 0 and board[i] != 0 else ""

func fen() -> String:
	var rows := PackedStringArray()
	for rank in range(7, -1, -1):
		var row := ""
		var blank := 0
		for file in 8:
			var p := board[rank * 8 + file]
			if p == 0:
				blank += 1
				continue
			if blank:
				row += str(blank)
				blank = 0
			row += _letter(p)
		if blank:
			row += str(blank)
		rows.append(row)
	var flags := ""
	for n in 4:
		if _castle & (1 << n):
			flags += RIGHTS[n]
	return "%s %s %s %s %d %d" % ["/".join(rows), "w" if white else "b", flags if flags else "-", _names[ep] if ep >= 0 else "-", halfmove, fullmove]

func in_check() -> bool:
	return _attacked(_wk if white else _bk, -1 if white else 1)

func _attacked(i: int, by: int) -> bool:
	for j: int in _knights[i]:
		if board[j] == by * 2:
			return true
	var rays: Array = _rays[i]
	for d in 8:
		for j: int in rays[d]:
			var p := board[j] * by
			if not p:
				continue
			if p == 5 or p == (4 if d < 4 else 3):
				return true
			if j - i == DIRS[d]:
				if p == 6 or (p == 1 and d >= 4 and (i-j)*by > 0):
					return true
			break
	return false

# Probe only changed squares, without changing history or building FEN on each candidate.
func _safe(a: int, b: int) -> bool:
	var p := board[a]
	var target := board[b]
	var skip := b == ep and absi(p) == 1
	if skip:
		board[(a & 56) | (b & 7)] = 0
	board[a] = 0
	board[b] = p
	var k := b if absi(p) == 6 else (_wk if white else _bk)
	var ok := not _attacked(k, -1 if white else 1)
	board[a] = p
	board[b] = target
	if skip:
		board[(a & 56) | (b & 7)] = -p
	return ok

func _pawn(out: Array[String], a: int, b: int) -> void:
	if not _safe(a,b):
		return
	var u := _names[a] + _names[b]
	if b < 8 or b >= 56:
		for suffix in ["q","r","b","n"]:
			out.append(u + suffix)
	else:
		out.append(u)

func legal() -> Array[String]:
	var out: Array[String] = []
	var side := 1 if white else -1
	var step := 8 * side
	for a in 64:
		var p := board[a] * side
		if p <= 0:
			continue
		if p == 1:
			var one := a + step
			if board[one] == 0:
				_pawn(out,a,one)
				if (a >> 3) == (1 if white else 6) and board[one+step] == 0:
					_pawn(out,a,one+step)
			for b: int in [one-1,one+1]:
				if absi((a&7)-(b&7)) == 1 and (board[b]*side < 0 or b == ep):
					_pawn(out,a,b)
		elif p == 2:
			for b: int in _knights[a]:
				if board[b]*side <= 0 and _safe(a,b):
					out.append(_names[a] + _names[b])
		else:
			var directions := DIAGONAL if p == 3 else (STRAIGHT if p == 4 else FULL)
			for d: int in directions:
				for b: int in _rays[a][d]:
					if board[b]*side <= 0 and _safe(a,b):
						out.append(_names[a] + _names[b])
					if board[b] != 0 or p == 6:
						break
			if p == 6 and a == (4 if white else 60):
				var flags := (_castle if white else _castle >> 2) & 3
				if not flags or in_check():
					continue
				for sign_dir: int in [1,-1]:
					var right := sign_dir == 1
					if not (flags & (1 if right else 2)):
						continue
					if board[a + (3 if right else -4)] != 4*side or (not right and board[a-3]):
						continue
					var end := a + 2*sign_dir
					if not board[a+sign_dir] and not board[end] and _safe(a,a+sign_dir) and _safe(a,end):
						out.append(_names[a] + _names[end])
	return out

# For repetition, an EP target only counts when a legal capture exists.
func _key() -> PackedByteArray:
	var effective := -1
	if ep >= 0:
		var rear := ep + (-8 if white else 8)
		for a: int in [rear-1,rear+1]:
			if absi((a&7)-(ep&7)) == 1 and board[a] == (1 if white else -1) and _safe(a,ep):
				effective = ep
				break
	var data := board.to_byte_array()
	data.append(_castle + (16 if white else 0))
	data.append(effective + 1)
	return data

# Call on the pre-move position with a legal move.
func captured_square(uci:String) -> String:
	var dst := uci.substr(2,2)
	var b := idx(dst)
	if board[b] != 0: return dst
	if ep == b and absi(board[idx(uci)]) == 1: return dst[0]+uci[1]
	return ""

# Check legal replies, not just attack rays: a pinned defender cannot always take.
func risks_from(src:String, moves:Array) -> Dictionary:
	var risks := {}
	for move in moves:
		if not move.begins_with(src): continue
		var dst:String = move.substr(2,2)
		if risks.has(dst): continue
		push(move)
		var vulnerable := false
		for reply in legal():
			if captured_square(reply)==dst:
				vulnerable=true
				break
		pop()
		risks[dst]=vulnerable
	return risks

func push(uci: String) -> void:
	var a := idx(uci)
	var b := idx(uci.substr(2))
	var p := board[a]
	var target := board[b]
	_undo.append([board.duplicate(),_wk,_bk,ep,_castle,halfmove,fullmove])
	halfmove = 0 if absi(p) == 1 or target else halfmove + 1
	if not white:
		fullmove += 1
	_castle &= MASK.get(a,15) & MASK.get(b,15)
	board[a] = 0
	board[b] = p
	if absi(p) == 6:
		if white:
			_wk = b
		else:
			_bk = b
		if absi(a-b) == 2:
			var rook := a + (3 if b > a else -4)
			board[(a+b) >> 1] = board[rook]
			board[rook] = 0
	elif absi(p) == 1:
		if b == ep:
			board[b - p*8] = 0
		if uci.length() == 5:
			board[b] = TYPES.find(uci[4].to_upper()) * p
	ep = (a+b) >> 1 if absi(p) == 1 and absi(a-b) == 16 else -1
	white = not white
	_keys.append(_key())

func pop() -> void:
	if _undo.is_empty():
		return
	var state: Array = _undo.pop_back()
	board = state[0]
	_wk = state[1]
	_bk = state[2]
	ep = state[3]
	_castle = state[4]
	halfmove = state[5]
	fullmove = state[6]
	white = not white
	_keys.pop_back()

func play(uci: String) -> String:
	var moves := legal()
	if uci not in moves:
		return ""
	var a := idx(uci)
	var b := idx(uci.substr(2))
	var p := board[a]
	var kind := absi(p)
	var san := ""
	if kind == 6 and absi(a-b) == 2:
		san = "O-O" if b > a else "O-O-O"
	else:
		var capture := board[b] != 0 or (kind == 1 and b == ep)
		if kind == 1:
			if capture:
				san += uci[0]
		else:
			san += TYPES[kind]
			var ambiguous := false
			var same_file := false
			var same_rank := false
			for alt in moves:
				if alt != uci and alt.substr(2,2) == _names[b] and board[idx(alt)] == p:
					ambiguous = true
					same_file = same_file or alt[0] == uci[0]
					same_rank = same_rank or alt[1] == uci[1]
			if ambiguous:
				if not same_file or same_rank:
					san += uci[0]
				if same_file:
					san += uci[1]
		if capture:
			san += "x"
		san += _names[b]
		if uci.length() == 5:
			san += "=" + uci[4].to_upper()
	push(uci)
	if in_check():
		san += "#" if legal().is_empty() else "+"
	return san

func result(moves = null) -> String:
	if moves == null:
		moves = legal()
	if moves.is_empty():
		if not in_check():
			return "1/2-1/2"
		return "0-1" if white else "1-0"
	if halfmove >= 100 or (_keys.size() >= 9 and _keys.count(_keys.back()) >= 3):
		return "1/2-1/2"
	var bishops := 0
	var knights := 0
	for i in 64:
		match absi(board[i]):
			1,4,5:
				return ""
			2:
				knights += 1
			3:
				bishops |= 1 << ((i ^ (i >> 3)) & 1)
	if (knights == 0 and bishops != 3) or (knights == 1 and bishops == 0):
		return "1/2-1/2"
	return ""
