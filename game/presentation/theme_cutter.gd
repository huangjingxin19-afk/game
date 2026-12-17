extends RefCounted
## Pixel stamps. The trap never changes the grid or advances a separate timer.
const COLORS := {
	"k":"594335","x":"a4724d","D":"785047",
	"g":"41654b","l":"83b765","h":"c9e788","s":"599666",
	"r":"934944","t":"ed7766","p":"ffab58","w":"fff9d9",
	"b":"435180","i":"7c7ac0","u":"99cfe4","a":"d7f3f4","v":"625389",
	"f":"e8839d","d":"ab547e","n":"ffbfbb","o":"ffe0bc","y":"ffd467",
	"c":"c1bde9","e":"faf8ff","z":"8b93cf","j":"66558c","q":"ad733d"
}
# The split in a coral seal means this cell removes paper, in all themes.
const SEAL := [
	"..rrrrrr..",
	".rwwwtwwr.",
	"rtwwwtwwtr",
	"rtwwtwwwtr",
	"rtwwwtwwtr",
	"rtwwtwwwtr",
	".rwwtwwwr.",
	"..rrrrrr.."]
const RING := [
	"......kkkkkkkk......",
	"....kkxxxxxxxxkk....",
	"...kxxkkkkkkkkxxk...",
	"..kxkk........kkxk..",
	".kxk............kxk.",
	".kxk............kxk.",
	"kxk..............kxk",
	"kxk..............kxk",
	"kxk.....rrrr.....kxk",
	"kxk....rtwwtr....kxk",
	"kxk....rrtptr....kxk",
	"kxk.....rrrr.....kxk",
	".kxk............kxk.",
	".kxk............kxk.",
	"..kxkk........kkxk..",
	"...kxxkkkkkkkkxxk...",
	"....kkxxxxxxxxkk....",
	"......kkkkkkkk......"]
const TOP := [
	"......kkkkkkkk......",
	"....kkwwwwwwwokk....",
	"..kkwwoxxxxxxoookk..",
	".kooxxxkkkkkkxxxook.",
	"kxxkkkwwwwkkwwwwkxxk",
	"kkwwwkkwwkkkkwwkkwwk",
	"..kwk..ww....ww..kk.",
	"...k...kk....kk....."]
const LOWER := [
	"....ww...ww...ww....",
	"k..wwww.wwww.wwww..k",
	"kwwwwwwwwwwwwwwwwwwk",
	"kookkkkkkkkkkkkkkook",
	".kwwwwoooooooowwwwk.",
	"..kxxwwwwwwwwwwxxk..",
	"...kkxxxxxxxxxxkk...",
	".....kkkkkkkkkk....."]
const PIN := [".kkk.","kwwwk","kwyyk","kyyqk",".kkk."]
const MOSS := ["ggg....","ghlgg.g","glhhggg",".gslllg","..gggg."]
const FAN := [
	".......bbb..bbb.......",
	"....bbboonbbnoobbb....",
	"..bbnnboonbbnoobnnbb..",
	".boonnnfonnnnonfnnoob.",
	".bonbonfonffnofnobnob.",
	"boonfonfnfddfnfnofnoob",
	"bonnffnfdfddfdfnffnnob",
	"bnnnffddddddddddffnnnb",
	".bffddvvvvvvvvvvddffb.",
	".bddvvbbbbbbbbbbvvddb.",
	"..bvvbbbbbbbbbbbbvvb..",
	"...bbbbbbbbbbbbbbbb..."]
const SHELL := [
	".bb................bb.",
	"baabbb..........bbbaab",
	"buuaaabbbbbbbbbbaaauub",
	".buuuaaaaaaaaaaaauuub.",
	"..biuuuuauuuuauuuuib..",
	"...bbiiuuuuuuuuiibb...",
	".....bbbiiiiiibbb.....",
	"........bbbbbb........"]
const CLOUD := [
	".........jjjjj........",
	".......jjeeeeejj......",
	"......jeeeeeeeeej.....",
	"....jjjeaaeecceej.....",
	"...jeeeaaaacccccejj...",
	"..jeeeeeccccccceeeej..",
	"..jeecccccccccceeeeej.",
	".jjcccczzcccccccceeej.",
	"jecccczzzzzzcccccccccj",
	"jecczzzzzzzzzzzzcccccj",
	"jcczzzzzzizzzzzzzzcczj",
	".jzzzziiiiiiiizzzzzij.",
	"..jjiiijjjjjjjiiiijj..",
	"....jjj.......jjjj...."]
const BOLT := [
	"....qqqqq",
	"...qwwwyq",
	"..qwwwyq.",
	".qwwyyq..",
	"qwwyyyyyq",
	"qqqqyyqq.",
	"...qyq...",
	"..qyq....",
	".qqq....."]
static var cache := {}


static func stamp(image: Image, rows: Array, x: int, y: int) -> void:
	for j in rows.size():
		for i in rows[j].length():
			var key: String = rows[j][i]
			if key != ".":
				image.set_pixel(i+x,j+y,Color(COLORS[key]))


static func sprite(id: String, frame: int) -> Texture2D:
	var key := id + str(frame)
	if cache.has(key):
		return cache[key]
	var img := Image.create(24,24,false,Image.FORMAT_RGBA8)
	match id:
		"forest":
			stamp(img,RING,2,3)
			stamp(img,["..DDDDDDDDDDDD..",".DDDDDDDDDDDDDD.","DDDDDDDDDDDDDDDD",
				"DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD",
				"DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD",
				".DDDDDDDDDDDDDD.","..DDDDDDDDDDDD.."],4,6)
			stamp(img,TOP,2,1+2*frame)
			stamp(img,LOWER,2,15-2*frame)
			stamp(img,PIN,0,10)
			stamp(img,PIN,19,10)
			stamp(img,MOSS,1,17)
			stamp(img,["...gg",".gglg","glhlg","gggg."],18,3)
		"ocean":
			stamp(img,FAN,1,2+frame*3)
			stamp(img,SHELL,1,13-frame)
		"sky":
			stamp(img,CLOUD,1,1+frame)
			if frame == 2:
				stamp(img,[".......yyyyyy","......ywwwwy.","..w..ywwwyy..","..w.ywwwyy...","wwwywwwwwwwy.","..w.yyywwwy..","..w...ywwy...",".....ywwy..w.","....ywwy..www","...ywy.....w.","..yy........."],5,11)
			else:
				stamp(img,BOLT,7,13-frame)
	# The jaws cover the seal during the bite. Keep the lightning visible below it.
	if frame == 0:
		stamp(img,SEAL,7,5 if id == "sky" else 8)
	var texture := ImageTexture.create_from_image(img)
	cache[key] = texture
	return texture


static func draw(board: Control, cell: Vector2i, phase := 0.0, paper := -1) -> void:
	# Plain paper levels share the forest clasp without changing their background.
	var id: String = "forest" if board.stage_art.id == "default" else board.stage_art.id
	var center: Vector2 = board._center(cell)
	var tile: float = board.tile()
	var closing := smoothstep(0.05,0.42,phase) * (1.0-smoothstep(0.62,1.0,phase))
	var size := roundf(tile * 0.89)
	var rect := Rect2((center-Vector2.ONE*size/2).round(),Vector2.ONE*size)
	board.draw_texture_rect(sprite(id,roundi(closing*2)),rect,false)
	if paper < 0:
		return
	if phase < 0.42:
		var side := roundf(tile * (1.0 - smoothstep(0.0,0.42,phase)))
		var pos := center + Vector2.DOWN * tile * closing * 0.08
		board.draw_texture_rect(board._paper_texture(paper,cell),
			Rect2((pos - Vector2.ONE*side/2).round(), Vector2.ONE*side), false)
	var t := clampf((phase-0.32)/0.68,0,1)
	if t <= 0 or t >= 1:
		return
	for i in 6:
		var angle := TAU*i/6.0 + 0.48
		var p := center + Vector2.from_angle(angle)*tile*(0.24+0.21*t)
		var tint: Color = board.PALE[paper] if i%2 else Color("fff3c2")
		tint.a = 1.0 - t*t
		p.y -= 0.07*tile*sin(t*PI)
		var unit := maxf(1,roundf(tile/25.0))
		match id:
			"forest":
				if i%2 == 0:
					tint = Color("ffcf65",tint.a)
				board.draw_rect(Rect2(p.round(),Vector2(2,1)*unit),tint)
				board.draw_rect(Rect2(p.round()+Vector2(unit,-unit),Vector2.ONE*unit),tint)
			"ocean":
				board.draw_circle(p.round(),unit*1.3,tint,false,unit)
			"sky":
				board.draw_rect(Rect2(p.round()-Vector2(unit,0),Vector2(3,1)*unit),tint)
				board.draw_rect(Rect2(p.round()-Vector2(0,unit),Vector2(1,3)*unit),tint)
