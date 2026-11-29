extends RefCounted
## Material del terreno: shader con detalle (shaders/terrain.gdshader) y las dos texturas de ruido que usa,
## generadas por código (sin archivos de imagen).

const SHADER := preload("res://shaders/terrain.gdshader")


static func make(seed_value: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("noise_a", _noise_texture(0, seed_value + 101))
	mat.set_shader_parameter("noise_b", _noise_texture(1, seed_value + 202))
	return mat


## Textura de ruido que se repite sin costuras. 0 = suave (fbm), 1 = celular (grietas y granos).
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
