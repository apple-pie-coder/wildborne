extends SceneTree
## Draws the icons for Android and the iPhone from the shapes of icon.svg into assets/launcher.
## Launchers cut their own shape out of two layers and move them a little against each other,
## so the picture goes on beyond the part that is usually seen.
##   tools/wb godot --headless --script res://tools/assets/launcher_icons.gd

const FOLDER := "res://assets/launcher/"
const SKY := '<rect x="-64" y="-64" width="384" height="384" fill="url(#s)"/><circle cx="176" cy="104" r="20" fill="#fbe6bd"/>'
const LAND := '<path d="M-64 236-10 190 62 92l26 30 34-52 52 74 26-28 70 74 60 50z" fill="#51616a"/><path d="M122 70l-22 34 12-4 10 12 12-10 14 6z" fill="#e8ecec"/><path d="M-64 204Q0 186 64 178t128 0q64 8 128 26v120H-64z" fill="#26382a"/>'
const TREE := '<path d="M84 78l-22 40h11l-21 36h13l-25 42h38v26h12v-26h38l-25-42h13l-21-36h11z" fill="%s"/>'
const SHADE := '<defs><linearGradient id="s" x2="0" y2="1"><stop offset=".15" stop-color="#2c4a5e"/><stop offset=".62" stop-color="#e0a35f"/></linearGradient></defs>'


func _init() -> void:
	var layer := '<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="-64 -64 384 384">%s</svg>'
	var whole := FileAccess.get_file_as_string("res://icon.svg")
	_draw(whole, "legacy.png", 192.0 / 256.0)
	_draw(layer % (SHADE + SKY + LAND), "background.png")
	_draw(layer % (TREE % "#14211a"), "foreground.png")
	# Android colours this one itself, for people who want all icons alike.
	_draw(layer % ('<path d="M-64 263 62 92l26 30 34-52 52 74 26-28 120 122v84H-64z" fill="#fff" fill-opacity=".45"/>' + TREE % "#fff"), "one_colour.png")
	# The iPhone rounds the corners itself and wants nothing to shine through.
	_draw('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 256 256">%s</svg>' % (SHADE + SKY + LAND + TREE % "#14211a"), "apple.png", 1.0, true)
	quit()


func _draw(svg: String, title: String, scale: float = 1.0, is_solid: bool = false) -> void:
	var image := Image.new()
	var is_read := image.load_svg_from_string(svg, scale) == OK
	if is_read and is_solid:
		image.convert(Image.FORMAT_RGB8)
	if not is_read or image.save_png(FOLDER + title) != OK:
		printerr("ERROR: ", title)
	print(title, " ", image.get_size())
