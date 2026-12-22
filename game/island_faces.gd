extends RefCounted
# Small woven hats in the same palette as the crew on the map.
static func make(i):
	var image=Image.create(32,32,false,Image.FORMAT_RGBA8)
	var ink=Color("182637")
	var cloth=[Color("298f99"),Color("be4945"),Color("6b5b97"),Color("45845d")][i]
	var hair=[Color("254358"),Color("512f41"),Color("dde8ed"),Color("3a2932")][i]
	var skin=[Color("e8a173"),Color("ffc592"),Color("f6b987"),Color("b66d52")][i]
	var gold=Color("ffdb87")
	for y in range(9,32):
		var margin=3 if y>26 else 6 if y>22 else 5
		image.fill_rect(Rect2i(margin,y,32-2*margin,1),ink)
	for y in range(10,25):
		var margin=9 if y<22 else 10+y-22
		image.fill_rect(Rect2i(margin,y,32-2*margin,1),skin)
	for x in [6,23]:
		image.fill_rect(Rect2i(x,11,3,12 if i%2 else 8),hair)
	for x in [11,19]:
		image.fill_rect(Rect2i(x,16,2,4),ink)
		image.set_pixel(x,16,Color.WHITE)
		if i==2:
			image.fill_rect(Rect2i(x-2,19,6,1),Color("447d91"))
			image.fill_rect(Rect2i(x-2,16,1,3),Color("447d91"))
	image.fill_rect(Rect2i(15,21,3,1),Color("733341"))
	for y in range(25,32):
		image.fill_rect(Rect2i(5,y,22,1),cloth)
		image.fill_rect(Rect2i(10+y-25,y,2,1),gold)
	for y in range(2,13):
		var width=mini(15,3+int((y-2)*1.4))
		image.fill_rect(Rect2i(16-width,y,width*2,1),ink)
		if y>2 and y<12: image.fill_rect(Rect2i(18-width,y,width*2-4,1),gold if y<9 else cloth)
	image.fill_rect(Rect2i(8,12,16,2),hair)
	var button=Vector2i(6 if i%2 else 22,8)
	image.fill_rect(Rect2i(button,Vector2i(4,4)),cloth)
	image.fill_rect(Rect2i(button+Vector2i.ONE,Vector2i(2,2)),Color("fcffec"))
	if i==1: image.fill_rect(Rect2i(5,23,7,3),cloth)
	if i==3: image.fill_rect(Rect2i(12,23,8,2),hair)
	return ImageTexture.create_from_image(image)
