extends SceneTree
# Original illustrations, normalized to square frames with anchored feet.
const ROLES=["k","q","b","n","r","p"]
const CUTS={
	"fantasy":[[0,380,710,1086],[0,377,693,1086,1448]],
	"antique":[[0,364,717,1086],[0,360,715,1084,1448]],
	"sketch":[[0,369,710,1086],[0,372,717,1093,1448]]
}

func _initialize():
	for theme in CUTS:
		var folder="res://sprites/"+theme+"/"
		DirAccess.make_dir_recursive_absolute(folder)
		var art=Image.load_from_file("res://tests/art/"+theme+".png")
		art.convert(Image.FORMAT_RGBA8)
		var cols=CUTS[theme][0]
		var rows=CUTS[theme][1]
		for i in 12:
			var r=i/3
			var j=i%3
			var cell=art.get_region(Rect2i(cols[j],rows[r],cols[j+1]-cols[j],rows[r+1]-rows[r]))
			var mask=cell.duplicate()
			for y in mask.get_height():
				for x in mask.get_width():
					if mask.get_pixel(x,y).a<.65: mask.set_pixel(x,y,Color.TRANSPARENT)
			var clean=cell.get_region(mask.get_used_rect().grow(1))
			var factor=116.0/maxi(clean.get_width(),clean.get_height())
			clean.resize(roundi(clean.get_width()*factor),roundi(clean.get_height()*factor),Image.INTERPOLATE_LANCZOS)
			var base=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
			base.blit_rect(clean,Rect2i(Vector2i.ZERO,clean.get_size()),Vector2i((128-clean.get_width())/2,124-clean.get_height()))
			var sheet=animate(base,ROLES[i%6],theme,i<6)
			if sheet.save_png(folder+("w" if i<6 else "b")+ROLES[i%6]+".png")!=OK:
				quit(1)
				return
	quit()

func animate(base,role,theme,white):
	var gear={"r":Vector2(64,85),"k":Vector2(70,96),"p":Vector2(61,84),"n":Vector2(73,88),"q":Vector2(68,88),"b":Vector2(99,47)}[role]
	var sheet=Image.create_empty(1024,128,false,Image.FORMAT_RGBA8)
	for frame in 8:
		var t=TAU*frame/8
		for y in 128:
			var top=1-smoothstep(42,105,y)
			for x in 128:
				var d=Vector2(1.5*top*sin(t),1.6*top*cos(t))
				if role=="r": d=Vector2.ZERO
				if role=="n": d.y+=top*3.4*cos(t)*(1-smoothstep(18,73,x))
				match theme:
					"fantasy":
						var wing=smoothstep(28,51,abs(x-64))*smoothstep(20,46,y)*(1-smoothstep(86,105,y))
						d.y+=wing*6*sin(t)
						d.x+=(x-64)*.05*wing*cos(t)
					"antique":
						var local=Vector2(x,y)-gear
						var radius=12 if role in ["r","n"] else 8
						if local.length()<radius: d=local-local.rotated(.5*sin(t))
					"sketch":
						d.x+=1.2*sin(y*.16+t*2)*(1-smoothstep(84,109,y))
						d.y+=top*1.6*sin(t+x*.05)
				var c=base.get_pixel(clampi(x-roundi(d.x),0,127),clampi(y-roundi(d.y),0,127))
				if c.a<.14: continue
				if theme=="fantasy" and c.s>.5 and c.v>.55 and ((white and c.b>c.r) or (not white and c.r>c.b)):
					c=c.lerp(Color("adeaff" if white else "ff9167"),.24*(1+sin(t+y*.05)))
				elif theme=="antique" and c.v>.5:
					c=c.lightened(.23*maxf(0,1-absf(x+y*.4-frame*22)/11))
				sheet.set_pixel(frame*128+x,y,c)
	return sheet
