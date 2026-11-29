extends RefCounted
## Material compartido de las construcciones con textura (shaders/building.gdshader). Las dos texturas de ruido
## se generan por código, una sola vez.

const SHADER := preload("res://shaders/building.gdshader")

static var _mat: ShaderMaterial


static func shared() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("noise_a", _noise_texture(0, 301))
		_mat.set_shader_parameter("noise_b", _noise_texture(1, 402))
	return _mat


static func _noise_texture(kind: int, seed_value: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	if kind == 0:
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		n.frequency = 0.012
	else:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.frequency = 0.03
	var img := n.get_seamless_image(512, 512)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
