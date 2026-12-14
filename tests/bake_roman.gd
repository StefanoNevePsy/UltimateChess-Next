extends SceneTree
# Offline pixel animation. Each region moves independently; pedestals stay anchored.
const SIZE = 128
const ROLES = ["k","q","b","n","r","p"]

func _initialize():
	var source=Image.load_from_file("res://tests/art/legions.png")
	assert(source.get_size()==Vector2i(1086,1448))
	DirAccess.make_dir_recursive_absolute("res://sprites/roman")
	for index in 12:
		var role=ROLES[index%6]
		var row=index/3
		var cell=source.get_region(Rect2i((index%3)*362,[0,363,716,1087][row],362,[357,346,365,351][row]))
		cell.resize(122,120,Image.INTERPOLATE_LANCZOS)
		var base=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
		base.blit_rect(cell,Rect2i(0,0,122,120),Vector2i([0,3,7][index%3],5))
		var sheet=Image.create_empty(SIZE*8,SIZE,false,Image.FORMAT_RGBA8)
		for frame in 8:
			var t=TAU*frame/8.0
			for y in SIZE:
				for x in SIZE:
					var f=offset(role,x,y,t)
					var sx=clampi(x-roundi(f.x),0,SIZE-1)
					var sy=clampi(y-roundi(f.y),0,SIZE-1)
					var col=base.get_pixel(sx,sy)
					if col.a<.12: continue
					sheet.set_pixel(frame*SIZE+x,y,col)
		var name=("w" if index<6 else "b")+role
		if sheet.save_png("res://sprites/roman/"+name+".png")!=OK:
			quit(1)
			return
	quit()

func offset(role:String,x:float,y:float,t:float)->Vector2:
	if y>=110: return Vector2.ZERO
	var upper=1.0-smoothstep(42,110,y)
	var drift=sin(t-y*.06)
	var d=Vector2(0,upper*1.35*sin(t))
	match role:
		"r":
			var cloth=smoothstep(31,83,y)*(1-smoothstep(88,100,y))*smoothstep(37,49,x)*(1-smoothstep(79,92,x))
			d=Vector2(2*drift,2*sin(t+x*.12))*cloth
		"n":
			d+=Vector2(1.7*upper*drift,3*sin(t)*smoothstep(60,106,x)*upper)
			d.x+=3.5*drift*(1-smoothstep(23,51,x))
		"b":
			var fire=smoothstep(76,92,x)*(1-smoothstep(12,37,y))
			d+=Vector2(3.2*sin(2*t+y*.14),3*cos(3*t+x*.12))*fire
		"p":
			d.x+=3.4*drift*(1-smoothstep(12,38,y))
			d.y-=2.2*sin(t+.6)*smoothstep(60,79,x)*smoothstep(39,60,y)
		"k","q":
			var cloth=smoothstep(52,88,y)*smoothstep(24,49,absf(x-64))
			d.x+=cloth*3.1*drift
			if role=="q": d.y+=2.6*cos(t)*smoothstep(82,106,x)
			else: d.y+=1.9*sin(t)*clampf((40-x)/14,0,1)
	return d
