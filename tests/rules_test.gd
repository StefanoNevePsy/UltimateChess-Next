extends SceneTree

const Rules = preload("res://rules.gd")

func perft(g, depth: int) -> int:
	var moves: Array = g.legal()
	if depth == 1:
		return moves.size()
	var total := 0
	for m in moves:
		g.push(m)
		total += perft(g,depth-1)
		g.pop()
	return total

func _init() -> void:
	var g := Rules.new()
	for row in [
		[Rules.START, 4, 197281],
		["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",3,97862],
		["8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",4,43238],
		["r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",3,9467],
		["rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",3,62379],
	]:
		g = Rules.new(row[0])
		var actual := perft(g, row[1])
		print("perft: ",actual," expected ",row[2])
		assert(actual == row[2])
		assert(g.fen() == row[0])
	g = Rules.new()
	assert(g.play("e2e5") == "")
	assert(g.play("f2f3") == "f3")
	g.play("e7e5")
	g.play("g2g4")
	assert(g.play("d8h4") == "Qh4#")
	assert(g.result() == "0-1")
	for i in 4:
		g.pop()
	assert(g.fen() == Rules.START)
	for i in 2:
		for uci in ["g1f3","g8f6","f3g1","f6g8"]:
			g.push(uci)
	assert(g.result() == "1/2-1/2")
	g.pop()
	assert(g.result() == "")
	g = Rules.new("4k3/P7/8/8/8/8/8/4K3 w - - 0 1")
	assert(g.play("a7a8r") == "a8=R+")
	g.pop()
	assert(g.play("a7a8n") == "a8=N")
	assert(g.result() == "1/2-1/2")
	g = Rules.new("k7/8/8/3pP3/8/8/8/4K3 w - d6 0 12")
	assert(g.play("e5d6") == "exd6")
	assert(g.piece("d5") == "")
	g = Rules.new("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1")
	assert(g.play("e1c1") == "O-O-O")
	assert(g.piece("d1") == "R")
	g.pop()
	assert(g.play("e1g1") == "O-O")
	assert(g.piece("f1") == "R")
	g = Rules.new("4k3/8/8/8/8/8/8/1N2KN2 w - - 99 1")
	assert(g.play("b1d2") == "Nbd2")
	assert(g.result() == "1/2-1/2")
	g = Rules.new("k7/8/1QK5/8/8/8/8/8 b - - 0 1")
	assert(g.result() == "1/2-1/2")
	print("Rules tests passed")
	quit()
