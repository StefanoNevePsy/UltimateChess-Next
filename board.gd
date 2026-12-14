extends Control

signal attempted(from: String, to: String)

const Rules = preload("res://rules.gd")
const FILES := "abcdefgh"
const SCENES = {
	"modern":{"slate":"Luce naturale","studio":"Studio"},
	"fantasy":{"chapel":"Cattedrale","eclipse":"Eclissi"},
	"antique":{"library":"Biblioteca","orloj":"Orologeria"},
	"sketch":{"ink":"Inchiostro","sakura":"Acquerello"},
	"forest":{"glade":"Radura","maple":"Acero"},
	"cyberpunk":{"rain":"Pioggia","wave":"Synthwave"},
	"top":{"top":"Dema","trench":"Trench"},
	"lotr":{"lotr":"Luna","forge":"Mordor"},
	"roman":{"forum":"Foro","palatine":"Palatino"}
}

const PANORAMAS=["glade","maple","rain","wave","chapel","eclipse","library","orloj","ink","sakura","slate","studio"]
const ATLASES=["horizons","vaults","studios"]
const HANDMADE=["fantasy","sketch","antique"]

static func vista(scene:String) -> Texture2D:
	var i=PANORAMAS.find(scene)
	if i<0: return load("res://scenes/%s.webp" % scene)
	var view=AtlasTexture.new()
	view.atlas=load("res://scenes/"+ATLASES[i/4]+".webp")
	i%=4
	var cell=view.atlas.get_size()*.5
	view.region=Rect2(Vector2(i%2,i/2)*cell,cell).grow(-2)
	view.filter_clip=true
	return view

static func animated_set(theme_id:String,depth:bool) -> bool:
	return theme_id in SCENES and theme_id!="modern" and (depth or theme_id not in HANDMADE)

static func art_path(theme_id:String,depth:=true) -> String:
	if not animated_set(theme_id,depth): return "res://pieces/"+theme_id+"/"
	return "res://sprites/" if theme_id=="top" else "res://sprites/"+theme_id+"/"

const PAIRS := {
	"slate":["edf4f6db","587187df"],"studio":["efdec8e3","4c443fda"],
	"chapel":["cecbe6dd","51416cdb"],"eclipse":["eac7c7df","602333d4"],
	"library":["edd1a5d7","75422ad0"],"orloj":["f7dfa8cc","85552ed2"],
	"ink":["f3eedece","657387cf"],"sakura":["fff1d9ce","996c7dcc"],
	"glade":["c7e5bbdd","275349d6"],"maple":["ffddadd9","86412dd2"],
	"rain":["98d4ecde","353367d6"],"wave":["f2b1d6de","492863da"],
	"forum":["fce3b9da","883639d1"], "palatine":["c2cce2d2","423461d9"],
	"modern": ["d8e6e9", "536a82"], "sketch": ["efe9db", "88847f"],
	"forest": ["d9dbac", "476540"], "antique": ["e3bc8d", "875135"],
	"roman": ["f2e3ca", "874749"], "cyberpunk": ["9cdcee", "493279"],
	"fantasy": ["ccbea6", "52465d"], "top": ["a5aca8cc", "323c40ba"],
	"lotr": ["ded8cdca", "344e6ac0"], "forge": ["efc29fc9", "502f36bd"],
	"trench": ["f6dfa6cf", "344d43ca"], "marble": ["ede5d7ed", "385750ed"],
	"walnut": ["e4b580ed", "673528ed"], "ice": ["cdf3f6db", "295172e6"]
}
const TRAVEL := 0.21
var interactive := true:
	set(value):
		interactive = value
		if not value:
			_clear_touch()
var show_moves := true:
	set(value):
		show_moves = value
		_refresh()
var flat := false:
	set(value):
		flat = value
		queue_redraw()
		_refresh()

var _world := "modern"
var _surface := "native"
var _view := "top"
var _motion := true
var _flip := false
var _game
var _legal: Array = []
var training := false
var _risks := {}
var _cells := {}
var _art := {}
var _vista: Texture2D
var _glow: GradientTexture2D
var _front := Control.new()
var _edge := Color("e6c690")
var _checked := ""
var _last := ""
var _tip := ""
var _held := ""
var _pressed := ""
var _down := Vector2.ZERO
var _cursor := Vector2.ZERO
var _dragging := false
var _finger := -1
var _was_held := false
var _age := 10.0
var _duration := TRAVEL
var _taken := ""
var _victim := ""
var _rook_src := ""
var _rook_dest := ""
var _clock := 0.0
var _idle_delta := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_front)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_actors)
	resized.connect(_refresh)
	_glow = GradientTexture2D.new()
	_glow.width = 64
	_glow.height = 64
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(.5,.5)
	_glow.fill_to = Vector2(1,.5)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .35, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.48), Color(1,1,1,0)])
	_glow.gradient = gradient
	if _art.is_empty():
		setup(_world,_view,_surface,_motion)

func _depth() -> bool:
	return not flat and _world in SCENES

func setup(world: String, landscape: String, material_name: String, motion: bool) -> void:
	_world = world
	_view = world
	if world in SCENES:
		_view = landscape if SCENES[world].has(landscape) else SCENES[world].keys()[0]
	_surface = material_name
	_motion = motion
	if not motion:
		_age = 10.0
	_clear_touch()
	_vista = vista(_view) if _world in SCENES else null
	_edge = Color("efce6e") if world == "top" else Color("debc8d")
	if world=="forest": _edge=Color("cbec77" if _view=="glade" else "ffc663")
	if world=="cyberpunk": _edge=Color("61f8ff" if _view=="rain" else "ff71bd")
	if world=="modern": _edge=Color("cbecff" if _view=="slate" else "f4c78c")
	if world=="fantasy": _edge=Color("c7bbff" if _view=="chapel" else "ff9478")
	if world=="antique": _edge=Color("f7c169")
	if world=="sketch": _edge=Color("94cbff" if _view=="ink" else "ffa6b9")
	if _view == "forge" and world == "lotr":
		_edge = Color("ffac60")
	if _surface == "ice" or world == "cyberpunk":
		_edge = Color("94e6fd")
	var art := {}
	for p in "KQRBNPkqrbnp":
		var code := ("w" if p == p.to_upper() else "b") + p.to_lower()
		var path := art_path(world,not flat) + code + ".png"
		art[p] = load(path)
	_art = art
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if world in ["top","roman"] else CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()
	_refresh()

func position_fen(fen: String, flipped: bool, last: String = "", animate: bool = false) -> void:
	var src := last.left(2)
	var move := last.substr(2,2) if last.length() >= 4 else ""
	_victim = move
	_taken = _cells.get(move, "")
	_rook_src = ""
	_rook_dest = ""
	if move != "" and str(_cells.get(src,"")).to_lower() == "k" and absi(FILES.find(src[0])-FILES.find(move[0])) == 2:
		_rook_src = ("h" if move[0] == "g" else "a") + move[1]
		_rook_dest = ("f" if move[0] == "g" else "d") + move[1]
	if move and src[0] != move[0] and _taken == "" and str(_cells.get(src,"")).to_lower() == "p":
		_victim = move[0] + src[1]
		_taken = _cells.get(_victim,"")
	_age = 0.0 if animate and _motion and _flip == flipped and move != "" and _cells.has(src) else 10.0
	_duration = 0.0 if _dragging else TRAVEL
	if flipped != _flip:
		_flip = flipped
		queue_redraw()
	_last = last
	_tip = ""
	_game = Rules.new(fen)
	_legal = _game.legal()
	_risks.clear()
	_cells.clear()
	_checked = ""
	var check: bool = _game.in_check()
	for file in FILES:
		for rank in "12345678":
			var sq: String = file + rank
			var piece: String = _game.piece(sq)
			if piece != "":
				_cells[sq] = piece
				if check and piece == ("K" if _game.white else "k"):
					_checked = sq
	_clear_touch()

func hint(uci: String) -> void:
	_tip = uci
	_clear_touch()

func _refresh() -> void:
	_front.queue_redraw()

func _clear_touch() -> void:
	_held = ""
	_pressed = ""
	_finger = -1
	_dragging = false
	_refresh()

func _process(delta: float) -> void:
	if not _motion or not is_visible_in_tree():
		return
	_clock += delta
	_idle_delta += delta
	if _age < .86 or (animated_set(_world,not flat) and _idle_delta >= (.05 if _depth() else .09)):
		_age += delta
		_idle_delta = 0.0
		_refresh()

func _side() -> float:
	return minf(size.x,size.y)

func _origin() -> Vector2:
	return (size - Vector2.ONE * _side()) * .5

# Orthographic pieces stand on a trapezoid. Hit-testing inverts this same mapping.
func _point(x: float, y: float) -> Vector2:
	var v := y / 8.0
	var w := .98
	if _depth():
		v = .177 + .783 * v / (1.0 + .11 * (1.0 - v))
		w = .858 + (v - .177) * .126
	else:
		v = .01 + .98 * v
	return _origin() + Vector2(.5 + (x / 8.0 - .5) * w, v) * _side()

func square_at(local: Vector2) -> String:
	if _side() <= 0.0:
		return ""
	var uv := (local - _origin()) / _side()
	var width := .858 + (uv.y - .177) * .126 if _depth() else .98
	var t := (uv.y - .177) / .783 if _depth() else (uv.y - .01) / .98
	if t < 0 or t >= 1:
		return ""
	var y := floori(8.0 * (t * 1.11 / (1.0 + .11 * t) if _depth() else t))
	var x := floori(8.0 * (.5 + (uv.x - .5) / width))
	if x < 0 or x >= 8 or y > 7:
		return ""
	return _name_at(x,y)

func _name_at(x: int,y: int) -> String:
	return FILES[7-x if _flip else x] + str(y+1 if _flip else 8-y)

func _grid(s: String) -> Vector2:
	var xy := Vector2(FILES.find(s[0]), 8 - int(s[1]))
	return Vector2(7,7) - xy if _flip else xy

func _center(s: String) -> Vector2:
	var q := _grid(s)
	return _point(q.x+.5,q.y+.5)

func _tile(x: int, y: int) -> PackedVector2Array:
	return PackedVector2Array([_point(x,y),_point(x+1,y),_point(x+1,y+1),_point(x,y+1)])

func _ours(square: String) -> bool:
	var p: String = _cells.get(square,"")
	return p != "" and (p == p.to_upper()) == _game.white

func _can(dst: String) -> bool:
	for move in _legal:
		if move.begins_with(_held + dst):
			return true
	return false

func _gui_input(event: InputEvent) -> void:
	if not interactive or not _game or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_button(event.position, event.pressed, event.canceled, -2)
	elif event is InputEventScreenTouch:
		_button(event.position, event.pressed, event.canceled, event.index)
	elif event is InputEventScreenDrag and event.index == _finger:
		_move(event.position)
	elif event is InputEventMouseMotion and _finger == -2:
		_move(event.position)

func _button(pos: Vector2, down: bool, canceled: bool, index: int) -> void:
	var s := square_at(pos)
	if canceled:
		_clear_touch()
		return
	if down:
		if _finger != -1:
			return
		_finger = index
		_tip = ""
		_down = pos
		_pressed = s
		_was_held = s != "" and s == _held
		if _ours(s):
			_held = s
			if training and not _risks.has(s):
				_risks[s]=_game.risks_from(s,_legal)
		_refresh()
	elif _finger == index:
		_finger = -1
		if _held != "" and s != "" and (_dragging or s == _pressed) and _can(s):
			attempted.emit(_held,s)
			_clear_touch()
		elif _was_held or s == "" or (_pressed == s and not _ours(s)):
			_clear_touch()
		_dragging = false
		_refresh()
	accept_event()

func _move(pos: Vector2) -> void:
	if _held != "" and _pressed == _held and pos.distance_to(_down) > _side() * .017:
		_dragging = true
	if _dragging:
		_cursor = pos
		_refresh()

func _draw() -> void:
	var side := _side()
	if side < 1:
		return
	if _depth() and _vista:
		draw_texture_rect(_vista,Rect2(_origin(),Vector2.ONE*side),false)
	var key := _view if _depth() else _world
	if _surface in ["marble","walnut","ice"]:
		key = _surface
	var palette: Array = PAIRS.get(key,PAIRS.modern)
	var rim := PackedVector2Array([_point(0,0),_point(8,0),_point(8,8),_point(0,8),_point(0,0)])
	draw_polyline(rim,_edge,side*.014,true)
	draw_polyline(rim,Color("211d1c"),side*.009,true)
	var font := get_theme_default_font()
	var fs := maxi(9,roundi(side*.023))
	for y in 8:
		for x in 8:
			var poly := _tile(x,y)
			var odd := (x+y)%2
			var base := Color(palette[odd])
			if _depth() and _world=="modern":
				var daylight := _view=="slate"
				var center := Vector2(1,1) if daylight else Vector2(6,2)
				var falloff := Vector2(x,y).distance_to(center)/9.0
				base=base.darkened(falloff*.24).lerp(Color(_edge,base.a),.14*(1-falloff))
			draw_colored_polygon(poly,base)
			draw_polyline(PackedVector2Array([poly[3],poly[0],poly[1]]),Color(1,1,1,.28),side*.004)
			draw_polyline(PackedVector2Array([poly[3],poly[2],poly[1]]),Color(0,0,0,.49),side*.003)
			if key in ["marble","walnut","ice","antique","roman","sketch"]:
				for j in 9:
					var v := (j + .55) / 10.0
					var p := poly[0].lerp(poly[3], v)
					var q := poly[1].lerp(poly[2], v + .04 * sin(j*12 + y))
					if key in ["marble","ice","roman"]:
						q = poly[1].lerp(poly[0], v)
					draw_line(p,p.lerp(q,.5)+Vector2.UP*sin(x+y+j)*side*.007,Color(1,1,1,.08),side*.003,true)
					draw_line(p.lerp(q,.5)+Vector2.UP*sin(x+y+j)*side*.007,q,Color(1,1,1,.08),side*.003,true)
			var ink := Color("fbf5dc") if odd else Color("262229")
			if x == 0:
				draw_string(font,poly[0]+Vector2(.004*side, fs),_name_at(x,y)[1],HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)
			if y == 7:
				draw_string(font,poly[2]-Vector2(fs*.83,fs*.2),_name_at(x,y)[0],HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)

func _halo(at: Vector2, width: float, height: float, tint: Color) -> void:
	var d := Vector2(width,height)
	_front.draw_texture_rect(_glow,Rect2(at - d*.5,d),false,tint)

func _mark(s: String, tint: Color, outline: bool) -> void:
	var q := _grid(s)
	var poly := _tile(int(q.x),int(q.y))
	_front.draw_colored_polygon(poly,Color(tint,.31))
	if outline:
		poly.append(poly[0])
		_front.draw_polyline(poly,tint,_side()*.006,true)

func _cue(s: String) -> void:
	var at := _center(s)
	if _risky(s):
		_mark(s,Color("ff493c"),true)
		return
	var unit := _side() / 8.0
	var radius := unit*.14
	if _cells.has(s) or (_cells[_held].to_lower() == "p" and _held[0] != s[0]):
		_mark(s,Color("ff6d55"),true)
		return
	var light := Color("ffda34") if _world == "top" else Color("ffe4a0")
	if _world in ["forest","cyberpunk"] or _world in HANDMADE: light=_edge
	_halo(at,unit*.7,unit*.6,Color(light,.28))
	_front.draw_circle(at,radius*1.35,Color(0.06,0.07,0.1,.78),true,-1,true)
	if _world=="fantasy":
		for i in 8:
			var ray=Vector2.from_angle(PI*i/4)
			_front.draw_line(at,at+ray*radius*(1.14 if i%2==0 else .58),light,radius*.26,true)
	elif _world=="antique":
		_front.draw_circle(at,radius*.9,light,false,1.3,true)
		_front.draw_line(at,at+Vector2(.44,-.52)*radius,light,1.5,true)
		_front.draw_line(at,at-Vector2(.55,.23)*radius,light,1.5,true)
	elif _world=="sketch":
		_front.draw_polyline(PackedVector2Array([at+Vector2(-.86,-.05)*radius,at+Vector2(-.26,.59)*radius,at+Vector2(.87,-.74)*radius]),light,radius*.37,true)
	elif _world=="forest":
		var leaf=PackedVector2Array()
		for v in [Vector2(-.75,.8),Vector2(-.55,-.3),Vector2(.8,-.84),Vector2(.51,.42)]:
			leaf.append(at+v*radius)
		_front.draw_colored_polygon(leaf,light)
		_front.draw_line(at-Vector2(-.62,.62)*radius,at+Vector2(-1,1)*radius,Color("3c6641"),1.4,true)
	elif _world=="cyberpunk":
		_front.draw_arc(at,radius,0,TAU,5,light,2,true)
		_front.draw_circle(at,radius*.33,light)
	elif _world == "top":
		for sign_x in [-1,1]:
			var v := Vector2(float(sign_x),1) * radius * .72
			_front.draw_line(at-v,at+v,light,radius*.48,true)
	else:
		_front.draw_circle(at,radius,light,false,radius*.23,true)
		if _world == "roman":
			for i in 8:
				var ray := Vector2.from_angle(i*PI/4)
				_front.draw_line(at+ray*radius*.32,at+ray*radius*(.87 if i%2==0 else .65),light,radius*.2,true)
		if _world == "lotr":
			_front.draw_circle(at,radius*.56,light,false,radius*.18,true)

func _risky(s:String) -> bool:
	return training and _risks.has(_held) and _risks[_held].get(s,false)

func _draw_actor(p: String, at: Vector2, lift: float, phase: int, opacity := 1.0) -> void:
	var image: Texture2D = _art[p]
	if not image:
		return
	var unit := _side()/8.0
	var pawn := p.to_lower() == "p"
	var height := unit * (.80 if pawn else .96)
	if _depth():
		var deep := (at.y - _origin().y) / _side()
		unit *= .84 + deep*.15
		height = unit * (.73 if pawn else .905)
	var width := height
	var src := Rect2(Vector2.ZERO,image.get_size())
	var is_top := _world == "top"
	if animated_set(_world,not flat):
		if _world not in ["top","lotr"]:
			height *= 1.12
			width = height
		var frame := 0
		if _motion:
			var fps := 6.0 if not is_top else (10.0 if p in ["K","b"] else 3.2)
			frame = (int(_clock*fps)+phase)%8
		src.size.x /= 8.0
		src.position.x = frame * src.size.x
		if _world=="lotr": width=height*src.size.x/src.size.y
	else:
		width *= src.size.x / src.size.y
		if width > unit*.95:
			height *= unit*.95 / width
			width = unit*.95
	var base := at + Vector2.DOWN*unit*(.385 if _depth() else .42)
	if _depth() and pawn:
		base.y -= unit * .067
	var foot := base + Vector2.UP * unit * lift
	var rect := Rect2(foot-Vector2(width*.5,height),Vector2(width,height))
	_halo(base,unit*.89,unit*.24,Color(0,0,.015,opacity*.77))
	if _depth():
		_front.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-.33,.32), base))
		_front.draw_texture_rect_region(image,Rect2(Vector2(-width*.5,-height),rect.size),src,Color(0,0,.02,opacity*.36))
		_front.draw_set_transform_matrix(Transform2D.IDENTITY)
	var tint=Color(1,1,1,opacity)
	if _depth() and _world=="antique":
		tint=Color(1.11,1.17,1.23,opacity) if p==p.to_upper() else Color(.85,.82,.9,opacity)
	_front.draw_texture_rect_region(image,rect,src,tint)
	if not _depth():
		return
	var glow := (.48 + sin(_clock*7)*.15 if _motion else .48)*opacity
	if is_top and p in ["K","b"]:
		var fire := rect.position + rect.size * Vector2(.70,.205)
		_halo(fire,unit*.66,unit*.67,Color(1,.58,.04,glow))
	elif _world == "roman" and p.to_lower() == "b":
		_halo(rect.position+rect.size*Vector2(.79,.24),unit*.47,unit*.48,Color(Color("ff9f20" if p=="B" else "bf70ff"),glow))
	elif _world == "lotr" and p in ["k","r"]:
		_halo(rect.position+rect.size*Vector2(.5,.32),unit*.38,unit*.36,Color(1,.17,.03,glow*.78))

func _actors() -> void:
	if not _game or _side() < 1:
		return
	var unit := _side()/8.0
	var dest := _last.substr(2,2) if _last.length()>=4 else ""
	var src := _last.left(2)
	var moving := _age < _duration and _cells.has(dest)
	if dest != "":
		_mark(src,_edge,false)
		_mark(dest,_edge,false)
	if _checked:
		_mark(_checked,Color("ff4533"),true)
	if _held:
		_mark(_held,Color("ffe044"),true)
		if show_moves or training:
			var seen := {}
			for m in _legal:
				if m.begins_with(_held):
					var s: String = m.substr(2,2)
					if not seen.has(s):
						_cue(s)
						seen[s] = true
		if _dragging:
			var over := square_at(_cursor)
			if over and _can(over):
				_mark(over,Color("ff493c" if _risky(over) else "9effdd"),true)
	if _tip.length() >= 4:
		var start := _center(_tip.left(2))
		var end := _center(_tip.substr(2,2))
		var direction := start.direction_to(end)
		var side := direction.orthogonal()
		var tint := Color("67ffe4")
		_front.draw_line(start,end-direction*unit*.12,Color("0f2d30"),unit*.112,true)
		_front.draw_line(start,end-direction*unit*.12,tint,unit*.068,true)
		var a := end-direction*unit*.29
		_front.draw_colored_polygon(PackedVector2Array([end,a+side*unit*.17,a-side*unit*.17]),tint)
	var after := _age - _duration
	if _taken and after < .23:
		_draw_actor(_taken,_center(_victim),maxf(0,after),0,1.0-maxf(0,after)/.23)
	for y in 8:
		for x in 8:
			var s := _name_at(x,y)
			if not _cells.has(s) or (moving and (s == dest or s == _rook_dest)) or (s == _held and _dragging):
				continue
			var at := _point(x+.5,y+.5)
			var lift := .085 if _held == s else 0.0
			if _depth() and _world == "lotr" and _motion and (s == _held or (s == dest and after < .67)) and _cells[s] == _cells[s].to_lower():
				var age := fmod(_clock,.85) if s == _held else after
				_halo(at + Vector2(.11,-age) * unit,unit*1.5,unit*1.21,Color(.11,.06,.12,.78-age))
			_draw_actor(_cells[s],at,lift,x*3+y)
	if training and _held and _risks.has(_held):
		for target in _risks[_held]:
			if not _risky(target): continue
			var badge := _center(target)
			if _cells.has(target): badge+=Vector2(.28,-.24)*unit
			_front.draw_circle(badge,unit*.193,Color("410d13"),true,-1,true)
			_front.draw_circle(badge,unit*.173,Color("de302c"),true,-1,true)
			_front.draw_line(badge-Vector2.DOWN*unit*.115,badge+Vector2.DOWN*unit*.026,Color.WHITE,unit*.052,true)
			_front.draw_circle(badge+Vector2.DOWN*unit*.094,unit*.029,Color.WHITE,true,-1,true)
	if moving:
		var t := _age / _duration
		var point := _center(src).lerp(_center(dest),smoothstep(0,1,t))
		var h := .37 if _cells[dest].to_lower() == "n" else .13
		if _rook_dest != "" and _cells.has(_rook_dest):
			var rook := _center(_rook_src).lerp(_center(_rook_dest),smoothstep(0,1,t))
			_draw_actor(_cells[_rook_dest],rook,0,0)
			h = .47
		_draw_actor(_cells[dest],point,h*sin(t*PI),0)
	if _dragging and _cells.has(_held):
		_draw_actor(_cells[_held],_cursor,.22,0)
	if _taken and after >= 0 and after < .41:
		var t := after/.41
		var flash := Color("ffd451") if _game.white == false else Color("ff5739")
		if _world=="cyberpunk": flash=Color("4ffbff" if not _game.white else "ff3fbb")
		if _world=="forest": flash=Color("caff78" if not _game.white else "ffa146")
		flash.a = 1-t
		for i in 12:
			var p := _center(_victim)+Vector2.RIGHT.rotated(i*TAU/12)*unit*sqrt(t)*(.65+.2*(i%3))
			_halo(p,unit*.22,unit*.22,flash)
			_front.draw_circle(p,unit*.033,flash)
	if _depth() and _motion and _world!="modern":
		for i in 13:
			var phase := fmod(_clock*.28+i*.39,1)
			var p := _origin() + _side()*Vector2(fmod(i*.427,.94)+.03+.013*sin(phase*5),.26+fmod(i*.32,.72)-phase*.18)
			var light := Color("ffdc77") if _view == "trench" else Color("ff702d")
			if _world=="forest" or _world in HANDMADE: light=_edge
			if _world=="cyberpunk":
				p.y=_origin().y+_side()*(.04+phase*.91)
				_front.draw_line(p,p+Vector2(-.03,.16)*unit,Color(_edge,.35*sin(phase*PI)),1,true)
				continue
			light.a = .77*sin(phase*PI)
			_halo(p,unit*.16,unit*.16,light)
			_front.draw_circle(p,unit*.018,light)
