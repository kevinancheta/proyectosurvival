extends RefCounted
## Fabrica el caballo y el palenque de la aldea. Compatible con horse.gd y horse_spawner.gd.
##
## El cuerpo es un modelo orgánico (cuerpo, cuello, cabeza con orejas y ollares, ojos, patas con rodillas, corvejones
## y cascos, más crin, tupé y cola hechos con cientos de mechones). Está guardado en assets/horse/horse_model.bin y
## se arma con ArrayMesh al primer caballo. El pelaje lo dibujan los shaders horse_coat.gdshader (pelo, manchas, pelos
## individuales) y horse_hair.gdshader (crin y cola): no hay texturas que generar, así que no hay pausa al empezar.

const MODEL_PATH := "res://assets/horse/horse_model.bin"
const COAT_SHADER := preload("res://shaders/horse_coat.gdshader")
const HAIR_SHADER := preload("res://shaders/horse_hair.gdshader")

## Capas de pelo sobre el cuerpo (0 = sin capas: más liviano, pero sin el aspecto peludo de cerca).
const FUR_SHELLS := 5
## Hasta qué distancia (m) se dibujan las capas de pelo; más lejos queda el pelaje liso, que no se nota.
const SHELL_DISTANCE := 28.0

## [nombre, padre, posición]  (iguales a los que usa horse.gd para animarlo)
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

## Silla y equipo (solo si el caballo está ensillado).
const SADDLE_PARTS := [
	{"p": "visual", "t": "box", "pos": Vector3(0, 1.55, 0.14), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.46, 0.03, 0.64], "c": "cloth"},
	{"p": "visual", "t": "box", "pos": Vector3(0, 1.595, 0.14), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.34, 0.07, 0.5], "c": "leather"},
	{"p": "visual", "t": "box", "pos": Vector3(0, 1.66, -0.1), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.1, 0.12, 0.06], "c": "leather"},
	{"p": "visual", "t": "box", "pos": Vector3(0, 1.66, 0.38), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.28, 0.1, 0.06], "c": "leather"},
	{"p": "visual", "t": "cyl", "pos": Vector3(-0.31, 1.36, 0.12), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.012, 0.012, 0.34], "c": "leather"},
	{"p": "visual", "t": "cyl", "pos": Vector3(0.31, 1.36, 0.12), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.012, 0.012, 0.34], "c": "leather"},
	{"p": "visual", "t": "box", "pos": Vector3(-0.31, 1.18, 0.12), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.07, 0.02, 0.11], "c": "metal"},
	{"p": "visual", "t": "box", "pos": Vector3(0.31, 1.18, 0.12), "rot": Vector3.ZERO, "sc": Vector3.ONE, "d": [0.07, 0.02, 0.11], "c": "metal"}
]

## Pelajes. Cada uno son los parámetros de horse_coat.gdshader y los colores de la crin y la cola.
## Retocalos o agregá más (hace falta que "name" exista; los demás datos se pueden copiar de otro pelaje).
const COATS := [
	{"name": "alazán", "base": Color(0.58, 0.3, 0.13), "belly": Color(0.68, 0.4, 0.22), "points": Color(0.3, 0.15, 0.07), "dorsal": Color(0.45, 0.22, 0.1),
		"points_amount": 0.35, "dorsal_amount": 0.0, "dapple": 0.0, "roan": 0.0, "patches": 0.0, "socks": 0.25, "belly_amount": 0.8,
		"mane_root": Color(0.3, 0.14, 0.06), "mane_tip": Color(0.62, 0.38, 0.18)},
	{"name": "castaño", "base": Color(0.4, 0.21, 0.1), "belly": Color(0.52, 0.34, 0.2), "points": Color(0.05, 0.04, 0.035), "dorsal": Color(0.3, 0.16, 0.08),
		"points_amount": 1.0, "dorsal_amount": 0.0, "dapple": 0.0, "roan": 0.0, "patches": 0.0, "socks": 0.15, "belly_amount": 0.8,
		"mane_root": Color(0.04, 0.03, 0.025), "mane_tip": Color(0.11, 0.08, 0.06)},
	{"name": "negro", "base": Color(0.075, 0.07, 0.07), "belly": Color(0.13, 0.11, 0.1), "points": Color(0.045, 0.04, 0.04), "dorsal": Color(0.06, 0.055, 0.055),
		"points_amount": 0.6, "dorsal_amount": 0.0, "dapple": 0.0, "roan": 0.0, "patches": 0.0, "socks": 0.1, "belly_amount": 0.6,
		"mane_root": Color(0.03, 0.028, 0.03), "mane_tip": Color(0.09, 0.08, 0.08)},
	{"name": "tordo", "base": Color(0.58, 0.59, 0.61), "belly": Color(0.78, 0.78, 0.78), "points": Color(0.3, 0.3, 0.32), "dorsal": Color(0.45, 0.45, 0.47),
		"points_amount": 0.6, "dorsal_amount": 0.0, "dapple": 1.0, "roan": 0.0, "patches": 0.0, "socks": 0.0, "belly_amount": 0.9,
		"mane_root": Color(0.34, 0.34, 0.37), "mane_tip": Color(0.8, 0.8, 0.82)},
	{"name": "palomino", "base": Color(0.8, 0.6, 0.3), "belly": Color(0.88, 0.72, 0.46), "points": Color(0.6, 0.42, 0.2), "dorsal": Color(0.7, 0.5, 0.24),
		"points_amount": 0.25, "dorsal_amount": 0.0, "dapple": 0.0, "roan": 0.0, "patches": 0.0, "socks": 0.3, "belly_amount": 0.8,
		"mane_root": Color(0.8, 0.7, 0.5), "mane_tip": Color(0.95, 0.9, 0.76)},
	{"name": "pío", "base": Color(0.45, 0.25, 0.12), "belly": Color(0.58, 0.38, 0.22), "points": Color(0.3, 0.17, 0.09), "dorsal": Color(0.35, 0.19, 0.09),
		"points_amount": 0.3, "dorsal_amount": 0.0, "dapple": 0.0, "roan": 0.0, "patches": 1.0, "socks": 0.0, "belly_amount": 0.5,
		"mane_root": Color(0.24, 0.14, 0.08), "mane_tip": Color(0.84, 0.8, 0.72)},
	{"name": "bayo", "base": Color(0.67, 0.52, 0.34), "belly": Color(0.8, 0.7, 0.55), "points": Color(0.12, 0.09, 0.07), "dorsal": Color(0.26, 0.19, 0.13),
		"points_amount": 0.95, "dorsal_amount": 1.0, "dapple": 0.0, "roan": 0.0, "patches": 0.0, "socks": 0.0, "belly_amount": 0.9,
		"mane_root": Color(0.1, 0.075, 0.055), "mane_tip": Color(0.3, 0.22, 0.15)},
	{"name": "ruano", "base": Color(0.48, 0.28, 0.19), "belly": Color(0.6, 0.42, 0.32), "points": Color(0.16, 0.1, 0.08), "dorsal": Color(0.35, 0.2, 0.13),
		"points_amount": 0.8, "dorsal_amount": 0.0, "dapple": 0.0, "roan": 0.6, "patches": 0.0, "socks": 0.1, "belly_amount": 0.8,
		"mane_root": Color(0.12, 0.08, 0.06), "mane_tip": Color(0.26, 0.17, 0.12)}
]

const WHITE := Color(0.9, 0.88, 0.82)
const HOOF := Color(0.075, 0.055, 0.045)

const FIXED := {
	"dark": Color(0.025, 0.02, 0.02),
	"leather": Color(0.22, 0.105, 0.045),
	"cloth": Color(0.30, 0.055, 0.035),
	"metal": Color(0.42, 0.43, 0.44)
}

static var _model: Dictionary = {}          # pieza -> {"parent", "kind", "mesh", "shell_mesh"}
static var _fur_mats: Dictionary = {}
static var _hair_mats: Dictionary = {}
static var _mats: Dictionary = {}
static var _eye_mat: StandardMaterial3D


static func coat_name(coat: int) -> String:
	return String(COATS[coat % COATS.size()]["name"])


## Arma el caballo. coat: índice en COATS. saddled: con silla de montar.
static func make(coat: int = 0, saddled: bool = false) -> Node3D:
	_load_model()
	var root := Node3D.new()
	root.name = "Visual"
	var nodes := {"visual": root}
	for pv in PIVOTS:
		var n := Node3D.new()
		n.name = pv[0]
		n.position = pv[2]
		nodes[pv[1]].add_child(n)
		nodes[pv[0]] = n

	var fur := _fur_material(coat)
	var hair := _hair_material(coat)
	for part_name in _model:
		var p: Dictionary = _model[part_name]
		var parent: Node3D = nodes[p["parent"]]
		var mi := MeshInstance3D.new()
		mi.name = part_name
		mi.mesh = p["mesh"]
		var kind: int = p["kind"]
		if kind == 2:
			mi.material_override = hair
		elif kind == 3:
			mi.material_override = _eye_material()
		else:
			mi.material_override = fur
		parent.add_child(mi)
		if kind == 0 and p.has("shell_mesh"):
			var sh := MeshInstance3D.new()
			sh.name = part_name + "_pelo"
			sh.mesh = p["shell_mesh"]
			sh.material_override = fur
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh.visibility_range_end = SHELL_DISTANCE
			sh.visibility_range_end_margin = 4.0
			parent.add_child(sh)

	if saddled:
		for part in SADDLE_PARTS:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(String(part["t"]), part["d"])
			mi.material_override = _material(FIXED[part["c"]])
			mi.position = part["pos"]
			mi.rotation_degrees = part["rot"]
			mi.scale = part["sc"]
			nodes[part["p"]].add_child(mi)

	root.set_meta("pivots", nodes)
	return root


## Le pone la silla y el equipo a un caballo que ya está armado (por ejemplo, al domarlo).
## root: el Node3D que devolvió make().
static func add_saddle(root: Node3D) -> void:
	var nodes: Dictionary = root.get_meta("pivots")
	for part in SADDLE_PARTS:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(String(part["t"]), part["d"])
		mi.material_override = _material(FIXED[part["c"]])
		mi.position = part["pos"]
		mi.rotation_degrees = part["rot"]
		mi.scale = part["sc"]
		nodes[part["p"]].add_child(mi)


# ------------------------------------------------------------------ materiales

static func _fur_material(coat: int) -> ShaderMaterial:
	var idx := coat % COATS.size()
	if _fur_mats.has(idx):
		return _fur_mats[idx]
	var cd: Dictionary = COATS[idx]
	var m := ShaderMaterial.new()
	m.shader = COAT_SHADER
	m.set_shader_parameter("coat_base", cd["base"])
	m.set_shader_parameter("coat_belly", cd["belly"])
	m.set_shader_parameter("coat_points", cd["points"])
	m.set_shader_parameter("coat_dorsal", cd["dorsal"])
	m.set_shader_parameter("coat_white", WHITE)
	m.set_shader_parameter("hoof_color", HOOF)
	m.set_shader_parameter("points_amount", cd["points_amount"])
	m.set_shader_parameter("dorsal_amount", cd["dorsal_amount"])
	m.set_shader_parameter("dapple_amount", cd["dapple"])
	m.set_shader_parameter("roan_amount", cd["roan"])
	m.set_shader_parameter("patch_amount", cd["patches"])
	m.set_shader_parameter("socks_amount", cd["socks"])
	m.set_shader_parameter("belly_amount", cd["belly_amount"])
	m.set_shader_parameter("seed", 1.0 + idx * 7.3)
	_fur_mats[idx] = m
	return m


static func _hair_material(coat: int) -> ShaderMaterial:
	var idx := coat % COATS.size()
	if _hair_mats.has(idx):
		return _hair_mats[idx]
	var cd: Dictionary = COATS[idx]
	var m := ShaderMaterial.new()
	m.shader = HAIR_SHADER
	m.set_shader_parameter("hair_root", cd["mane_root"])
	m.set_shader_parameter("hair_tip", cd["mane_tip"])
	_hair_mats[idx] = m
	return m


static func _eye_material() -> StandardMaterial3D:
	if _eye_mat == null:
		_eye_mat = StandardMaterial3D.new()
		_eye_mat.albedo_color = Color(0.03, 0.022, 0.02)
		_eye_mat.roughness = 0.12
		_eye_mat.specular = 1.0
	return _eye_mat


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


# ---------------------------------------------------------------- modelo

## Lee assets/horse/horse_model.bin (una sola vez) y arma una malla por pieza.
## Formato: "HRS1", int32 cantidad de piezas y, por pieza: nombre (24 bytes), pivote padre (16 bytes), int32 tipo,
## int32 vértices, int32 índices, y los arreglos float32 de posiciones (3), normales (3), colores (4) y
## posición en el cuerpo (3), seguidos de los índices int32.
static func _load_model() -> void:
	if not _model.is_empty():
		return
	var f := FileAccess.open(MODEL_PATH, FileAccess.READ)
	if f == null:
		push_error("No se encontró el modelo del caballo: " + MODEL_PATH)
		return
	var buf := f.get_buffer(f.get_length())
	f.close()
	if buf.slice(0, 4).get_string_from_ascii() != "HRS1":
		push_error("El modelo del caballo tiene un formato que no reconozco: " + MODEL_PATH)
		return
	var count := buf.decode_s32(4)
	var off := 8
	for i in count:
		var part_name := buf.slice(off, off + 24).get_string_from_ascii().strip_edges()
		var parent := buf.slice(off + 24, off + 40).get_string_from_ascii().strip_edges()
		var kind := buf.decode_s32(off + 40)
		var nv := buf.decode_s32(off + 44)
		var ni := buf.decode_s32(off + 48)
		off += 52
		var pos_f := buf.slice(off, off + nv * 12).to_float32_array()
		off += nv * 12
		var nrm_f := buf.slice(off, off + nv * 12).to_float32_array()
		off += nv * 12
		var col_f := buf.slice(off, off + nv * 16).to_float32_array()
		off += nv * 16
		var hp_f := buf.slice(off, off + nv * 12).to_float32_array()
		off += nv * 12
		var idx := buf.slice(off, off + ni * 4).to_int32_array()
		off += ni * 4

		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		verts.resize(nv)
		norms.resize(nv)
		cols.resize(nv)
		uv.resize(nv)
		uv2.resize(nv)
		for v in nv:
			verts[v] = Vector3(pos_f[v * 3], pos_f[v * 3 + 1], pos_f[v * 3 + 2])
			norms[v] = Vector3(nrm_f[v * 3], nrm_f[v * 3 + 1], nrm_f[v * 3 + 2])
			cols[v] = Color(col_f[v * 4], col_f[v * 4 + 1], col_f[v * 4 + 2], col_f[v * 4 + 3])
			uv[v] = Vector2(hp_f[v * 3], hp_f[v * 3 + 1])
			uv2[v] = Vector2(hp_f[v * 3 + 2], 0.0)

		var entry := {"parent": parent, "kind": kind}
		entry["mesh"] = _make_mesh(verts, norms, cols, uv, uv2, idx)

		# Capas de pelo: la misma malla repetida, con UV2.y = 0..1 (qué tan afuera está cada capa).
		if kind == 0 and FUR_SHELLS > 0:
			var sv := PackedVector3Array()
			var sn := PackedVector3Array()
			var sc := PackedColorArray()
			var su := PackedVector2Array()
			var su2 := PackedVector2Array()
			var si := PackedInt32Array()
			for k in FUR_SHELLS:
				var shell := float(k + 1) / float(FUR_SHELLS)
				sv.append_array(verts)
				sn.append_array(norms)
				sc.append_array(cols)
				su.append_array(uv)
				var layer := PackedVector2Array()
				layer.resize(nv)
				for v in nv:
					layer[v] = Vector2(uv2[v].x, shell)
				su2.append_array(layer)
				var shifted := PackedInt32Array()
				shifted.resize(ni)
				for j in ni:
					shifted[j] = idx[j] + k * nv
				si.append_array(shifted)
			entry["shell_mesh"] = _make_mesh(sv, sn, sc, su, su2, si)
		_model[part_name] = entry


static func _make_mesh(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray,
		uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _mesh(kind: String, d: Array) -> Mesh:
	match kind:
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


# ------------------------------------------------------------------ palenque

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
