extends SceneTree
# Original 3x4 sheets. Work offline so Android only needs a texture lookup.
const ROLES=["k","q","b","n","r","p"]
func _initialize():
	for neon in [false,true]:
		var folder="res://sprites/"+("cyberpunk" if neon else "forest")+"/"
		DirAccess.make_dir_recursive_absolute(folder)
		var art=Image.load_from_file("res://tests/art/"+("bots" if neon else "trees")+".png")
		art.convert(Image.FORMAT_RGBA8)
		var rows=[0,370,707,1096,1448] if neon else [0,361,702,1080,1448]
		for i in 12:
			var r=i/3
			var x=[0,382,730,1086]
			var j=i%3
			var tile=art.get_region(Rect2i(x[j],rows[r],x[j+1]-x[j],rows[r+1]-rows[r]))
			var box=Rect2i()
			for y in tile.get_height():
				for u in tile.get_width():
					if tile.get_pixel(u,y).a<.65: continue
					if not box.has_area(): box=Rect2i(u,y,1,1)
					else: box=box.expand(Vector2i(u,y))
			var clean=tile.get_region(box.grow(1))
			clean.resize(mini(120,roundi(117.0*clean.get_width()/clean.get_height())),117,Image.INTERPOLATE_LANCZOS)
			var base=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
			base.blit_rect(clean,Rect2i(Vector2i.ZERO,clean.get_size()),Vector2i((128-clean.get_width())/2,7))
			var sheet=animate(base,ROLES[i%6],neon,i<6)
			if sheet.save_png(folder+("w" if i<6 else "b")+ROLES[i%6]+".png")!=OK:
				quit(1)
				return
	quit()

func animate(base,role,neon,white):
	var sheet=Image.create_empty(1024,128,false,Image.FORMAT_RGBA8)
	for frame in 8:
		var t=TAU*frame/8
		for y in 128:
			var top=1-smoothstep(42,105,y)
			var wave=sin(t-y*.07)
			for x in 128:
				var d=Vector2(.9*top*sin(t),1.85*top*cos(t))
				if role=="r": d=Vector2.ZERO
				if role=="n": d.y+=top*3.4*cos(t)*(1-smoothstep(18,73,x))
				if role=="k" and neon and y<32: d.y+=2*sin(t)
				if not neon:
					var wind=smoothstep(22,51,abs(x-64))*(1-smoothstep(78,108,y))
					d.x+=wind*wave*2.7
					if role=="p": d.x+=2.6*wave*(1-smoothstep(14,46,y))
				var c=base.get_pixel(clampi(x-roundi(d.x),0,127),clampi(y-roundi(d.y),0,127))
				if c.a<.14: continue
				if neon and c.s>.45 and c.b>.43:
					c=c.lerp(Color("bfffff" if white else "ffc4fb"),.19+.19*sin(t*2)+.32*maxf(0,1-absf(y-frame*15)/12))
				elif not neon and c.r>.66 and c.b<.35:
					c=c.lerp(Color("fffdad"),.36*maxf(0,sin(t+.035*y)))
				sheet.set_pixel(frame*128+x,y,c)
	return sheet
