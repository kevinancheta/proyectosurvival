
extends RefCounted
## Fabrica el caballo y el palenque de la aldea.
## Compatible con horse.gd y horse_spawner.gd.
## Genera texturas procedurales para los pelajes sin archivos externos.

const PIVOTS := [
	["neck", "visual", Vector3(0.0, 1.45, -0.86)],
	["head", "neck", Vector3(0.0, 0.78, -0.54)],
	["tail", "visual", Vector3(0.0, 1.46, 1.02)],
	["saddle", "visual", Vector3(0.0, 1.62, 0.14)],
	["hip_fl", "visual", Vector3(-0.19, 1.02, -0.66)],
	["knee_fl", "hip_fl", Vector3(0.0, -0.5, 0.0)],
	["hip_fr", "visual", Vector3(0.19, 1.02, -0.66)],
	["knee_fr", "hip_fr", Vector3(0.0, -0.5, 0.0)],
	["hip_hl", "visual", Vector3(-0.2, 1.02, 0.74)],
	["knee_hl", "hip_hl", Vector3(0.0, -0.5, 0.0)],
	["hip_hr", "visual", Vector3(0.2, 1.02, 0.74)],
	["knee_hr", "hip_hr", Vector3(0.0, -0.5, 0.0)]
]

const PARTS := [
	# CUERPO PRINCIPAL
	{"p":"visual","t":"capsule","pos":Vector3(0,1.18,0.06),"rot":Vector3(90,0,0),"sc":Vector3(0.9,1,1),"d":[0.36,2.0],"c":"body"},
	{"p":"visual","t":"sphere","pos":Vector3(0,1.2,-0.78),"rot":Vector3.ZERO,"sc":Vector3(0.9,1,1),"d":[0.37],"c":"body"},
	{"p":"visual","t":"sphere","pos":Vector3(0,1.22,0.84),"rot":Vector3.ZERO,"sc":Vector3(0.95,1,1),"d":[0.4],"c":"body"},

	# CUELLO Y CABEZA
	{"p":"neck","t":"capsule","pos":Vector3(0,0.393,-0.275),"rot":Vector3(-35,0,0),"sc":Vector3(0.9,1,1),"d":[0.14,1.0],"c":"body"},
	{"p":"head","t":"box","pos":Vector3(0,-0.14,-0.19),"rot":Vector3(-37,0,0),"sc":Vector3.ONE,"d":[0.19,0.21,0.52],"c":"body"},
	{"p":"head","t":"box","pos":Vector3(0,-0.33,-0.44),"rot":Vector3(-37,0,0),"sc":Vector3.ONE,"d":[0.14,0.15,0.2],"c":"muzzle"},
	{"p":"head","t":"cyl","pos":Vector3(-0.07,0.1,0.02),"rot":Vector3(0,0,12),"sc":Vector3.ONE,"d":[0.0,0.05,0.17],"c":"body"},
	{"p":"head","t":"cyl","pos":Vector3(0.07,0.1,0.02),"rot":Vector3(0,0,-12),"sc":Vector3.ONE,"d":[0.0,0.05,0.17],"c":"body"},
	{"p":"head","t":"sphere","pos":Vector3(-0.1,0,-0.1),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.028],"c":"dark"},
	{"p":"head","t":"sphere","pos":Vector3(0.1,0,-0.1),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.028],"c":"dark"},

	# CRIN ORIGINAL
	{"p":"neck","t":"box","pos":Vector3(0,0.184,0.054),"rot":Vector3(-35,0,0),"sc":Vector3.ONE,"d":[0.045,0.17,0.11],"c":"mane"},
	{"p":"neck","t":"box","pos":Vector3(0,0.323,-0.043),"rot":Vector3(-35,0,0),"sc":Vector3.ONE,"d":[0.045,0.17,0.11],"c":"mane"},
	{"p":"neck","t":"box","pos":Vector3(0,0.462,-0.141),"rot":Vector3(-35,0,0),"sc":Vector3.ONE,"d":[0.045,0.17,0.11],"c":"mane"},
	{"p":"neck","t":"box","pos":Vector3(0,0.602,-0.238),"rot":Vector3(-35,0,0),"sc":Vector3.ONE,"d":[0.045,0.17,0.11],"c":"mane"},
	{"p":"neck","t":"box","pos":Vector3(0,0.741,-0.336),"rot":Vector3(-35,0,0),"sc":Vector3.ONE,"d":[0.045,0.17,0.11],"c":"mane"},

	# COLA ORIGINAL
	{"p":"tail","t":"cyl","pos":Vector3(0,-0.376,0.137),"rot":Vector3(-20,0,0),"sc":Vector3.ONE,"d":[0.06,0.015,0.8],"c":"mane"},

	# PATAS ORIGINALES
	{"p":"hip_fl","t":"cyl","pos":Vector3(0,-0.25,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.085,0.06,0.5],"c":"body"},
	{"p":"knee_fl","t":"cyl","pos":Vector3(0,-0.22,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.052,0.042,0.44],"c":"leg"},
	{"p":"knee_fl","t":"box","pos":Vector3(0,-0.48,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.12,0.08,0.14],"c":"hoof"},
	{"p":"hip_hl","t":"cyl","pos":Vector3(0,-0.25,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.105,0.06,0.5],"c":"body"},
	{"p":"knee_hl","t":"cyl","pos":Vector3(0,-0.22,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.052,0.042,0.44],"c":"leg"},
	{"p":"knee_hl","t":"box","pos":Vector3(0,-0.48,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.12,0.08,0.14],"c":"hoof"},
	{"p":"hip_fr","t":"cyl","pos":Vector3(0,-0.25,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.085,0.06,0.5],"c":"body"},
	{"p":"knee_fr","t":"cyl","pos":Vector3(0,-0.22,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.052,0.042,0.44],"c":"leg"},
	{"p":"knee_fr","t":"box","pos":Vector3(0,-0.48,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.12,0.08,0.14],"c":"hoof"},
	{"p":"hip_hr","t":"cyl","pos":Vector3(0,-0.25,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.105,0.06,0.5],"c":"body"},
	{"p":"knee_hr","t":"cyl","pos":Vector3(0,-0.22,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.052,0.042,0.44],"c":"leg"},
	{"p":"knee_hr","t":"box","pos":Vector3(0,-0.48,0),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.12,0.08,0.14],"c":"hoof"},

	# MEJORA ANATÓMICA: PECHO Y HOMBROS
	{"p":"visual","t":"sphere","pos":Vector3(0,1.12,-0.53),"rot":Vector3.ZERO,"sc":Vector3(0.82,1.0,0.85),"d":[0.34],"c":"body"},
	{"p":"visual","t":"sphere","pos":Vector3(-0.25,1.03,-0.48),"rot":Vector3.ZERO,"sc":Vector3(0.72,1.05,0.82),"d":[0.25],"c":"body"},
	{"p":"visual","t":"sphere","pos":Vector3(0.25,1.03,-0.48),"rot":Vector3.ZERO,"sc":Vector3(0.72,1.05,0.82),"d":[0.25],"c":"body"},

	# MEJILLAS Y MANDÍBULA
	{"p":"head","t":"sphere","pos":Vector3(-0.105,-0.17,-0.22),"rot":Vector3.ZERO,"sc":Vector3(0.72,0.85,0.82),"d":[0.13],"c":"body"},
	{"p":"head","t":"sphere","pos":Vector3(0.105,-0.17,-0.22),"rot":Vector3.ZERO,"sc":Vector3(0.72,0.85,0.82),"d":[0.13],"c":"body"},
	{"p":"head","t":"sphere","pos":Vector3(0,-0.29,-0.34),"rot":Vector3.ZERO,"sc":Vector3(0.85,0.55,0.9),"d":[0.13],"c":"body"},

	# OREJAS
	{"p":"head","t":"sphere","pos":Vector3(-0.075,0.20,0.025),"rot":Vector3(0,0,-12),"sc":Vector3(0.55,1.5,0.42),"d":[0.075],"c":"mane"},
	{"p":"head","t":"sphere","pos":Vector3(0.075,0.20,0.025),"rot":Vector3(0,0,12),"sc":Vector3(0.55,1.5,0.42),"d":[0.075],"c":"mane"},

	# OJOS Y REFLEJOS
	{"p":"head","t":"sphere","pos":Vector3(-0.108,0.018,-0.125),"rot":Vector3.ZERO,"sc":Vector3(0.35,0.35,0.25),"d":[0.012],"c":"cloth"},
	{"p":"head","t":"sphere","pos":Vector3(0.108,0.018,-0.125),"rot":Vector3.ZERO,"sc":Vector3(0.35,0.35,0.25),"d":[0.012],"c":"cloth"},

	# OLLARES
	{"p":"head","t":"sphere","pos":Vector3(-0.073,-0.31,-0.535),"rot":Vector3(0,0,-15),"sc":Vector3(0.75,0.45,0.3),"d":[0.025],"c":"dark"},
	{"p":"head","t":"sphere","pos":Vector3(0.073,-0.31,-0.535),"rot":Vector3(0,0,15),"sc":Vector3(0.75,0.45,0.3),"d":[0.025],"c":"dark"},

	# MECHONES DE CRIN
	{"p":"neck","t":"capsule","pos":Vector3(-0.035,0.25,0.08),"rot":Vector3(-35,0,-8),"sc":Vector3(0.55,1.0,0.55),"d":[0.025,0.35],"c":"mane"},
	{"p":"neck","t":"capsule","pos":Vector3(0.035,0.39,-0.015),"rot":Vector3(-35,0,8),"sc":Vector3(0.55,1.0,0.55),"d":[0.025,0.35],"c":"mane"},
	{"p":"neck","t":"capsule","pos":Vector3(-0.035,0.53,-0.11),"rot":Vector3(-35,0,-8),"sc":Vector3(0.55,1.0,0.55),"d":[0.025,0.35],"c":"mane"},
	{"p":"neck","t":"capsule","pos":Vector3(0.035,0.66,-0.21),"rot":Vector3(-35,0,8),"sc":Vector3(0.55,1.0,0.55),"d":[0.025,0.35],"c":"mane"},

	# ARTICULACIONES DE LAS PATAS
	{"p":"hip_fl","t":"sphere","pos":Vector3(0,-0.12,0),"rot":Vector3.ZERO,"sc":Vector3(0.9,0.65,0.9),"d":[0.09],"c":"body"},
	{"p":"hip_fr","t":"sphere","pos":Vector3(0,-0.12,0),"rot":Vector3.ZERO,"sc":Vector3(0.9,0.65,0.9),"d":[0.09],"c":"body"},
	{"p":"hip_hl","t":"sphere","pos":Vector3(0,-0.12,0),"rot":Vector3.ZERO,"sc":Vector3(1.0,0.75,1.0),"d":[0.11],"c":"body"},
	{"p":"hip_hr","t":"sphere","pos":Vector3(0,-0.12,0),"rot":Vector3.ZERO,"sc":Vector3(1.0,0.75,1.0),"d":[0.11],"c":"body"},

	{"p":"knee_fl","t":"sphere","pos":Vector3(0,-0.39,0),"rot":Vector3.ZERO,"sc":Vector3(0.85,0.8,0.85),"d":[0.055],"c":"leg"},
	{"p":"knee_fr","t":"sphere","pos":Vector3(0,-0.39,0),"rot":Vector3.ZERO,"sc":Vector3(0.85,0.8,0.85),"d":[0.055],"c":"leg"},
	{"p":"knee_hl","t":"sphere","pos":Vector3(0,-0.39,0),"rot":Vector3.ZERO,"sc":Vector3(0.9,0.8,0.9),"d":[0.06],"c":"leg"},
	{"p":"knee_hr","t":"sphere","pos":Vector3(0,-0.39,0),"rot":Vector3.ZERO,"sc":Vector3(0.9,0.8,0.9),"d":[0.06],"c":"leg"},

	# MECHONES DE COLA
	{"p":"tail","t":"capsule","pos":Vector3(-0.025,-0.42,0.18),"rot":Vector3(-20,0,-5),"sc":Vector3(0.65,1.0,0.65),"d":[0.035,0.65],"c":"mane"},
	{"p":"tail","t":"capsule","pos":Vector3(0.025,-0.43,0.20),"rot":Vector3(-20,0,5),"sc":Vector3(0.65,1.0,0.65),"d":[0.035,0.65],"c":"mane"},

	# SILLA Y EQUIPO
	{"p":"visual","t":"box","pos":Vector3(0,1.55,0.14),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.46,0.03,0.64],"c":"cloth","saddle":true},
	{"p":"visual","t":"box","pos":Vector3(0,1.595,0.14),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.34,0.07,0.5],"c":"leather","saddle":true},
	{"p":"visual","t":"box","pos":Vector3(0,1.66,-0.1),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.1,0.12,0.06],"c":"leather","saddle":true},
	{"p":"visual","t":"box","pos":Vector3(0,1.66,0.38),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.28,0.1,0.06],"c":"leather","saddle":true},
	{"p":"visual","t":"cyl","pos":Vector3(-0.31,1.36,0.12),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.012,0.012,0.34],"c":"leather","saddle":true},
	{"p":"visual","t":"cyl","pos":Vector3(0.31,1.36,0.12),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.012,0.012,0.34],"c":"leather","saddle":true},
	{"p":"visual","t":"box","pos":Vector3(-0.31,1.18,0.12),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.07,0.02,0.11],"c":"metal","saddle":true},
	{"p":"visual","t":"box","pos":Vector3(0.31,1.18,0.12),"rot":Vector3.ZERO,"sc":Vector3.ONE,"d":[0.07,0.02,0.11],"c":"metal","saddle":true}
]

const COATS := [
	{"name":"alazán","body":Color(0.62,0.34,0.16),"mane":Color(0.25,0.105,0.045),"leg":Color(0.42,0.21,0.10),"muzzle":Color(0.38,0.21,0.13)},
	{"name":"castaño","body":Color(0.34,0.17,0.085),"mane":Color(0.055,0.035,0.025),"leg":Color(0.10,0.065,0.045),"muzzle":Color(0.17,0.105,0.075)},
	{"name":"negro","body":Color(0.075,0.065,0.065),"mane":Color(0.025,0.022,0.025),"leg":Color(0.045,0.04,0.045),"muzzle":Color(0.12,0.095,0.09)},
	{"name":"tordo","body":Color(0.62,0.62,0.63),"mane":Color(0.35,0.35,0.37),"leg":Color(0.43,0.43,0.45),"muzzle":Color(0.34,0.31,0.31)},
	{"name":"palomino","body":Color(0.78,0.57,0.29),"mane":Color(0.88,0.79,0.59),"leg":Color(0.65,0.46,0.23),"muzzle":Color(0.55,0.39,0.25)},
	{"name":"pío","body":Color(0.82,0.79,0.73),"mane":Color(0.20,0.13,0.085),"leg":Color(0.68,0.63,0.56),"muzzle":Color(0.65,0.49,0.42)}
]

const FIXED := {
	"dark":Color(0.025,0.02,0.02),
	"hoof":Color(0.075,0.055,0.045),
	"leather":Color(0.22,0.105,0.045),
	"cloth":Color(0.30,0.055,0.035),
	"metal":Color(0.42,0.43,0.44)
}

static var _mats: Dictionary = {}
static var _textures: Dictionary = {}


static func coat_name(coat: int) -> String:
	return String(COATS[coat % COATS.size()]["name"])


static func make(coat: int = 0, saddled: bool = false) -> Node3D:
	var cd: Dictionary = COATS[coat % COATS.size()]
	var colors := {
		"body":cd["body"],
		"mane":cd["mane"],
		"leg":cd["leg"],
		"muzzle":cd["muzzle"]
	}

	for k in FIXED:
		colors[k] = FIXED[k]

	var root := Node3D.new()
	root.name = "Visual"
	var nodes := {"visual":root}

	for pv in PIVOTS:
		var n := Node3D.new()
		n.name = pv[0]
		n.position = pv[2]
		nodes[pv[1]].add_child(n)
		nodes[pv[0]] = n

	for part in PARTS:
		if part.get("saddle", false) and not saddled:
			continue

		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(String(part["t"]), part["d"])

		var category: String = String(part["c"])
		if category in ["body", "mane", "leg", "muzzle"]:
			mi.material_override = _coat_material(colors[category], coat, category)
		else:
			mi.material_override = _material(colors[category])

		mi.position = part["pos"]
		mi.rotation_degrees = part["rot"]
		mi.scale = part["sc"]
		nodes[part["p"]].add_child(mi)

	root.set_meta("pivots", nodes)
	return root


## Materiales con textura procedural.
static func _coat_material(c: Color, coat: int, category: String) -> StandardMaterial3D:
	var key := "coat_%d_%s" % [coat, category]
	if _mats.has(key):
		return _mats[key]

	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.albedo_texture = _coat_texture(c, coat, category)
	m.roughness = 0.82
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mats[key] = m
	return m


## Genera variaciones orgánicas de color y pequeñas fibras.
static func _coat_texture(base: Color, coat: int, category: String) -> Texture2D:
	var key := "texture_%d_%s" % [coat, category]
	if _textures.has(key):
		return _textures[key]

	const SIZE := 256
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	var noise := FastNoiseLite.new()
	noise.seed = 4000 + coat * 137 + absi(category.hash())
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.55

	var fine := FastNoiseLite.new()
	fine.seed = 9000 + coat * 91 + absi(category.hash())
	fine.frequency = 0.16

	for y in range(SIZE):
		for x in range(SIZE):
			var broad := noise.get_noise_2d(float(x), float(y))
			var detail := fine.get_noise_2d(float(x), float(y))
			var fibers := sin(float(y) * 0.55 + detail * 2.0) * 0.025
			var variation := broad * 0.105 + detail * 0.035 + fibers

			if coat == 3 and category == "body":
				variation += maxf(0.0, noise.get_noise_2d(float(x) * 1.7, float(y) * 1.7)) * 0.11

			if coat == 5 and category == "body":
				var patch := noise.get_noise_2d(float(x) * 0.42, float(y) * 0.42)
				variation += patch * 0.12

			if category == "mane":
				variation += sin(float(y) * 0.9 + detail * 3.0) * 0.045

			var factor := clampf(1.0 + variation, 0.68, 1.28)
			var col := Color(
				clampf(base.r * factor, 0.0, 1.0),
				clampf(base.g * factor, 0.0, 1.0),
				clampf(base.b * factor, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


static func _material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]

	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.78
	m.specular = 0.25
	_mats[key] = m
	return m


static func _mesh(kind: String, d: Array) -> Mesh:
	match kind:
		"capsule":
			var m := CapsuleMesh.new()
			m.radius = d[0]
			m.height = d[1]
			m.radial_segments = 16
			m.rings = 8
			return m

		"sphere":
			var m := SphereMesh.new()
			m.radius = d[0]
			m.height = d[0] * 2.0
			m.radial_segments = 16
			m.rings = 12
			return m

		"cyl":
			var m := CylinderMesh.new()
			m.top_radius = d[0]
			m.bottom_radius = d[1]
			m.height = d[2]
			m.radial_segments = 12
			m.rings = 2
			return m

		_:
			var m := BoxMesh.new()
			m.size = Vector3(d[0], d[1], d[2])
			return m


static func make_hitch_rail() -> Node3D:
	var root := Node3D.new()
	root.name = "HitchRail"
	var wood := _material(Color(0.30, 0.18, 0.09))
	var dark := _material(Color(0.19, 0.11, 0.055))

	for sx in [-1.6, 1.6]:
		root.add_child(_box(Vector3(0.14, 1.15, 0.14), Vector3(sx, 0.575, 0.0), dark))

	for y in [0.62, 0.98]:
		root.add_child(_box(Vector3(3.4, 0.1, 0.09), Vector3(0.0, y, 0.0), wood))

	return root


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi

