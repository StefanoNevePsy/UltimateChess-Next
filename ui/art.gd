extends RefCounted

const WORLDS = ["roman","lotr","top","forest","cyberpunk","fantasy","antique","sketch"]
const FOLIOS = preload("res://ui/folios.webp")
const PLATES = preload("res://ui/plates.webp")
const PLATE_ROWS = [Vector2(1,224),Vector2(230,423),Vector2(427,623),Vector2(629,837),Vector2(843,1037),Vector2(1045,1250)]
const WILD = preload("res://ui/wild.webp")
const COVERS = preload("res://ui/covers.webp")
const BARS = preload("res://ui/bars.webp")
const PAPER = Color("22170e")
const ROWS = [Vector2(25,224),Vector2(229,428),Vector2(435,632),Vector2(636,825),Vector2(830,1038),Vector2(1040,1254)]
const COLS = [Vector2(0,512),Vector2(513,1024),Vector2(1025,1536)]

static func cover(world:String) -> StyleBoxTexture:
	var skin=StyleBoxTexture.new()
	var i=WORLDS.find(world)
	if i<COLS.size() or i>=5:
		var bounds=COLS[i-5 if i>=5 else i]
		skin.texture=FOLIOS if i>=5 else COVERS
		skin.region_rect=Rect2(bounds.x,0,bounds.y-bounds.x,skin.texture.get_height())
	else:
		skin.texture=WILD
		var half=WILD.get_width()/2
		skin.region_rect=Rect2((i-3)*half+1,0,half-2,WILD.get_height())
	for side in 4: skin.set_texture_margin(side,12)
	skin.set_content_margin_all(0)
	return skin

const WILD_BARS = preload("res://ui/wildbars.webp")
const WILD_ROWS = [Vector2(18,315),Vector2(333,615),Vector2(636,919),Vector2(941,1226)]

static func plaque(world:String,primary:bool,down:bool,hover:bool) -> StyleBoxTexture:
	var i=WORLDS.find(world)
	var group=2 if i>=5 else (1 if i>=3 else 0)
	var row=[ROWS,WILD_ROWS,PLATE_ROWS][group][2*(i-[0,3,5][group])+int(not primary)]
	var skin=StyleBoxTexture.new()
	skin.texture=[BARS,WILD_BARS,PLATES][group]
	skin.region_rect=Rect2(0,row.x,skin.texture.get_width(),row.y-row.x)
	skin.modulate_color=Color(.81,.75,.66) if down else (Color(1.09,1.09,1.09) if hover else Color.WHITE)
	skin.set_content_margin_all(4)
	return skin

static var samples={}
static func swatch(key:String,pair:Array) -> Texture2D:
	var id=key+str(pair)
	if samples.has(id): return samples[id]
	var img=Image.create_empty(128,40,false,Image.FORMAT_RGBA8)
	var rng=RandomNumberGenerator.new()
	rng.seed=1804
	for y in 40:
		for x in 128:
			var u=x+y*.7+3*sin(.17*y+.05*x)+2*sin(y*.3)
			var col=Color(pair[(x/32+y/20)%2])
			match key:
				"marble":
					col=Color("f1e7d8").lerp(Color("7f7570"),pow(abs(sin(u*.074)),48)*.7)
				"walnut":
					col=Color("693119").lerp(Color("da9551"),.42+.18*sin(y*.6+x*.04)+.25*sin(y*2+sin(x*.07)*2))
				"ice":
					col=Color("5296bd").lerp(Color("d4fbff"),.55+.35*sin(u*.1)+.1*cos(x*.21-y*.4))
			col.a=1
			img.set_pixel(x,y,col.lightened(rng.randf_range(-.12,.12)))
	samples[id]=ImageTexture.create_from_image(img)
	return samples[id]
