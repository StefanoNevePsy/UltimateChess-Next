extends SceneTree
const Board=preload("res://board.gd")
const Rules=preload("res://rules.gd")

func _initialize():
	call_deferred("run")

func run():
	var board=Board.new()
	root.add_child(board)
	board.size=Vector2(510,510)
	for world in Board.SCENES:
		for scene in Board.SCENES[world]:
			for flat in [false,true]:
				board.flat=flat
				board.setup(world,scene,"native",not flat)
				assert(board._vista.get_width()>500)
				for piece in board._art.values():
					assert(piece.get_width()%8==0)
				for flip in [false,true]:
					board.position_fen(Rules.START,flip)
					for i in 64:
						var sq=Rules.sq(i)
						assert(board.square_at(board._center(sq))==sq)
					await process_frame
	print("PASS: animated sets, landscapes and square mapping")
	quit()
