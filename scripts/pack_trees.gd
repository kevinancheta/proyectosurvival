extends RefCounted
## Árboles realistas del pack de modelos (.glb). Cada archivo trae varios niveles de detalle (LOD0 cerca,
## LOD1 y LOD2 más simples, y un "billboard" de pocos triángulos para la distancia).
## Si faltan los archivos de assets/trees/, available() da false y main.gd usa los árboles hechos por código.

const DIR := "res://assets/trees/"
## Tinte del follaje (la textura original es muy oscura). Los niveles lejanos y los frondosos necesitan menos.
const TINT_NEAR := Color(1.7, 2.0, 1.35)
const TINT_FAR := Color(1.15, 1.4, 0.95)
const TINT_BROADLEAF := Color(1.05, 1.3, 0.8)
## Orden = tipos de árbol 0..4 de main.gd (0-2 coníferas, 3-4 frondosos). "height" = altura media en metros,
## "trunk" = radio del tronco en metros (para el tocón, los troncos sueltos y la colisión), "wood" = color de la madera,
## "drops" = troncos que suelta al talarlo (cambia con el tamaño de cada árbol).
const SET := [
	{"file": "Picea_Abies_B.glb", "height": 20.0, "trunk": 0.58, "wood": Color(0.46, 0.31, 0.19), "drops": 6},
	{"file": "Douglas_Fir_B.glb", "height": 24.0, "trunk": 0.25, "wood": Color(0.52, 0.32, 0.20), "drops": 7},
	{"file": "Scoth_Pine_B.glb", "height": 22.0, "trunk": 0.44, "wood": Color(0.60, 0.38, 0.20), "drops": 6},
	{"file": "Oak_A.glb", "height": 15.0, "trunk": 0.77, "broadleaf": true, "wood": Color(0.40, 0.29, 0.18), "drops": 8},
	{"file": "Birch_A.glb", "height": 13.0, "trunk": 0.17, "broadleaf": true, "wood": Color(0.88, 0.85, 0.78), "drops": 5},
]


static func available() -> bool:
	for e in SET:
		if not ResourceLoader.exists(DIR + String(e["file"])):
			return false
	return true


## Devuelve, por cada árbol de SET: {"lods": [Mesh cerca, Mesh medio, ...], "billboard": Mesh, "scale", "trunk_radius"
## (colisión), "trunk_raw" (grosor real sin escalar), "wood_color" (color de sus troncos), "drops" (troncos base)}.
static func load_all() -> Array:
	var out: Array = []
	for e in SET:
		var d := _load_one(DIR + String(e["file"]), float(e["height"]), bool(e.get("broadleaf", false)))
		d["trunk_raw"] = float(e["trunk"]) / float(d["scale"])      # radio sin escalar: se multiplica por el tamaño de cada árbol
		d["trunk_radius"] = clampf(float(e["trunk"]), 0.25, 1.0)    # colisión
		d["wood_color"] = e["wood"]
		d["drops"] = int(e["drops"])
		out.append(d)
	return out


static func _load_one(path: String, target_height: float, broadleaf: bool) -> Dictionary:
	var scene: Node = (load(path) as PackedScene).instantiate()
	var lods: Array = []     # [orden, mesh]
	var billboard: Mesh = null
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var is_billboard := false
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			if mat != null and mat.resource_name.to_lower().contains("billboard"):
				is_billboard = true
		var n := String(mi.name)
		var order := 0
		var at := n.rfind("LOD")
		if at >= 0:
			order = int(n.substr(at + 3, 1))
		var tint := TINT_BROADLEAF if broadleaf else (TINT_NEAR if (order == 0 and not is_billboard) else TINT_FAR)
		var fixed := _fix_mesh(m, tint)
		if is_billboard:
			billboard = fixed
		else:
			lods.append([order, fixed])
	scene.free()
	lods.sort_custom(func(a, b): return a[0] < b[0])
	var meshes: Array = []
	for l in lods:
		meshes.append(l[1])
	var near: Mesh = meshes[0]
	var h := maxf(near.get_aabb().size.y, 0.1)
	var sc := target_height / h
	return {"lods": meshes, "billboard": billboard, "scale": sc}


## Copia la malla y arregla sus materiales: los colores de vértice del pack (viento/oclusión) teñían los
## troncos de azul, y el follaje viene con transparencia gradual (se ordena mal): se pasa a recorte.
static func _fix_mesh(src: Mesh, tint: Color) -> Mesh:
	var mesh: Mesh = src.duplicate()
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat is StandardMaterial3D:
			var m: StandardMaterial3D = mat.duplicate()
			m.vertex_color_use_as_albedo = false
			m.roughness = 1.0
			m.metallic_specular = 0.0    # sin brillo plástico: las hojas se veían grises
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				m.albedo_color = tint   # la textura del follaje es muy oscura: se aclara hacia un verde vivo
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.5
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
			mesh.surface_set_material(s, m)
	return mesh
