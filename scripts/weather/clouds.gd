class_name Clouds
extends RefCounted
## Where clouds are. The sky, the shadows on the land and the strength of the sun all ask
## here or do the same sums (shaders/clouds.gdshaderinc), so they always agree.

## How far the noise is drawn out over the sky, and how much it bends towards the horizon.
const SPREAD := 0.085
const BEND := 0.14
## How high clouds hang, as far as shadows are concerned.
const HEIGHT := 450.0
const PER_METRE := SPREAD / HEIGHT
## The sun behind the thickest cloud.
const THROUGH := 0.15

static var _noise: PackedByteArray = []
static var _size: int = 0


## Takes over the noise that the sky is drawn with. Without it there are no clouds.
static func prepare(picture: NoiseTexture2D) -> void:
	if _size > 0:
		return
	var image := picture.noise.get_seamless_image(picture.width, picture.height, picture.invert, picture.in_3d_space, picture.seamless_blend_skirt, picture.normalize)
	image.convert(Image.FORMAT_L8)
	_size = image.get_width()
	_noise = image.get_data()


## The spot of the noise that covers the sun for somebody at `at`. `drift` is how far the wind
## has carried the clouds.
static func before_the_sun(at: Vector2, towards_sun: Vector3, drift: Vector2) -> Vector2:
	return Vector2(towards_sun.x, towards_sun.z) / (maxf(towards_sun.y, 0.02) + BEND) * SPREAD + at * PER_METRE + drift


## How thick the clouds are at a spot of the noise, 0 to 1. `cover` as in the shader.
static func thickness(at: Vector2, cover: float) -> float:
	if _size == 0:
		return 0.0
	var n := _read(at) * 0.62 + _read(at * 2.7 + Vector2.ONE * 0.31) * 0.26 + _read(at * 7.1 - Vector2.ONE * 0.17) * 0.12
	return smoothstep(1.0 - cover * 0.78, 1.18 - cover * 0.55, n + 0.12)


static func _read(at: Vector2) -> float:
	var x := fposmod(at.x, 1.0) * _size - 0.5
	var y := fposmod(at.y, 1.0) * _size - 0.5
	var left := floori(x)
	var top := floori(y)
	var upper := lerpf(_dot(left, top), _dot(left + 1, top), x - left)
	var lower := lerpf(_dot(left, top + 1), _dot(left + 1, top + 1), x - left)
	return lerpf(upper, lower, y - top)


static func _dot(x: int, y: int) -> float:
	return _noise[posmod(y, _size) * _size + posmod(x, _size)] / 255.0
