extends RefCounted

# Original 15x18 pixel glove. The fingertip is the anchor.
const PIXELS := [
	"   ###         ",
	"  #www#        ",
	"  #www#        ",
	"  #www#        ",
	"  #www####     ",
	"  #www#ww###   ",
	"  #www#ww#ww## ",
	"  #wwwwww#ww#w#",
	"###wwwwwwwww#w#",
	"#wwwwwwwwwwwww#",
	"#swwwwwwwwwwws#",
	" #swwwwwwwwwws#",
	"  #swwwwwwwws# ",
	"   #ssssssss#  ",
	"   ##########  ",
	"   #yyyyyyyy#  ",
	"   #oooooooy#  ",
	"    ########   ",
]


static func make() -> Texture2D:
	var image := Image.create_empty(15,18,false,Image.FORMAT_RGBA8)
	var palette := {"#":Color("#593e31"), "w":Color("#fffdf1"), "s":Color("#efd6ae"),
		"y":Color("#ffcd58"), "o":Color("#ed9347")}
	for y in PIXELS.size():
		for x in PIXELS[y].length():
			var pixel: String = PIXELS[y][x]
			if palette.has(pixel):
				image.set_pixel(x,y,palette[pixel])
	return ImageTexture.create_from_image(image)
