extends SceneTree
# Original illustrations, animated offline around anchored plinths.
func _initialize():
	DirAccess.make_dir_recursive_absolute("res://sprites/lotr")
	for side in ["w","b"]:
		for role in ["p","n","r","b","k","q"]:
			var id=side+role
			var art=Image.load_from_file("res://pieces/lotr/"+id+".png")
			art.convert(Image.FORMAT_RGBA8)
			var w=art.get_width()
			var frames=Image.create_empty(w*8,240,false,Image.FORMAT_RGBA8)
			for i in 8:
				var t=i*TAU/8
				for y in 240:
					var upper=1-smoothstep(60,194,y)
					var wave=sin(t-y*.039)
					for x in w:
						var u=float(x)/w
						var d=Vector2(1.7*upper*sin(t),-4.1*upper*(.5-.5*cos(t)))
						var shine=0.0
						match role:
							"p":
								d.y+=smoothstep(74,114,y)*upper*4.4*sin(t)
								d.x+=upper*1.6*wave
								if abs(u-.5)<.055 and y>105 and y<149:
									shine=.72*maxf(0,1-absf(y-108-i*7)/9)
							"n":
								d.y+=upper*(1-u)*7*sin(t)
								d.x+=wave*smoothstep(.72,.93,u)*3
							"r":
								d=Vector2.ZERO
								if Vector2((u-.5)*w,y-120).length()<51:
									shine=(.5-.5*cos(t))*.55
							"b":
								d.x+=4*wave*(1-smoothstep(14,58,y))*(1-smoothstep(.2,.35,u))
								if Vector2(x-25,y-(40 if side=="w" else 27)).length()<15:
									shine=.38+.32*sin(3*t)
							"k","q":
								d.x+=wave*4*smoothstep(.23,.41,absf(u-.5))*smoothstep(58,125,y)*(1-smoothstep(176,209,y))
								if absf(u-.5)<.13 and y>9 and y<36: shine=.45*maxf(0,sin(t))
						var c=art.get_pixel(clampi(x-roundi(d.x),0,w-1),clampi(y-roundi(d.y),0,239))
						if shine>0 and c.a>.6 and c.v>.26:
							c=c.lerp(Color("fffdcb" if side=="w" else "ff551d"),shine)
						frames.set_pixel(w*i+x,y,c)
			frames.resize(roundi(w*.75)*8,180,Image.INTERPOLATE_LANCZOS)
			if frames.save_png("res://sprites/lotr/"+id+".png")!=OK:
				quit(1)
				return
	quit()
