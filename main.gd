extends Control

const Rules = preload("res://rules.gd")
const CPU = preload("res://cpu.gd")
const Board = preload("res://board.gd")
const THEMES = ["top","lotr","modern","roman","forest","antique","fantasy","sketch","cyberpunk"]
const EMBLEMS = ["flame","mountain","diamond","landmark","trees","tree-deciduous","castle","pencil","zap"]
const NAMES = ["Twenty One Pilots","Terra di Mezzo","Moderno","Roma","Foresta","Noce antico","Gotico","Disegno","Neon"]
const LEVELS = ["Esordiente","Facile","Intermedio","Esperto"]
const FINISH = ["native","marble","walnut","ice"]
const TEXT = Color("f5f4ed")
const MUTED = Color("b4c5c6")
const INK = Color("0d171c")
const Art = preload("res://ui/art.gd")
const Showcase = preload("res://ui/showcase.gd")
const DISPLAY = preload("res://ui/Barlow.ttf")
const SERIF = preload("res://ui/Cinzel.ttf")
const ICONS = {"Home":"house","Armeria":"shield","Opzioni":"settings","Annulla":"undo-2",
	"Aiuto":"lightbulb","Ruota":"arrow-up-down","Copia PGN":"copy","Partita":"menu",
	"Archivio":"history","Indietro":"chevron-left","Avanti":"chevron-right",
	"Sfida la CPU":"cpu","Due giocatori":"users","Inizia partita":"play","Conferma set":"check",
	"Abbandona partita":"flag","Riparti da zero":"rotate-ccw","Riprendi":"play"}
var surface=Color("213137")
var base=Color("0c1519")
var radius=10
var hero
var undo_btn
var tip_btn
var save_count=0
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
			var path=Board.art_path(world,pref(world+"_depth",true))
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

func _title(parent,t,px=30):
	var l=_label(parent,t,px,TEXT)
	l.add_theme_font_override("font",SERIF if world in ["lotr","roman","fantasy","antique","forest"] else DISPLAY)
	return l

func _button(parent,t,cb,primary=false,h=52,icon="",quiet=false):
	var b=Button.new()
	b.text=t
	b.custom_minimum_size.y=h
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",16 if h<60 else 20)
	var glyph=icon if icon!="" else ICONS.get(t,"")
	if glyph:
		b.icon=load("res://ui/icons/"+glyph+".svg")
		b.add_theme_constant_override("icon_max_width",24 if h>=60 else 20)
		b.add_theme_constant_override("h_separation",8)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if t=="" else HORIZONTAL_ALIGNMENT_LEFT
		if t=="": b.custom_minimum_size.x=48
	var color=accent if primary else surface
	var plaque=world in Art.WORLDS and t in ["Sfida la CPU","Due giocatori","Inizia partita","Fatto","Armeria","Archivio"]
	if plaque:
		b.add_theme_font_override("font",DISPLAY if world in ["top","cyberpunk"] else SERIF)
		if world in ["top","cyberpunk"]: b.text=t.to_upper()
		b.icon=null
		b.add_theme_font_size_override("font_size",(25 if world in ["top","cyberpunk"] else 21) if h>=60 else 16)
		if world not in ["top","cyberpunk"]:
			b.add_theme_constant_override("outline_size",1)
			b.add_theme_color_override("font_outline_color",Art.PAPER)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var down=state in ["pressed","hover_pressed"]
		var bg=color.darkened(.13) if down else (color.lightened(.08) if state=="hover" else color)
		var s=_style(bg,radius)
		if quiet and state=="normal": s.bg_color=Color(surface,.18)
		s.set_border_width_all(0 if quiet else 1)
		s.border_color=Color(accent,.24) if not primary else Color.WHITE.lerp(accent,.7)
		s.shadow_size=0 if down or quiet else 3
		s.shadow_offset=Vector2(0,2)
		s.shadow_color=Color(0,0,0,.4)
		if state=="focus":
			s.bg_color=Color.TRANSPARENT
			s.set_border_width_all(2)
			s.border_color=TEXT
			s.shadow_size=0
		if state=="disabled": s.bg_color=surface.darkened(.28)
		if plaque and state not in ["focus","disabled"]:
			b.add_theme_stylebox_override(state,Art.plaque(world,primary or t=="Fatto",down,state=="hover"))
		else:
			b.add_theme_stylebox_override(state,s)
		var suffix="" if state=="normal" else "_"+state
		b.add_theme_color_override("font"+suffix+"_color",MUTED.darkened(.28) if state=="disabled" else (Art.PAPER if plaque else (INK if primary else TEXT)))
		b.add_theme_color_override("icon_"+state+"_color",MUTED.darkened(.4) if state=="disabled" else (INK if primary else accent))
	b.button_down.connect(func():
		if pref("motion",true):
			b.pivot_offset=b.size/2
			b.scale=Vector2(.975,.96))
	b.button_up.connect(func():
		if b.scale!=Vector2.ONE: b.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_property(b,"scale",Vector2.ONE,.13))
	if cb is Callable and cb.is_valid(): b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _icon(parent,id,caption,callback):
	var b=_button(parent,"",callback,false,48,id,true)
	b.tooltip_text=caption
	b.accessibility_name=caption
	b.size_flags_horizontal=SIZE_SHRINK_END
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
	scene_id=world
	if world in Board.SCENES:
		scene_id=pref(world+"_scene","")
		if not Board.SCENES[world].has(scene_id): scene_id=Board.SCENES[world].keys()[0]
	hero=null
	var palette=Showcase.PALETTES[scene_id if world in Board.SCENES else world]
	base=Color(palette[0])
	surface=Color(palette[1])
	accent=Color(palette[2])
	radius=palette[3]
	var bg=TextureRect.new()
	add_child(bg)
	var wash=GradientTexture2D.new()
	wash.width=128
	wash.height=256
	wash.fill=GradientTexture2D.FILL_RADIAL
	wash.fill_from=Vector2(.5,.2)
	wash.fill_to=Vector2(.5,.95)
	wash.gradient=Gradient.new()
	wash.gradient.colors=PackedColorArray([surface,base])
	bg.texture=wash
	if world in Art.WORLDS:
		var paper=Panel.new()
		paper.mouse_filter=MOUSE_FILTER_IGNORE
		paper.add_theme_stylebox_override("panel",Art.cover(world))
		add_child(paper)
		paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if horizontal or mode!="": paper.modulate.a=.56
	bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	column=VBoxContainer.new()
	column.add_theme_constant_override("separation",11)
	add_child(column)
	if pref("motion",true):
		column.modulate.a=.68
		column.create_tween().tween_property(column,"modulate:a",1.0,.13)
	_layout()

func _layout():
	if not is_instance_valid(column): return
	if horizontal!=(size.x>size.y):
		if mode=="": _home()
		else: _match_ui()
		return
	var margin = 20
	if OS.get_name()=="Android":
		var safe = DisplayServer.get_display_safe_area()
		margin=maxi(margin,ceili(safe.position.y*size.y/get_window().size.y)+6)
	var wide = size.x>size.y
	var side = minf(size.x-32, minf(610,size.y-margin-36))
	if mode!="":
		side=minf(side,size.x-370 if wide else size.y-margin-320)
	var width = side + 330 if wide and mode!="" else minf(size.x-32,520)
	if mode=="" and wide: width=minf(size.x-60,1060)
	width=minf(width,size.x-24)
	column.position=Vector2((size.x-width)/2,margin)
	column.size=Vector2(width,size.y-margin-26)
	column.alignment=BoxContainer.ALIGNMENT_CENTER
	if is_instance_valid(board):
		board.custom_minimum_size=Vector2(side,side)
	if is_instance_valid(hero):
		hero.custom_minimum_size.y=clampf(width*.34,240,350) if wide else clampf(size.y-margin-437-save_count*60,205,370)

func _home():
	mode=""
	horizontal=size.x>size.y
	_clear()
	var heading=_row(column)
	var mark=TextureRect.new()
	mark.texture=preload("res://ui/icons/crown.svg")
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size.x=29
	mark.modulate=accent
	heading.add_child(mark)
	var logo=_title(heading,"ULTIMATECHESS" if world in ["top","cyberpunk"] else "UltimateChess",32 if world=="top" else 28)
	logo.add_theme_color_override("font_outline_color",base)
	logo.add_theme_constant_override("outline_size",5)
	logo.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_color",accent)
	_icon(heading,"settings","Opzioni",_settings)
	var visual=column
	var actions=column
	if horizontal:
		var duo=_row(column)
		duo.add_theme_constant_override("separation",36)
		visual=VBoxContainer.new()
		visual.size_flags_horizontal=SIZE_EXPAND_FILL
		duo.add_child(visual)
		actions=VBoxContainer.new()
		actions.alignment=BoxContainer.ALIGNMENT_CENTER
		actions.add_theme_constant_override("separation",14)
		actions.custom_minimum_size.x=365
		duo.add_child(actions)
	hero=Showcase.new(world,scene_id,pref(world+"_tiles","native"),pref("motion",true),false,pref(world+"_depth",true))
	visual.add_child(hero)
	var selector=_row(visual)
	_icon(selector,"chevron-left","Tema precedente",_cycle.bind(-1))
	var captions=VBoxContainer.new()
	captions.size_flags_horizontal=SIZE_EXPAND_FILL
	selector.add_child(captions)
	var name_label=_title(captions,NAMES[THEMES.find(world)],26)
	name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color",accent)
	var subtitle=Board.SCENES.get(world,{}).get(scene_id,"")
	var desc=["Moderno","Marmo","Noce","Ghiaccio"][FINISH.find(pref(world+"_tiles","native"))]
	if pref(world+"_tiles","native")=="native": desc="Scacchiera originale"
	if world in Board.SCENES: desc=subtitle+"   ·   "+desc
	_label(captions,desc,14,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_icon(selector,"chevron-right","Tema successivo",_cycle.bind(1))
	var gap=Control.new()
	gap.custom_minimum_size.y=10
	actions.add_child(gap)
	save_count=0
	for key in ["cpu","local"]:
		if cfg.has_section_key(key,"moves"): save_count=1
	if save_count:
		var saved=_row(actions)
		for key in ["cpu","local"]:
			if cfg.has_section_key(key,"moves"):
				_button(saved,"Riprendi "+("CPU" if key=="cpu" else "locale"),_resume.bind(key),true,57,"play")
	_button(actions,"Sfida la CPU",_cpu_menu,save_count==0,66)
	_button(actions,"Due giocatori",func(): _start("local"),false,62).tooltip_text="Passa il dispositivo a ogni turno"
	var dock=_row(actions)
	_button(dock,"Armeria",_armory,false,54,"shield",true)
	_button(dock,"Archivio",_archive,false,54,"history",true)
	_layout()
	_warm_assets()

func _cycle(delta):
	world=THEMES[posmod(THEMES.find(world)+delta,THEMES.size())]
	save_pref("world",world)
	_home()

func _close():
	if is_instance_valid(popup):
		for child in column.find_children("*","Button",true,false):
			child.focus_mode=FOCUS_ALL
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
	var style=_style(base.lerp(surface,.35),radius+5)
	style.set_border_width_all(1)
	style.border_color=Color(accent,.3)
	if world in Art.WORLDS:
		style=Art.cover(world)
		style.content_margin_left=22
		style.content_margin_right=22
	style.content_margin_top=55 if world=="lotr" else 24
	style.content_margin_bottom=137 if title=="Opzioni" and world in Art.WORLDS else 26
	panel.add_theme_stylebox_override("panel",style)
	var box=VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation",10)
	var line=_row(box)
	if world in Art.WORLDS:
		var spacer=Control.new()
		spacer.custom_minimum_size.x=48
		line.add_child(spacer)
	var heading=_title(line,title.to_upper() if world in ["top","cyberpunk"] else title,32 if world in Art.WORLDS else 24)
	heading.add_theme_constant_override("outline_size",5)
	heading.add_theme_color_override("font_outline_color",base)
	heading.add_theme_color_override("font_color",accent)
	if world in ["top","cyberpunk"] and title in ["Opzioni","Armeria"]:
		heading.add_theme_stylebox_override("normal",Art.plaque(world,true,false,false))
		heading.add_theme_color_override("font_color",Art.PAPER)
		heading.add_theme_constant_override("outline_size",0)
	if world in Art.WORLDS: heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var close=_icon(line,"x","Chiudi",_close)
	close.get_theme_stylebox("normal").bg_color=Color(base,.91)
	if pref("motion",true):
		panel.modulate.a=.78
		panel.create_tween().tween_property(panel,"modulate:a",1.0,.13)
	for child in column.find_children("*","Button",true,false):
		child.focus_mode=FOCUS_NONE
	return box

func _toggle(box,title,key,default_value,callback):
	var active=pref(key,default_value)
	var icons={"training":"gamepad-2","motion":"sparkles","sound":"volume-2","haptic":"vibrate","legal":"eye","pass":"refresh-cw"}
	var b=_button(box,title.to_upper() if world in ["top","cyberpunk"] else title,Callable(),false,53,icons.get(key,""),true)
	if world in ["top","cyberpunk"]:
		b.add_theme_font_override("font",DISPLAY)
		b.add_theme_font_size_override("font_size",21)
	var normal=b.get_theme_stylebox("normal")
	normal.bg_color=Color(base,.58)
	normal.border_width_bottom=1
	normal.set_corner_radius_all(0)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var pill=Panel.new()
	pill.mouse_filter=MOUSE_FILTER_IGNORE
	b.add_child(pill)
	pill.set_anchors_preset(PRESET_CENTER_RIGHT)
	pill.offset_left=-60
	pill.offset_right=-12
	pill.offset_top=-13
	pill.offset_bottom=13
	pill.add_theme_stylebox_override("panel",_style(accent if active else surface.lightened(.18),13))
	var thumb=Panel.new()
	pill.add_child(thumb)
	thumb.mouse_filter=MOUSE_FILTER_IGNORE
	thumb.size=Vector2.ONE*20
	thumb.position=Vector2(25 if active else 3,3)
	thumb.add_theme_stylebox_override("panel",_style(INK if active else TEXT,10))
	b.toggle_mode=true
	b.button_pressed=active
	b.toggled.connect(func(on):
		save_pref(key,on)
		if callback!=_settings:
			callback.call()
			return
		pill.get_theme_stylebox("panel").bg_color=accent if on else surface.lightened(.18)
		thumb.get_theme_stylebox("panel").bg_color=INK if on else TEXT
		var dest=25 if on else 3
		if pref("motion",true):
			thumb.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_property(thumb,"position:x",dest,.14)
		else: thumb.position.x=dest
		if key=="motion" and is_instance_valid(hero):
			hero.set_motion(on)
		if key in ["motion","legal","training"]: _apply_style())
	for state in ["pressed","hover_pressed"]:
		b.add_theme_stylebox_override(state,normal)

func _settings():
	var box=_sheet("Opzioni")
	_toggle(box,"Animazioni","motion",true,_settings)
	_toggle(box,"Suoni","sound",true,_settings)
	_toggle(box,"Vibrazione Android","haptic",true,_settings)
	_toggle(box,"Mosse consentite","legal",true,_settings)
	_toggle(box,"Training · Rischio presa","training",false,_settings)
	_toggle(box,"Rotazione in locale","pass",false,_settings)
	_apply_style()

func _armory():
	var box=_sheet("Armeria")
	var preview=Showcase.new(world,scene_id,pref(world+"_tiles","native"),pref("motion",true),true,pref(world+"_depth",true))
	preview.custom_minimum_size.y=clampf(size.y-655,78,160)
	box.add_child(preview)
	var selector=_row(box)
	var index=THEMES.find(world)
	_icon(selector,"chevron-left","Tema precedente",_equip.bind(THEMES[posmod(index-1,THEMES.size())]))
	_title(selector,NAMES[index],23).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_icon(selector,"chevron-right","Tema successivo",_equip.bind(THEMES[(index+1)%THEMES.size()]))
	var choices=_row(box)
	choices.add_theme_constant_override("separation",1)
	for i in THEMES.size():
		var b=_button(choices,"",_equip.bind(THEMES[i]),world==THEMES[i],46,"",world!=THEMES[i])
		b.icon=load("res://ui/icons/"+EMBLEMS[i]+".svg")
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",23)
		b.tooltip_text=NAMES[i]
		b.accessibility_name=NAMES[i]
		for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
			var skin=b.get_theme_stylebox(state)
			skin.content_margin_left=4
			skin.content_margin_right=4
			b.add_theme_color_override("icon_"+state+"_color",INK if world==THEMES[i] else Color(Showcase.PALETTES[THEMES[i]][2]))
	if world in Board.SCENES:
		_label(box,"Ambientazione",15,MUTED)
		var line=_row(box)
		var opts=Board.SCENES[world]
		for k in opts:
			_button(line,opts[k],_finish.bind("scene",k),scene_id==k,46)
		_toggle(box,"Prospettiva 2.5D",world+"_depth",true,_update_armory)
	_label(box,"Materiale",15,MUTED)
	var row=_row(box)
	for i in FINISH.size():
		var m=FINISH[i]
		var b=_button(row,["Base","Marmo","Noce","Ghiaccio"][i],_finish.bind("tiles",m),pref(world+"_tiles","native")==m,72)
		b.icon=Art.swatch(m,Board.PAIRS[scene_id])
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",64)
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			b.add_theme_color_override("icon_"+state+"_color",Color.WHITE)
			var skin=b.get_theme_stylebox(state)
			skin.content_margin_left=4
			skin.content_margin_right=4
		b.add_theme_font_size_override("font_size",14)
	_button(box,"Fatto",_close,false,48,"check",true)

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
	_label(box,"Il tuo colore",15,MUTED)
	var line=_row(box)
	for side in [true,false]:
		var b=_button(line,"Bianco" if side else "Nero",func(): human_white=side; save_pref("white",side); _cpu_menu(),side==human_white)
		var portrait=load(Board.art_path(world,pref(world+"_depth",true))+("wk.png" if side else "bk.png"))
		if Board.animated_set(world,pref(world+"_depth",true)):
			var single=AtlasTexture.new()
			single.atlas=portrait
			single.region=Rect2(0,0,portrait.get_width()/8,portrait.get_height())
			portrait=single
		b.icon=portrait
		b.add_theme_constant_override("icon_max_width",34)
		for state in ["normal","pressed","hover","focus","hover_pressed"]:
			b.add_theme_color_override("icon_"+state+"_color",Color.WHITE)
	_label(box,"Livello",15,MUTED)
	for i in 4:
		var b=_button(box,LEVELS[i],func(): level=i; save_pref("level",i); _cpu_menu(),false,50,"check" if level==i else "",level!=i)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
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
		var title="CPU" if item.mode=="cpu" else "Locale"
		var b=_button(list,title+"   ·   "+item.result+"      "+item.date.left(10),_open_record.bind(item),false,58,"play")
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT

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
	_icon(header,"house","Home",_home)
	var caption=_title(header,NAMES[THEMES.find(world)],20)
	if horizontal: caption.add_theme_font_size_override("font_size",16)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_icon(header,"shield","Armeria",_armory)
	_icon(header,"settings","Opzioni",_settings)
	status=_label(controls,"",21,accent)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if controls==column: column.add_child(board)
	log_line=_label(controls,"",15,MUTED)
	log_line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions=_row(controls)
	undo_btn=null
	tip_btn=null
	if mode=="replay":
		_button(actions,"Indietro",_step.bind(-1))
		_button(actions,"Avanti",_step.bind(1),true)
	else:
		undo_btn=_button(actions,"Annulla",_undo)
		tip_btn=_button(actions,"Aiuto",_think.bind(true),true)
	_button(actions,"Ruota",_rotate)
	var extra=_row(controls)
	_button(extra,"Copia PGN",_copy,false,48,"copy",true)
	if mode!="replay": _button(extra,"Partita",_match_menu,false,48,"menu",true)
	else: _button(extra,"Archivio",_archive,false,48,"history",true)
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
	board.training=pref("training",false)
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
	var ep_capture=game.ep>=0 and Rules.idx(u.substr(2))==game.ep and game.piece(u.left(2)).to_lower()=="p"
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
	if ep_capture: log_line.text="Presa en passant  ·  "+u.left(2)+" → "+u.substr(2,2)+"  ·  catturato in "+u[2]+u[1]

func _refresh(animate=false):
	board.position_fen(game.fen(),flip,moves.back() if moves else "",animate)
	var turn="Bianco" if game.white else "Nero"
	status.text="Muove il "+turn+("   ·   Scacco!" if game.in_check() else "")
	log_line.text="  ".join(notation.slice(maxi(0,notation.size()-7))) if notation else ("CPU  ·  "+LEVELS[level] if mode=="cpu" else "Due giocatori")
	board.interactive=not waiting and ended==""
	undo_btn.disabled=moves.is_empty() or ended!="" or (mode=="cpu" and not human_white and moves.size()==1)
	tip_btn.disabled=waiting or ended!=""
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
	tip_btn.disabled=true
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
		tip_btn.disabled=false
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
