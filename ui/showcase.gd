extends Control

# Backdrop, raised playing surface, characters and lighting share one palette.
const PALETTES = {
	"top":["0c1416","203034","ffd033",5],
	"trench":["141911","303823","ffda50",5],
	"lotr":["0b1321","202e42","f4ce90",10],
	"forge":["190f10","422526","ffb277",8],
	"roman":["1c1014","48252a","f6ca83",4],
	"forum":["201012","502329","ffce80",4],
	"palatine":["100f21","302642","ddc4ff",4],
	"modern":["111a28","283753","abcfff",20],
	"sketch":["1a1918","383431","f2ddbc",7],
	"antique":["1d120e","482b1d","f6bf7c",9],
	"forest":["0b1915","183a2d","bfde91",17],
	"fantasy":["171121","372746","d9b7ff",8],
	"cyberpunk":["100e21","30234e","58f6fe",3]
}
const Board = preload("res://board.gd")
var world:String
var accent:Color
var ground:Color
var colors:Array
var vista:Texture2D
var figures=[]
var glow:GradientTexture2D
var fade:GradientTexture2D
var time=0.0
var frame=0
var mini=false
var sky_time=0.0

func set_motion(enabled:bool):
	set_process(enabled and (world in Board.SCENES or world in ["forest","cyberpunk"]))

func _init(key,scene,surface,motion,compact=false):
	world=key
	if world in ["top","roman"]: texture_filter=TEXTURE_FILTER_NEAREST
	mini=compact
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	var id=scene if key in Board.SCENES else key
	var palette=PALETTES[id]
	ground=Color(palette[0])
	accent=Color(palette[2])
	colors=Board.PAIRS.get(surface,Board.PAIRS[id])
	if key in Board.SCENES:
		vista=load("res://scenes/"+scene+".webp")
	for code in ["wn","bn","wk","bk"]:
		figures.append(load(Board.art_path(key)+code+".png"))
	glow=GradientTexture2D.new()
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1,.5)
	glow.gradient=Gradient.new()
	glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	fade=GradientTexture2D.new()
	fade.fill_to=Vector2(0,1)
	fade.gradient=Gradient.new()
	fade.gradient.offsets=PackedFloat32Array([0,.27,.68,1])
	fade.gradient.colors=PackedColorArray([Color(ground,.07),Color(ground,.05),Color(ground,.48),ground])
	set_motion(motion)

func _process(delta):
	time+=delta
	if world in ["forest","cyberpunk"]:
		if time>=.05:
			sky_time+=time
			time=0.0
			queue_redraw()
		return
	if time>=(.18 if mini else .12):
		time=0.0
		frame=(frame+1)%8
		queue_redraw()

func _glow(p:Vector2,extent:Vector2,col:Color):
	draw_texture_rect(glow,Rect2(p-extent*.5,extent),false,col)

func _draw():
	var w=size.x
	var h=size.y
	if w<1 or h<1:return
	var area=Rect2(Vector2.ZERO,size)
	draw_rect(area,ground)
	if vista:
		var dim=vista.get_size()
		var crop=minf(1,h/w)
		if world=="roman": crop=minf(.49,crop)
		draw_texture_rect_region(vista,area,Rect2(0,0,dim.x,dim.y*crop))
	else:
		_glow(Vector2(w*.5,h*.45),Vector2(w*1.35,h*1.6),Color(accent,.24))
		for rad in [.31,.33,.51]:
			draw_arc(Vector2(w*.5,h*.5),h*rad,0,TAU,92,Color(accent,.32),1,true)
		_scenery(w,h)
	draw_texture_rect(fade,area,false)
	for row in 4:
		var y1=h*(.59+.066*row+.009*row*row)
		var y2=h*(.59+.066*(row+1)+.009*(row+1)*(row+1))
		for file in range(-5,5):
			var a=w*(.11+.018*row)
			var b=a+w*.018
			var x=w/2+file*a
			var xx=w/2+file*b
			var points=PackedVector2Array([Vector2(x,y1),Vector2(x+a,y1),Vector2(xx+b,y2),Vector2(xx,y2)])
			draw_colored_polygon(points,Color(Color(colors[(row+file)&1]),.32))
	draw_line(Vector2(0,h*.59),Vector2(w,h*.59),Color(accent,.48),1,true)
	draw_texture_rect(fade,area,false,Color(1,1,1,.75))
	var span=minf(w,h*2.15)
	for i in [0,1,3,2]:
		var height=minf(h,span*.66)*[.38,.38,.72,.70][i]
		if not vista: height=minf(height,span*(.19 if i<2 else .28))
		var at=Vector2(w*.5+span*[-.38,.38,-.16,.155][i],h*[.70,.70,.873,.84][i])
		var tex=figures[i]
		var src=Rect2(Vector2.ZERO,tex.get_size())
		if world in Board.SCENES:
			var cell=tex.get_width()/8
			src=Rect2(cell*((frame+i)%8),0,cell,tex.get_height())
		var extent=Vector2(height*src.size.x/src.size.y,height)
		var rect=Rect2(at-Vector2(extent.x*.5,height),extent)
		_glow(at,Vector2(height*.97,height*.19),Color(0,0,0,.98))
		_glow(at-Vector2(0,height*.4),Vector2(height*.92,height*1.3),Color(accent,.22))
		if world=="roman" and i%2==1:
			rect.size.x=-rect.size.x
		draw_texture_rect_region(tex,rect,src,Color.WHITE if i>1 else Color(.77,.8,.82))
		if i==2 and world=="top":
			_glow(rect.position+extent*Vector2(.71,.2),Vector2.ONE*height*.43,Color(1,.65,.1,.38+.1*cos(frame)))

	if world=="roman":
		draw_rect(area.grow(-1),Color(accent,.6),false,2)
		for corner in [Vector2.ZERO,Vector2(w,0),Vector2(0,h),Vector2(w,h)]:
			var axis=Vector2(1 if corner.x==0 else -1,1 if corner.y==0 else -1)
			var path=PackedVector2Array()
			for point in [Vector2(3,29),Vector2(3,3),Vector2(21,3),Vector2(21,19),Vector2(10,19),Vector2(10,10),Vector2(15,10)]:
				path.append(corner+axis*point)
			draw_polyline(path,ground,4)
			draw_polyline(path,accent,2)

func _scenery(w,h):
	var rng=RandomNumberGenerator.new()
	rng.seed=42
	match world:
		"forest":
			var moon=Vector2(w*.63,h*.16)
			_glow(moon,Vector2.ONE*h*.68,Color("d9efa845"))
			draw_circle(moon,h*.095,Color("e9f4b8"),true,-1,true)
			draw_circle(moon+Vector2(h*.033,-h*.017),h*.085,Color("27443e"),true,-1,true)
			for j in 35:
				var a=Vector2(rng.randf()*w,rng.randf()*h*.31)
				draw_circle(a,1,Color(accent,.48+.35*sin(sky_time+j)))
			for layer in 3:
				for j in 35:
					var x=w*j/34.0
					var height=h*rng.randf_range(.15,.55)*(1.0-layer*.21)*(.65+.35*smoothstep(.03,.24,absf(x/w-.63)))
					var col=ground.lerp(accent,.135-layer*.06)
					for i in 3:
						var y=h*.64-height*(1-i*.22)
						var half=height*(.13+i*.04)
						draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x-half,y+height*.56),Vector2(x+half,y+height*.56)]),col)
			for j in 24:
				var phase=sky_time*.82+j*4.3
				var mote=Vector2(w*(rng.randf()+.04*sin(phase)),h*(rng.randf_range(.27,.64)+.05*cos(phase*.72)))
				var power=.55+.44*sin(phase*1.6)
				_glow(mote,Vector2.ONE*22,Color(.73,1,.25,power*.46))
				draw_circle(mote,1.8,Color(.95,1,.65,power),true,-1,true)
		"roman","fantasy":
			for x in [.07,.22,.78,.93]:
				var shaft=w*.06
				var top=h*(.12 if world=="roman" else .23)
				draw_rect(Rect2(w*x-shaft/2,top,shaft,h*.6),ground)
				for i in 4:
					var line=w*x-shaft*.4+i*shaft*.26
					draw_line(Vector2(line,top),Vector2(line,h*.62),Color(accent,.22),1.5)
				draw_rect(Rect2(w*x-shaft*.7,top,shaft*1.4,h*.024),Color(accent,.53))
				if world=="fantasy":
					draw_colored_polygon(PackedVector2Array([Vector2(x*w,0),Vector2(x*w-shaft*.55,top),Vector2(x*w+shaft*.55,top)]),ground)
		"cyberpunk":
			var sun=Vector2(w*.46,h*.29)
			var radius=h*.22
			_glow(sun,Vector2.ONE*radius*3.1,Color("fa208d77"))
			for band in 24:
				var y=band/12.0-1+.04
				var dx=radius*sqrt(1-y*y)
				var color=Color("ffbb65").lerp(Color("ff248c"),band/24.0)
				draw_line(sun+Vector2(-dx,y*radius),sun+Vector2(dx,y*radius),color,radius*(.086-band*.0019),true)
			for j in 26:
				var x=w*j/26.0
				var y=h*rng.randf_range(.12,.48)
				draw_rect(Rect2(x,y,w/24,h*.65-y),ground)
				draw_line(Vector2(x,y),Vector2(x,h*.6),Color(accent,.36),1)
				for level in 8:
					if rng.randf()>.6: draw_rect(Rect2(x+2,y+level*7,w*.02,2),Color("ea55b699"))
			for j in 42:
				var drop=Vector2(rng.randf()*w,h*.62*fposmod(rng.randf()+sky_time*rng.randf_range(.4,.96),1))
				draw_line(drop,drop+Vector2(-2,9),Color(accent,.33),1,true)
			for j in 3:
				var tip=Vector2(w*fposmod(sky_time*.16+j*.37,1),h*(.09+j*.06))
				draw_line(tip-Vector2(22,0),tip,Color("fb518d"),2,true)
				_glow(tip,Vector2(35,12),Color("ff2ba6"))
				draw_circle(tip,2,Color.WHITE)
		"sketch","antique","modern":
			var step=8 if world=="sketch" else 15
			for y in range(0,int(h*.62),step):
				var line=PackedVector2Array()
				for i in 61:
					line.append(Vector2(w*i/60.0,y+(sin(i*.18+y*.03)*8 if world=="antique" else 0)))
				draw_polyline(line,Color(accent,.12),1,true)
				if world=="modern":
					draw_line(Vector2(y*3,0),Vector2(y*3-h*.5,h*.62),Color(accent,.12),1,true)
