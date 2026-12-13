extends Control

const Rules = preload("res://rules.gd")
const CPU = preload("res://cpu.gd")
const Board = preload("res://board.gd")
const THEMES = ["top","lotr","modern","roman","forest","antique","fantasy","sketch","cyberpunk"]
const NAMES = ["Twenty One Pilots","Terra di Mezzo","Moderno","Roma","Foresta","Noce antico","Gotico","Disegno","Neon"]
const LEVELS = ["Esordiente","Facile","Intermedio","Esperto"]
const FINISH = ["native","marble","walnut","ice"]
const TEXT = Color("f5f4ed")
const MUTED = Color("b4c5c6")
const INK = Color("0d171c")
var cfg = ConfigFile.new()
var save_path = "user://next.cfg"
var world = "top"
var accent = Color("ffce32")
var scene_id = "top"
var game = Rules.new()
var moves = []
var notation = []
var mode = ""
var flip = false
var level = 1
var human_white = true
var ended = ""
var board
var column
var status
var log_line
var popup
var worker = Thread.new()
var ticket = 0
var waiting = false
var sounds = []
var review = -1
var horizontal = false
var warm = []

func _ready():
	get_viewport().disable_3d=true
	get_tree().quit_on_go_back = false
	cfg.load(save_path)
	world = pref("world","top")
	level = pref("level",1)
	human_white = pref("white",true)
	sounds = [_sound(235),_sound(136),_sound(560)]
	get_window().min_size = Vector2i(360,580)
	get_window().size_changed.connect(_resize)
	_resize()
	_home()

func _warm_assets():
	var id=ticket
	warm.clear()
	for side in ["w","b"]:
		for p in ["p","n","r","q","k","b"]:
			await get_tree().process_frame
			if id!=ticket: return
			var path="res://sprites/" if world=="top" else "res://pieces/"+world+"/"
			warm.append(load(path+side+p+".png"))

func pref(k,d):
	return cfg.get_value("settings",k,d)

func save_pref(k,v):
	cfg.set_value("settings",k,v)
	cfg.save(save_path)

func _resize():
	var w = get_window()
	var ratio = float(w.size.x)/maxi(1,w.size.y)
	var scale_size = Vector2i(440,840) if ratio < 0.9 else Vector2i(900,690)
	if w.content_scale_size != scale_size:
		w.content_scale_size = scale_size
	if is_instance_valid(column):
		call_deferred("_layout")

func _sound(hz):
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var data = PackedByteArray()
	data.resize(6000)
	for i in 3000:
		var t = float(i)/22050
		data.encode_s16(i*2,int(12000 * exp(-42*t) * (sin(TAU*hz*t)+.45*sin(TAU*hz*2.7*t)+.2*sin(TAU*hz*6.2*t))))
	stream.data = data
	return stream

func _feedback(n=0):
	if pref("sound",true):
		var player = AudioStreamPlayer.new()
		add_child(player)
		player.stream = sounds[n]
		player.finished.connect(player.queue_free)
		player.play()
	if pref("haptic",true) and OS.get_name()=="Android":
		Input.vibrate_handheld(24 if n==1 else 12)

func _style(bg,r=14):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _row(parent):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	return row

func _label(parent,t,px=17,color=TEXT):
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.clip_text = true
	parent.add_child(l)
	return l

func _button(parent,t,cb,primary=false,h=52):
	var b = Button.new()
	b.text = t
	b.custom_minimum_size.y = h
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",17 if h<60 else 20)
	var color = accent if primary else Color("203038")
	for state in ["normal","hover","pressed","disabled"]:
		var down = state=="pressed"
		var s = _style(color.darkened(.16) if down else (color.lightened(.08) if state=="hover" else color))
		s.border_width_top = 1
		s.border_width_bottom = 1 if down else 4
		s.border_color = color.darkened(.4) if down else color.lightened(.105)
		s.shadow_size = 0 if down else 3
		s.shadow_offset = Vector2(0,2)
		s.shadow_color = Color(0,0,0,.32)
		b.add_theme_stylebox_override(state,s)
		b.add_theme_color_override("font_"+("hover_pressed" if down else state)+"_color",INK if primary else TEXT)
	b.add_theme_color_override("font_color",INK if primary else TEXT)
	b.add_theme_color_override("font_pressed_color",INK if primary else TEXT)
	b.button_down.connect(func():
		if pref("motion",true): b.pivot_offset=b.size/2; b.scale=Vector2(.966,.966))
	b.button_up.connect(func(): b.scale=Vector2.ONE)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _clear():
	ticket+=1
	waiting=false
	_close()
	for c in get_children():
		if c is AudioStreamPlayer: continue
		remove_child(c)
		c.queue_free()
	board=null
	scene_id=pref(world+"_scene",world if world in ["top","lotr"] else "lotr")
	accent=Color("ffce32") if world=="top" else (Color("eac48b") if world=="lotr" else Color("83ddcb"))
	var bg = ColorRect.new()
	bg.color=Color("0c1519")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	column=VBoxContainer.new()
	column.add_theme_constant_override("separation",11)
	add_child(column)
	if pref("motion",true):
		column.modulate.a=.68
		column.create_tween().tween_property(column,"modulate:a",1.0,.13)
	_layout()

func _layout():
	if not is_instance_valid(column): return
	if mode!="" and is_instance_valid(board) and horizontal!=(size.x>size.y):
		_match_ui()
		return
	var margin = 20
	if OS.get_name()=="Android":
		var safe = DisplayServer.get_display_safe_area()
		margin=maxi(margin,ceili(safe.position.y*size.y/get_window().size.y)+6)
	var wide = size.x>size.y
	var side = minf(size.x-32, minf(610,size.y-margin-36))
	if mode!="":
		side=minf(side,size.x-340 if wide else size.y-margin-320)
	var width = side + 310 if wide and mode!="" else minf(size.x-32,520)
	width=minf(width,size.x-24)
	column.position=Vector2((size.x-width)/2,margin)
	column.size=Vector2(width,size.y-margin-26)
	column.alignment=BoxContainer.ALIGNMENT_CENTER
	if is_instance_valid(board):
		board.custom_minimum_size=Vector2(side,side)

func _home():
	mode=""
	_clear()
	var heading=_row(column)
	_label(heading,"UltimateChess",30)
	_button(heading,"Opzioni",_settings,false,48).size_flags_horizontal=SIZE_SHRINK_END
	var art=TextureRect.new()
	var atlas=AtlasTexture.new()
	atlas.atlas=load("res://scenes/"+scene_id+".webp")
	var dim=atlas.atlas.get_size()
	atlas.region=Rect2(0,0,dim.x,dim.y*.26)
	art.texture=atlas
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y=125
	column.add_child(art)
	var line=_row(column)
	_label(line,NAMES[THEMES.find(world)],20,accent)
	_button(line,"Armeria",_armory,false,48).size_flags_horizontal=SIZE_SHRINK_END
	var pieces=_row(column)
	for kind in ["r","n","b","q","k","p"]:
		var img=TextureRect.new()
		img.texture=load("res://pieces/"+world+"/w"+kind+".png")
		img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size.y=85
		img.size_flags_horizontal=SIZE_EXPAND_FILL
		pieces.add_child(img)
	_button(column,"Sfida la CPU",_cpu_menu,true,65)
	_button(column,"Due giocatori  ·  stesso dispositivo",func(): _start("local"),false,58)
	var saved=_row(column)
	for key in ["cpu","local"]:
		if cfg.has_section_key(key,"moves"):
			_button(saved,"Riprendi "+("CPU" if key=="cpu" else "locale"),_resume.bind(key))
	_button(column,"Archivio partite",_archive)
	_warm_assets()

func _close():
	if is_instance_valid(popup):
		remove_child(popup)
		popup.queue_free()
	popup=null

func _sheet(title):
	_close()
	popup=ColorRect.new()
	popup.color=Color(0,0,0,.76)
	add_child(popup)
	popup.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center=CenterContainer.new()
	popup.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel=PanelContainer.new()
	center.add_child(panel)
	panel.custom_minimum_size.x=minf(size.x-32,435)
	var style=_style(Color("122127"),20)
	style.content_margin_top=20
	style.content_margin_bottom=20
	panel.add_theme_stylebox_override("panel",style)
	var box=VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation",10)
	var line=_row(box)
	_label(line,title,23,accent)
	_button(line,"Chiudi",_close,false,46).size_flags_horizontal=SIZE_SHRINK_END
	return box

func _toggle(box,title,key,default_value,callback):
	var btn=_button(box,title+"     "+("Sì" if pref(key,default_value) else "No"),func():
		save_pref(key,not pref(key,default_value))
		callback.call())
	btn.alignment=HORIZONTAL_ALIGNMENT_LEFT

func _settings():
	var box=_sheet("Opzioni")
	_toggle(box,"Animazioni","motion",true,_settings)
	_toggle(box,"Suoni","sound",true,_settings)
	_toggle(box,"Vibrazione Android","haptic",true,_settings)
	_toggle(box,"Mosse consentite","legal",true,_settings)
	_toggle(box,"Gira dopo la mossa in locale","pass",false,_settings)
	_apply_style()

func _armory():
	var box=_sheet("Armeria")
	var choices=GridContainer.new()
	choices.columns=2
	choices.add_theme_constant_override("h_separation",8)
	choices.add_theme_constant_override("v_separation",7)
	box.add_child(choices)
	for i in THEMES.size():
		var b=_button(choices,NAMES[i],_equip.bind(THEMES[i]),world==THEMES[i],48)
		b.add_theme_font_size_override("font_size",15)
	if world in ["top","lotr"]:
		_label(box,"Ambientazione",15,MUTED)
		var line=_row(box)
		var opts={"top":"Dema","trench":"Trench"} if world=="top" else {"lotr":"Luna","forge":"Mordor"}
		for k in opts:
			_button(line,opts[k],_finish.bind("scene",k),scene_id==k,46)
		_toggle(box,"Prospettiva 2.5D",world+"_depth",true,_update_armory)
	var row=_row(box)
	for i in FINISH.size():
		var m=FINISH[i]
		var b=_button(row,["Base","Marmo","Noce","Ghiaccio"][i],_finish.bind("tiles",m),pref(world+"_tiles","native")==m,46)
		b.add_theme_font_size_override("font_size",14)
	_button(box,"Conferma set",_close,true)

func _finish(key,v):
	save_pref(world+"_"+key,v)
	_update_armory()

func _equip(key):
	world=key
	save_pref("world",world)
	_update_armory()

func _update_armory():
	if mode=="": _home()
	else: _match_ui()
	_armory()

func _cpu_menu():
	var box=_sheet("Sfida la CPU")
	var line=_row(box)
	for side in [true,false]:
		_button(line,"Bianco" if side else "Nero",func(): human_white=side; save_pref("white",side); _cpu_menu(),side==human_white)
	for i in 4:
		_button(box,LEVELS[i],func(): level=i; save_pref("level",i); _cpu_menu(),level==i)
	_button(box,"Inizia partita",_start.bind("cpu"),true,62)

func _start(key,confirm=false):
	if not confirm and cfg.has_section_key(key,"moves"):
		var box=_sheet("Partita in corso")
		_button(box,"Riprendi",_resume.bind(key),true)
		_button(box,"Sostituisci partita",_start.bind(key,true))
		return
	mode=key
	game=Rules.new()
	moves=[]
	notation=[]
	ended=""
	review=-1
	flip=key=="cpu" and not human_white
	_save()
	_match_ui()

func _restore(list):
	game=Rules.new()
	moves=[]
	notation=[]
	for u in list:
		var san=game.play(u)
		if san=="": break
		moves.append(u)
		notation.append(san)

func _resume(key):
	mode=key
	if key=="cpu":
		human_white=cfg.get_value(key,"white",true)
		level=cfg.get_value(key,"level",1)
	flip=cfg.get_value(key,"flip",false)
	_restore(cfg.get_value(key,"moves",[]))
	ended=game.result()
	review=-1
	_match_ui()

func _save():
	if mode not in ["cpu","local"]: return
	if ended=="":
		cfg.set_value(mode,"moves",moves.duplicate())
		cfg.set_value(mode,"white",human_white)
		cfg.set_value(mode,"level",level)
		cfg.set_value(mode,"flip",flip)
	else:
		if cfg.has_section(mode): cfg.erase_section(mode)
		var archive=cfg.get_value("archive","items",[])
		archive.push_front({"moves":moves.duplicate(),"result":ended,"mode":mode,"date":Time.get_datetime_string_from_system(false,true)})
		cfg.set_value("archive","items",archive.slice(0,40))
	cfg.save(save_path)

func _pgn():
	var text=""
	for i in notation.size():
		if i%2==0: text+=str(1+floori(i/2.0))+". "
		text+=notation[i]+" "
	return text+("*" if ended=="" else ended)

func _copy():
	DisplayServer.clipboard_set(_pgn())
	status.text="PGN copiato"

func _archive():
	var box=_sheet("Archivio")
	var items=cfg.get_value("archive","items",[])
	if items.is_empty():
		_label(box,"Qui troverai le partite concluse.",17,MUTED)
		return
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size.y=410
	box.add_child(scroll)
	var list=VBoxContainer.new()
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
	for item in items:
		_button(list,item.date.left(16)+"   "+item.mode.to_upper()+"   "+item.result,_open_record.bind(item))

func _open_record(item):
	mode="replay"
	_restore(item.moves)
	ended=item.result
	review=moves.size()
	flip=false
	_match_ui()

func _step(n):
	review=clampi(review+n,0,moves.size())
	var simulated=Rules.new()
	for i in review: simulated.push(moves[i])
	board.position_fen(simulated.fen(),flip,moves[review-1] if review else "",n==1)
	status.text="Replay    %d / %d    ·    %s"%[review,moves.size(),ended]
	log_line.text="  ".join(notation.slice(maxi(0,review-6),review))

func _match_ui():
	horizontal=size.x>size.y
	_clear()
	var controls=column
	board=Board.new()
	board.size_flags_vertical=SIZE_SHRINK_CENTER
	board.size_flags_horizontal=SIZE_SHRINK_CENTER
	board.attempted.connect(_attempt)
	if horizontal:
		var pair=_row(column)
		pair.add_child(board)
		controls=VBoxContainer.new()
		controls.size_flags_horizontal=SIZE_EXPAND_FILL
		controls.alignment=BoxContainer.ALIGNMENT_CENTER
		controls.add_theme_constant_override("separation",12)
		pair.add_child(controls)
	var header=_row(controls)
	_button(header,"Home",_home)
	_button(header,"Armeria",_armory)
	_button(header,"Opzioni",_settings)
	status=_label(controls,"",21,accent)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if controls==column: column.add_child(board)
	log_line=_label(controls,"",15,MUTED)
	log_line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions=_row(controls)
	if mode=="replay":
		_button(actions,"Indietro",_step.bind(-1))
		_button(actions,"Avanti",_step.bind(1),true)
	else:
		_button(actions,"Annulla",_undo)
		_button(actions,"Aiuto",_think.bind(true),true)
	_button(actions,"Ruota",_rotate)
	var extra=_row(controls)
	_button(extra,"Copia PGN",_copy)
	if mode!="replay": _button(extra,"Partita",_match_menu)
	else: _button(extra,"Archivio",_archive)
	_layout()
	_apply_style()
	if review>=0:
		_step(0)
		board.interactive=false
	else: _refresh()

func _match_menu():
	var box=_sheet("Partita")
	_button(box,"Riparti da zero",_start.bind(mode,true))
	if ended=="":
		_button(box,"Abbandona partita",_resign)
	_button(box,"Torna alla home",_home)

func _resign():
	_close()
	ticket+=1
	waiting=false
	ended="0-1" if (human_white if mode=="cpu" else game.white) else "1-0"
	_save()
	_refresh()

func _apply_style():
	if not is_instance_valid(board): return
	board.flat=not pref(world+"_depth",true)
	board.setup(world,scene_id,pref(world+"_tiles","native"),pref("motion",true))
	board.show_moves=pref("legal",true)

func _rotate():
	flip=not flip
	if review>=0: _step(0)
	else:
		if ended=="": _save()
		_refresh()

func _undo():
	if moves.is_empty() or ended!="": return
	ticket+=1
	waiting=false
	while not moves.is_empty():
		game.pop()
		moves.pop_back()
		notation.pop_back()
		if mode=="local" or game.white==human_white: break
	if mode=="local" and pref("pass",false): flip=not game.white
	_save()
	_refresh()

func _attempt(a,b):
	if ended!="" or waiting or review>=0 or (mode=="cpu" and human_white!=game.white): return
	var u=a+b
	if u+"q" in game.legal():
		var box=_sheet("Promozione")
		var promotions={"q":"Donna","r":"Torre","b":"Alfiere","n":"Cavallo"}
		for p in promotions:
			_button(box,promotions[p],_play.bind(u+p))
		return
	_play(u)

func _play(u):
	if not (mode=="cpu" and game.white!=human_white): _close()
	var san=game.play(u)
	if san=="": return
	moves.append(u)
	notation.append(san)
	ended=game.result()
	var pass_device=mode=="local" and pref("pass",false) and ended==""
	if pass_device: flip=not game.white
	_save()
	_feedback(2 if game.in_check() else (1 if "x" in san else 0))
	_refresh(true)

func _refresh(animate=false):
	board.position_fen(game.fen(),flip,moves.back() if moves else "",animate)
	var turn="Bianco" if game.white else "Nero"
	status.text="Muove il "+turn+("   ·   Scacco!" if game.in_check() else "")
	log_line.text="  ".join(notation.slice(maxi(0,notation.size()-7))) if notation else ("CPU  ·  "+LEVELS[level] if mode=="cpu" else "Due giocatori")
	board.interactive=not waiting and ended==""
	if ended!="":
		status.text={"1-0":"Vince il Bianco","0-1":"Vince il Nero","1/2-1/2":"Patta"}[ended]
		if game.in_check() and game.legal().is_empty(): status.text="Matto!  "+status.text
		return
	if mode=="cpu" and human_white!=game.white:
		board.interactive=false
		if not waiting: _think(false)

func _think(tip):
	if waiting or ended!="" or review>=0: return
	waiting=true
	board.interactive=false
	status.text="Cerco un suggerimento…" if tip else "La CPU sta pensando…"
	var id=ticket
	var fen=game.fen()
	while worker.is_started() and worker.is_alive():
		await get_tree().process_frame
		if ticket!=id: return
	if worker.is_started(): worker.wait_to_finish()
	var cpu=CPU.new()
	worker.start(cpu.choose.bind(fen,3 if tip else level))
	await get_tree().create_timer(.3).timeout
	if ticket!=id: return
	while worker.is_alive():
		await get_tree().process_frame
		if ticket!=id: return
	var u=worker.wait_to_finish()
	waiting=false
	if tip:
		board.interactive=true
		status.text="Prova  "+u.left(2)+" → "+u.substr(2)
		board.hint(u)
	else:
		_play(u)

func _back():
	if is_instance_valid(popup): _close()
	elif mode!="": _home()
	else: get_tree().quit()

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_cancel"): _back()

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: _back()

func _exit_tree():
	ticket+=1
	if worker.is_started(): worker.wait_to_finish()
