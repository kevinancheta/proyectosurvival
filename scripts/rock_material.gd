extends RefCounted
## Material de las rocas con vetas de mineral (shader en shaders/rock.gdshader).
## Las rocas del mundo se dibujan con un MultiMesh: instance_color() da el color que hay que poner a cada copia
## (alfa = número del mineral / 8, alfa 0 = roca común). Los trozos de mineral sueltos usan make_for_ore().

const SHADER := preload("res://shaders/rock.gdshader")

## Color de la veta de cada mineral (el mismo que se ve en los iconos de la mochila).
const VEIN_COLORS := {
	"Hierro": Color(0.69, 0.34, 0.20),
	"Plata": Color(0.84, 0.86, 0.91),
	"Cobre": Color(0.87, 0.50, 0.26),
	"Estaño": Color(0.58, 0.67, 0.78),
	"Oro": Color(0.96, 0.76, 0.20),
	"Carbón": Color(0.10, 0.10, 0.12),
	"Azufre": Color(0.93, 0.85, 0.24),
}
const DEFAULT_VEIN := Color(0.80, 0.80, 0.80)


static func has_veins(item: String) -> bool:
	return VEIN_COLORS.has(item)


static func vein_color(item: String) -> Color:
	return VEIN_COLORS.get(item, DEFAULT_VEIN)


## Número del mineral en el shader (el color de cada veta está en rock.gdshader, función vein_color).
## Se guarda como id/8 en el canal alfa de cada copia del MultiMesh: el alfa no pasa por ninguna conversión de
## color (los canales rojo, verde y azul sí, y distintas versiones de Godot lo hacen distinto).
const ORE_IDS := {"Hierro": 1, "Plata": 2, "Cobre": 3, "Estaño": 4, "Oro": 5, "Carbón": 6, "Azufre": 7}


## Color de una copia del MultiMesh de rocas: ore = "" para una roca común. "tone" ya no se usa (el gris de
## cada roca sale de su posición, dentro del shader); se deja para no cambiar quien llama a esta función.
static func instance_color(ore: String, _tone: float = 1.0) -> Color:
	if not ORE_IDS.has(ore):
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(0.0, 0.0, 0.0, float(ORE_IDS[ore]) / 8.0)


## Material para el MultiMesh de rocas.
static func make() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m


## Material para un trozo de mineral suelto. object_scale: 1 / radio de la malla (para que el dibujo de la
## roca tenga el mismo tamaño relativo que en las rocas del mundo).
static func make_for_ore(item: String, object_scale: float = 1.0) -> ShaderMaterial:
	var m := make()
	m.set_shader_parameter("use_override", true)
	m.set_shader_parameter("override_id", int(ORE_IDS.get(item, 0)))
	m.set_shader_parameter("object_scale", object_scale)
	m.set_shader_parameter("override_seed", randf())
	return m


static var _chunk: ArrayMesh


## Malla compartida de los trozos sueltos (se arma una sola vez).
static func chunk_mesh() -> ArrayMesh:
	if _chunk == null:
		_chunk = make_mesh(3, 1)
	return _chunk


## Malla de roca: un icosaedro subdividido (1 vez = 80 caras, 2 = 320) y deformado con ruido, de caras planas (como el resto del mundo, de
## pocos polígonos), más chata y con la base aplanada para que se apoye en el suelo. Radio medio 1.
static func make_mesh(seed_value: int = 11, subdivisions: int = 2) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var faces: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	for _step in subdivisions:
		var cache := {}
		var next: Array = []
		for f in faces:
			var m: Array = []
			for k in 3:
				var a: int = f[k]
				var b: int = f[(k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not cache.has(key):
					verts.append(((verts[a] + verts[b]) * 0.5).normalized())
					cache[key] = verts.size() - 1
				m.append(cache[key])
			next.append([f[0], m[0], m[2]])
			next.append([f[1], m[1], m[0]])
			next.append([f[2], m[2], m[1]])
			next.append([m[0], m[1], m[2]])
		faces = next

	var big := FastNoiseLite.new()
	big.seed = seed_value
	big.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	big.frequency = 0.9
	var small := FastNoiseLite.new()
	small.seed = seed_value + 5
	small.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	small.frequency = 2.6
	for i in verts.size():
		var v := verts[i]
		var r := 1.0 + 0.30 * big.get_noise_3dv(v) + 0.10 * small.get_noise_3dv(v)
		var p := v * r
		p.y *= 0.95
		if p.y < -0.5:
			p.y = -0.5 + (p.y + 0.5) * 0.12
		verts[i] = p

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var a: Vector3 = verts[f[0]]
		var b: Vector3 = verts[f[1]]
		var c: Vector3 = verts[f[2]]
		var gn := (b - a).cross(c - a)
		var centroid := (a + b + c) / 3.0
		if gn.dot(centroid) > 0.0:    # Godot considera "de frente" el orden de las agujas del reloj
			var tmp := b
			b = c
			c = tmp
			gn = -gn
		var n := (-gn).normalized()
		for v in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()
