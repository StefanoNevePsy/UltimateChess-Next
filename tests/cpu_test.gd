extends SceneTree

const CPU = preload("res://cpu.gd")
const Rules = preload("res://rules.gd")
const START := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const MATE_IN_ONE := "7k/8/5KQ1/8/8/8/8/8 w - - 0 1"
const STALEMATE := "7k/5K2/6Q1/8/8/8/8/8 b - - 0 1"

func _init() -> void:
	var cpu := CPU.new()
	for level in 4:
		var before := Time.get_ticks_msec()
		var move := cpu.choose(START, level)
		var elapsed := Time.get_ticks_msec() - before
		print("CPU level ", level, ": ", move, " depth ", cpu.completed_depth, " elapsed ", elapsed, "ms")
		if not move in Rules.new(START).legal() or elapsed > 1400:
			quit(1)
			return
		var game := Rules.new(MATE_IN_ONE)
		var mate := cpu.choose(MATE_IN_ONE, level)
		if not mate in game.legal() or not game.play(mate).ends_with("#"):
			printerr("Missed mate: ", mate)
			quit(1)
			return
	if cpu.choose(STALEMATE, 3) != "":
		quit(1)
		return
	print("CPU passed.")
	quit(0)
