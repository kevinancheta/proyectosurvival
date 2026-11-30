extends RefCounted
## Fabrica el caballo y el palenque de la aldea, todo por código (sin modelos externos).
## El caballo mira hacia -Z y apoya los cascos en y = 0. make() devuelve un Node3D con los pivotes para animarlo
## guardados en el meta "pivots" (neck, head, tail, saddle, hip_fl/knee_fl, hip_fr/knee_fr, hip_hl/knee_hl, hip_hr/knee_hr).
## Los datos de abajo (pivotes, partes y pelajes) se pueden retocar a mano para cambiar su aspecto.

## [nombre, padre, posición]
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

## Cada parte: padre (un pivote), tipo, centro, rotación en grados, escala, medidas y color.
## Tipos: capsule (radio, alto) | sphere (radio) | box (x, y, z) | cyl (radio arriba, radio abajo, alto).
const PARTS := [
	{"p": "visual", "t": "capsule", "pos": Vector3(0.0, 1.18, 0.06), "rot": Vector3(90.0, 0.0, 0.0), "sc": Vector3(0.9, 1.0, 1.0), "d": [0.36, 2.0], "c": "body"},
	{"p": "visual", "t": "sphere", "pos": Vector3(0.0, 1.2, -0.78), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(0.9, 1.0, 1.0), "d": [0.37], "c": "body"},
	{"p": "visual", "t": "sphere", "pos": Vector3(0.0, 1.22, 0.84), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(0.95, 1.0, 1.0), "d": [0.4], "c": "body"},
	{"p": "neck", "t": "capsule", "pos": Vector3(0.0, 0.393, -0.275), "rot": Vector3(-35.0, 0.0, 0.0), "sc": Vector3(0.9, 1.0, 1.0), "d": [0.14, 1.0], "c": "body"},
	{"p": "head", "t": "box", "pos": Vector3(0.0, -0.14, -0.19), "rot": Vector3(-37.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.19, 0.21, 0.52], "c": "body"},
	{"p": "head", "t": "box", "pos": Vector3(0.0, -0.33, -0.44), "rot": Vector3(-37.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.14, 0.15, 0.2], "c": "muzzle"},
	{"p": "head", "t": "cyl", "pos": Vector3(-0.07, 0.1, 0.02), "rot": Vector3(0.0, 0.0, 12.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.0, 0.05, 0.17], "c": "body"},
	{"p": "head", "t": "cyl", "pos": Vector3(0.07, 0.1, 0.02), "rot": Vector3(0.0, 0.0, -12.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.0, 0.05, 0.17], "c": "body"},
	{"p": "head", "t": "sphere", "pos": Vector3(-0.1, 0.0, -0.1), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.028], "c": "dark"},
	{"p": "head", "t": "sphere", "pos": Vector3(0.1, 0.0, -0.1), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.028], "c": "dark"},
	{"p": "neck", "t": "box", "pos": Vector3(0.0, 0.184, 0.054), "rot": Vector3(-35.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.045, 0.17, 0.11], "c": "mane"},
	{"p": "neck", "t": "box", "pos": Vector3(0.0, 0.323, -0.043), "rot": Vector3(-35.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.045, 0.17, 0.11], "c": "mane"},
	{"p": "neck", "t": "box", "pos": Vector3(0.0, 0.462, -0.141), "rot": Vector3(-35.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.045, 0.17, 0.11], "c": "mane"},
	{"p": "neck", "t": "box", "pos": Vector3(0.0, 0.602, -0.238), "rot": Vector3(-35.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.045, 0.17, 0.11], "c": "mane"},
	{"p": "neck", "t": "box", "pos": Vector3(0.0, 0.741, -0.336), "rot": Vector3(-35.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.045, 0.17, 0.11], "c": "mane"},
	{"p": "tail", "t": "cyl", "pos": Vector3(0.0, -0.376, 0.137), "rot": Vector3(-20.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.06, 0.015, 0.8], "c": "mane"},
	{"p": "hip_fl", "t": "cyl", "pos": Vector3(0.0, -0.25, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.085, 0.06, 0.5], "c": "body"},
	{"p": "knee_fl", "t": "cyl", "pos": Vector3(0.0, -0.22, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.052, 0.042, 0.44], "c": "leg"},
	{"p": "knee_fl", "t": "box", "pos": Vector3(0.0, -0.48, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.12, 0.08, 0.14], "c": "hoof"},
	{"p": "hip_hl", "t": "cyl", "pos": Vector3(0.0, -0.25, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.105, 0.06, 0.5], "c": "body"},
	{"p": "knee_hl", "t": "cyl", "pos": Vector3(0.0, -0.22, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.052, 0.042, 0.44], "c": "leg"},
	{"p": "knee_hl", "t": "box", "pos": Vector3(0.0, -0.48, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.12, 0.08, 0.14], "c": "hoof"},
	{"p": "hip_fr", "t": "cyl", "pos": Vector3(0.0, -0.25, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.085, 0.06, 0.5], "c": "body"},
	{"p": "knee_fr", "t": "cyl", "pos": Vector3(0.0, -0.22, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.052, 0.042, 0.44], "c": "leg"},
	{"p": "knee_fr", "t": "box", "pos": Vector3(0.0, -0.48, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.12, 0.08, 0.14], "c": "hoof"},
	{"p": "hip_hr", "t": "cyl", "pos": Vector3(0.0, -0.25, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.105, 0.06, 0.5], "c": "body"},
	{"p": "knee_hr", "t": "cyl", "pos": Vector3(0.0, -0.22, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.052, 0.042, 0.44], "c": "leg"},
	{"p": "knee_hr", "t": "box", "pos": Vector3(0.0, -0.48, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.12, 0.08, 0.14], "c": "hoof"},
	{"p": "visual", "t": "box", "pos": Vector3(0.0, 1.55, 0.14), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.46, 0.03, 0.64], "c": "cloth", "saddle": true},
	{"p": "visual", "t": "box", "pos": Vector3(0.0, 1.595, 0.14), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.34, 0.07, 0.5], "c": "leather", "saddle": true},
	{"p": "visual", "t": "box", "pos": Vector3(0.0, 1.66, -0.1), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.1, 0.12, 0.06], "c": "leather", "saddle": true},
	{"p": "visual", "t": "box", "pos": Vector3(0.0, 1.66, 0.38), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.28, 0.1, 0.06], "c": "leather", "saddle": true},
	{"p": "visual", "t": "cyl", "pos": Vector3(-0.31, 1.36, 0.12), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.012, 0.012, 0.34], "c": "leather", "saddle": true},
	{"p": "visual", "t": "cyl", "pos": Vector3(0.31, 1.36, 0.12), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.012, 0.012, 0.34], "c": "leather", "saddle": true},
	{"p": "visual", "t": "box", "pos": Vector3(-0.31, 1.18, 0.12), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.02, 0.11], "c": "metal", "saddle": true},
	{"p": "visual", "t": "box", "pos": Vector3(0.31, 1.18, 0.12), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.02, 0.11], "c": "metal", "saddle": true}
]

## Pelajes: color del cuerpo, de la crin y la cola, de las patas de abajo y del hocico.
const COATS := [
	{"name": "alazán", "body": Color(0.62, 0.34, 0.16), "mane": Color(0.4, 0.2, 0.1), "leg": Color(0.52, 0.28, 0.14), "muzzle": Color(0.45, 0.26, 0.14)},
	{"name": "castaño", "body": Color(0.4, 0.24, 0.14), "mane": Color(0.1, 0.08, 0.07), "leg": Color(0.14, 0.1, 0.08), "muzzle": Color(0.2, 0.14, 0.1)},
	{"name": "negro", "body": Color(0.12, 0.11, 0.12), "mane": Color(0.05, 0.05, 0.06), "leg": Color(0.08, 0.08, 0.09), "muzzle": Color(0.16, 0.14, 0.14)},
	{"name": "tordo", "body": Color(0.66, 0.66, 0.68), "mane": Color(0.45, 0.45, 0.48), "leg": Color(0.55, 0.55, 0.57), "muzzle": Color(0.4, 0.38, 0.38)},
	{"name": "palomino", "body": Color(0.82, 0.64, 0.34), "mane": Color(0.92, 0.86, 0.72), "leg": Color(0.76, 0.58, 0.3), "muzzle": Color(0.62, 0.48, 0.3)},
	{"name": "pío", "body": Color(0.86, 0.84, 0.8), "mane": Color(0.3, 0.22, 0.16), "leg": Color(0.8, 0.78, 0.74), "muzzle": Color(0.74, 0.62, 0.56)}
]

const FIXED := {
	"dark": Color(0.04, 0.04, 0.05),
	"hoof": Color(0.13, 0.11, 0.1),
	"leather": Color(0.34, 0.2, 0.1),
	"cloth": Color(0.62, 0.14, 0.12),
	"metal": Color(0.55, 0.56, 0.6)
}

static var _mats: Dictionary = {}


static func coat_name(coat: int) -> String:
	return String(COATS[coat % COATS.size()]["name"])


## Arma el caballo. coat: índice en COATS. saddled: con silla de montar.
static func make(coat: int = 0, saddled: bool = false) -> Node3D:
	var cd: Dictionary = COATS[coat % COATS.size()]
	var colors := {"body": cd["body"], "mane": cd["mane"], "leg": cd["leg"], "muzzle": cd["muzzle"]}
	for k in FIXED:
		colors[k] = FIXED[k]

	var root := Node3D.new()
	root.name = "Visual"
	var nodes := {"visual": root}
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
		mi.material_override = _material(colors[part["c"]])
		mi.position = part["pos"]
		mi.rotation_degrees = part["rot"]
		mi.scale = part["sc"]
		nodes[part["p"]].add_child(mi)
	root.set_meta("pivots", nodes)
	return root


static func _mesh(kind: String, d: Array) -> Mesh:
	match kind:
		"capsule":
			var m := CapsuleMesh.new()
			m.radius = d[0]
			m.height = d[1]
			m.radial_segments = 8
			m.rings = 3
			return m
		"sphere":
			var m := SphereMesh.new()
			m.radius = d[0]
			m.height = d[0] * 2.0
			m.radial_segments = 8
			m.rings = 4
			return m
		"cyl":
			var m := CylinderMesh.new()
			m.top_radius = d[0]
			m.bottom_radius = d[1]
			m.height = d[2]
			m.radial_segments = 6
			m.rings = 1
			return m
		_:
			var m := BoxMesh.new()
			m.size = Vector3(d[0], d[1], d[2])
			return m


static func _material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	_mats[key] = m
	return m


## Palenque para atar caballos: dos postes y dos travesaños de madera, de 3,4 m de largo a lo largo de X.
static func make_hitch_rail() -> Node3D:
	var root := Node3D.new()
	root.name = "HitchRail"
	var wood := _material(Color(0.36, 0.24, 0.14))
	var dark := _material(Color(0.28, 0.18, 0.10))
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
