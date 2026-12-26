extends RefCounted
# Palettes and hand-pixelled silhouettes for the eastern road. Frames are
# assembled once. The two beetle shells share feet but have distinct crests.
const BRONZE=["201d34","4f3443","874334","b86b36","eda648","ffe593","99ffe1","28b8ad","156478"]
const SLATE=["191b30","313953","586782","8a9abb","bcd1d8","ffda74","defff4","6cf3ee","1198bd"]
const STEEL=["1b1c36","32405b","665b67","9c897b","ddc8a4","ffe993","fffce0","ffb044","dc5638"]
const JADE=["17253e","1c4565","287b94","3db4c3","77efef","caffed","fffed1","fef680","fc9461"]
const MOTH=["231f45","4c3580","7050ae","db7dd6","ffe2e6","fff4b1","d5ffc6","93f2cc","1bb4bf"]
const BELL=[
	"........00000........",
	".......0455540.......",
	".......0400040.......",
	"......004000400......",
	".....04554444330.....",
	"....0033333333300....",
	"...044445555544440...",
	"...033333333333330...",
	"...023441242143320...",
	"...024311141113420...",
	"...024811818118420...",
	"...023717161717320...",
	"...023687666786320...",
	"...024317161713420...",
	"...024211818112420...",
	"..03334211411234430..",
	"..03434443434443430..",
	".0444444444444444440.",
	"034535553555355535430",
	"033333333333333333330",
	".0000000034300000000.",
	"........03420........",
	".........000........."
]
const CRYSTAL=[
	"......5......",
	".....554.....",
	"....55334....",
	"...5533334...",
	"...5443334...",
	"...5443224.5.",
	".5.5443224534",
	"5545443224324",
	"543344322322.",
	".43234323224.",
	".4433232222..",
	"..443222221..",
	"..13322221..."
]
const LAMP=[
	"..00000..",
	".0555440.",
	".0000000.",
	"022444320",
	"034555430",
	"034555430",
	"034555430",
	"034555430",
	"022444320",
	".0000000.",
	"..03420..",
	"...050...",
	"...030...",
	"....2...."
]
const FLAME=[
	".....5...",
	"....85...",
	"....875..",
	".8.8875..",
	".887577.8",
	"887565788",
	"875666578",
	"875666578",
	".8756578.",
	"..87778.."
]
const WING=[
	".0000.....0....",
	"0566500..04....",
	"0677665003.....",
	".067887603.....",
	".06787860100...",
	"..06787305340..",
	"..00683103530..",
	".043303106530..",
	".03342101760...",
	".03421010350...",
	".03210..010....",
	"..010....0.....",
	".02............",
	".3............."
]
const WARDEN=[
	"....00.......00....",
	"...0440.....0440...",
	"...0340000000430...",
	"..004244443442400..",
	".03443444333434430.",
	".03431131113113430.",
	"0033100700070013300",
	"0343010760670103430",
	"0332100113110012330",
	"0321104400044011230",
	".01003334343330010.",
	".00003211111230000.",
	".04200000000000240.",
	".010...........010."
]
const GIANT=[
	"00..........0..........00",
	"040........050........040",
	"0450.....0045400.....0540",
	".04500000434543400000540.",
	".03544444004540044444530.",
	"..033344433444334443330..",
	"..003300333343333003300..",
	".04300440103430104400340.",
	"0444345301004001035434440",
	"0343403000105010003043430",
	"0334001077016107701004330",
	"0234031007607067001304320",
	"0343034300104010034303430",
	"0321034433433343344301230",
	".01000444323532344400010.",
	".00010043013431034001000.",
	".04332040055655004023340.",
	".03321000004540000012330.",
	".011100..0000000..001110.",
	".00000.............00000."
]
const GRASS=[
	".......6....",
	"......676...",
	"..6....7....",
	".676...7..6.",
	"..7.4..7.676",
	"..74.4.7..7.",
	"4..4..47.4..",
	".44.4.474.4.",
	"..34443434..",
	"...334343...",
	"....2322...."
]
# Small silhouettes drawn in both walking directions. The crest identifies
# elite beasts from behind even before they start a telegraphed attack.
const SASH=[
	"0000.......",
	".055400....",
	"..03334000.",
	".0233334450",
	"0034211110.",
	"..0000000.."
]
const BLADE=[
	"..5..",
	".060.",
	".0640",
	".0640",
	".0640",
	".0640",
	".0640",
	".0640",
	".0640",
	".0650",
	".0340",
	"05550",
	"00400",
	".020.",
	".030.",
	".050."
]
const FEATHER=[
	"5................",
	"550..............",
	".65400...........",
	".46554400........",
	"..456655540......",
	"554345665440.....",
	".455443466540....",
	"..345544346440...",
	"...023555435340..",
	".55543334554330..",
	"..45655433444230.",
	"...03456554443230",
	"......03455544320",
	"....0543323444320",
	".....344554433220",
	"........03322220."
]
const CREST=[
	"0....0....0",
	"05..050..50",
	"04504440540",
	".045565540.",
	".044767440.",
	"..0037300.."
]
const HAT=[
	"......00000......",
	"....005554400....",
	"...05555444430...",
	"..0555544444330..",
	".044544444333330.",
	"03334444443333330",
	"00000000000000000"
]
const AXE=[
	"...0000.",
	".0044540",
	"03443540",
	"03040540",
	".040.00.",
	".030....",
	".040....",
	".030....",
	".040....",
	".030....",
	".000...."
]
const STAFF=[
	"..6..",
	".676.",
	"06760",
	"06760",
	".070.",
	".040.",
	"00500",
	".020.",
	".040.",
	".020.",
	".040.",
	".020.",
	".030."
]
const BOW=[
	".0...",
	".340.",
	".0030",
	".0.40",
	".0.40",
	".0.50",
	".0.40",
	".0.40",
	".0030",
	".340.",
	".0..."
]
const POT=[
	".0000.",
	"004440",
	"053320",
	"054320",
	".0000.",
	"..30..",
	"..50.."
]
var sprites={}

func _init():
	_sprite("sash",SASH,["211e38","62263b","963345","e33d32","ff8045","ffe28d"])
	_sprite("blade",BLADE,STEEL)
	_sprite("feather",FEATHER,SLATE.slice(0,5)+["9df4ff","f2ffff"])
	_sprite("thorn_leaf",FEATHER,["391d35","834052","7f3652","c24769","f76c73","ffca6e","fff3ae"])
	_sprite("crest",CREST,BRONZE)
	_sprite("hat",HAT,BRONZE)
	_sprite("shi",AXE,STEEL)
	_sprite("mi",STAFF,BRONZE)
	_sprite("wu",BOW,BRONZE)
	_sprite("tao",POT,BRONZE)
	_sprite("xia",BLADE,SLATE)
	_sprite("bell",BELL,BRONZE)
	_sprite("crystal",CRYSTAL,JADE)
	_sprite("lantern",LAMP,BRONZE)
	_sprite("fire",FLAME,STEEL)
	_sprite("herb",GRASS,JADE)
	_sprite("wing",WING,MOTH)
	_sprite("warden",WARDEN,SLATE)
	_sprite("giant",GIANT,BRONZE)
	_harbor(false)
	_harbor(true)
	var halo=Image.create(48,48,false,Image.FORMAT_RGBA8)
	for x in 48:
		for y in 48:
			var f=clampf(1-Vector2(x-23.5,y-23.5).length()/24,0,1)
			halo.set_pixel(x,y,Color(1,1,1,f*f))
	sprites.glow=ImageTexture.create_from_image(halo)

func _sprite(id,rows,palette):
	var im=Image.create(rows[0].length(),rows.size(),false,Image.FORMAT_RGBA8)
	for y in rows.size():
		assert(rows[y].length()==im.get_width())
		for x in rows[y].length():
			var c=rows[y][x]
			if c!=".": im.set_pixel(x,y,Color(palette[c.to_int()]))
	sprites[id]=ImageTexture.create_from_image(im)

# White Sail Ferry has two rooflines, sharing one slatted facade.
func _harbor(high):
	var h=62 if high else 47
	var im=Image.create(68,h,false,Image.FORMAT_RGBA8)
	var ink=Color("25384b")
	var gold=Color("ffd275")
	var timber=Color("a65640")
	var tile=Color("337b82")
	var foot=h-6
	im.fill_rect(Rect2i(7,foot-4,57,10),Color("4f385a58"))
	im.fill_rect(Rect2i(11,foot-26,46,27),ink)
	im.fill_rect(Rect2i(13,foot-25,42,23),timber)
	for x in range(14,55,3): im.fill_rect(Rect2i(x,foot-19,1,17),Color("cb8254"))
	im.fill_rect(Rect2i(28,foot-19,12,19),ink)
	im.fill_rect(Rect2i(30,foot-17,8,16),Color("503945"))
	im.fill_rect(Rect2i(26,foot,16,2),Color("f0ac62"))
	for x in [16,42]:
		im.fill_rect(Rect2i(x,foot-19,10,12),ink)
		im.fill_rect(Rect2i(x+1,foot-18,8,10),gold)
		im.fill_rect(Rect2i(x+2,foot-17,6,4),Color("fff9bc"))
		im.fill_rect(Rect2i(x+4,foot-18,1,10),ink)
		im.fill_rect(Rect2i(x,foot-13,10,1),ink)
	for i in (2 if high else 1):
		var y=foot-41-i*15
		for j in 16:
			var w=9+j+int(j>12)*(j-12)*2
			im.fill_rect(Rect2i(33-w,y+j,w*2+2,2),ink)
			im.fill_rect(Rect2i(34-w,y+j,w*2,1),tile if j%4 else Color("85bdb2"))
			if j%4==1: im.fill_rect(Rect2i(36,y+j,w-2,1),Color("225669"))
		im.fill_rect(Rect2i(4,y+17,60,4),ink)
		im.fill_rect(Rect2i(8,y+18,52,2),Color("d0573f"))
		im.fill_rect(Rect2i(23,y,22,2),gold)
		for x in [2,62]:
			im.fill_rect(Rect2i(x,y+14,4,5),ink)
			im.fill_rect(Rect2i(x+1,y+12,2,3),gold)
	im.fill_rect(Rect2i(28,foot-23,12,5),ink)
	for x in range(30,39,3): im.fill_rect(Rect2i(x,foot-22,2,3),gold)
	sprites["tower" if high else "ferry"]=ImageTexture.create_from_image(im)
