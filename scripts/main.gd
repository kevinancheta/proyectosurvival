extends Node3D
## Escena principal: genera el terreno, los árboles y las rocas, y pone al jugador.
## Todo se crea por código para que sea fácil de ajustar con las constantes de abajo.

const PlayerScript := preload("res://scripts/player.gd")
const DayNightScript := preload("res://scripts/day_night.gd")
const TreeFactory := preload("res://scripts/tree_factory.gd")
const HarvestableScript := preload("res://scripts/harvestable.gd")
const SettlementsScript := preload("res://scripts/settlements.gd")
const WorldMapScript := preload("res://scripts/world_map.gd")
const PackTreesScript := preload("res://scripts/pack_trees.gd")
const TerrainMaterial := preload("res://scripts/terrain_material.gd")
const WaterBuilderScript := preload("res://scripts/water_builder.gd")
const KingdomsScript := preload("res://scripts/kingdoms.gd")

const WORLD_SIZE := WorldMapScript.WORLD_SIZE   # metros por lado (2000 = 2 x 2 km)
const CELL_STEP := 4.0      # metros por cuadro del terreno (más chico = más detalle y más lento)
const CHUNK_CELLS := 25     # cuadros por lado de cada chunk (25 x 4 m = 100 m)
const TREE_COUNT := 3200
const VEG_CELL := 128.0      # los árboles realistas se agrupan en celdas de este tamaño (para los niveles de detalle)
const BUSH_COUNT := 1500
const ROCK_COUNT := 900
const GRASS_COUNT := 30000  # matas de pasto en la zona central (ver _scatter_grass)
const CLEARING_RADIUS := WorldMapScript.CLEARING_RADIUS  # claro plano donde aparece el jugador

const TREE_HITS := 6        # golpes para talar un árbol
const ROCK_HITS := 4        # golpes para romper una roca
const ROCK_DROPS := 2       # piedras extra al romperla (cada golpe ya suelta una)
# Troncos que suelta cada tipo de árbol: 3 pinos, 2 robles, 1 seco.
const TREE_DROPS := [3, 3, 3, 4, 4, 2]

var _forest_noise := FastNoiseLite.new()
var _color_noise := FastNoiseLite.new()
var _region_col := PackedColorArray()   # color base de cada región en una grilla gruesa (cada 16 m)
var _region_n := 0
var _heights := PackedFloat32Array()   # altura del terreno en cada vértice de la grilla
var _grid_n := 0                       # vértices por lado de la grilla
var _site_heights: Array[float] = []   # altura plana de cada zona de Settlements.SITES
var settlement_info := {}              # lo que devuelve Settlements.build (casas, castillo, etc.)
var water_info := {}                   # lo que devuelve WaterBuilder.build (ríos, lagos y puentes)
var _day_night
var _player
var _harvest_root: Node3D
var _clock_label: Label
var _inv_label: Label
var _target_label: Label
var _build_label: Label
var _msg_box: VBoxContainer
var _slot_styles := {}   # estilo de cada casilla de herramienta, para marcar la activa


func _ready() -> void:
	# El mundo es fijo: la misma semilla en cada partida (y en cada cliente del futuro servidor).
	# El azar del juego (golpes, caídas) se reactiva al final con randomize().
	seed(WorldMapScript.SEED)
	_forest_noise.seed = WorldMapScript.SEED + 10
	_forest_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest_noise.frequency = 0.012

	_color_noise.seed = WorldMapScript.SEED + 11
	_color_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_color_noise.frequency = 0.02

	_grid_n = int(WORLD_SIZE / CELL_STEP) + 1

	# Altura plana de la aldea y del castillo (el castillo va sobre una loma).
	for s in SettlementsScript.SITES:
		var c: Vector2 = s["pos"]
		_site_heights.append(base_height_at(c.x, c.y) + float(s["lift"]))

	_day_night = DayNightScript.new()
	add_child(_day_night)

	_harvest_root = Node3D.new()
	_harvest_root.name = "Harvestables"
	add_child(_harvest_root)

	_bake_heights()
	_build_terrain()
	_build_sea()
	_build_boundary()
	settlement_info = SettlementsScript.build(self, self)
	water_info = WaterBuilderScript.build(self, self)
	_scatter_nature()
	_scatter_grass()
	_spawn_player()
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	add_child(buildings)
	_player.setup_building(self, buildings)
	_build_hud()
	randomize()


func _process(_delta: float) -> void:
	_clock_label.text = "Día %d  ·  %s" % [_day_night.day, _day_night.get_clock_text()]


# ---------------------------------------------------------------- terreno

## Altura del terreno en un punto (x, z). Lee la grilla ya calculada con la misma triangulación
## que la malla, así que coincide exactamente con lo que se ve y con lo que se pisa.
func height_at(x: float, z: float) -> float:
	if _heights.is_empty():
		return _compute_height(x, z)
	var half := WORLD_SIZE / 2.0
	var n := _grid_n
	var fx := clampf((x + half) / CELL_STEP, 0.0, float(n - 1) - 0.0001)
	var fz := clampf((z + half) / CELL_STEP, 0.0, float(n - 1) - 0.0001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - float(i)
	var v := fz - float(j)
	var ha := _heights[j * n + i]
	var hb := _heights[j * n + i + 1]
	var hc := _heights[(j + 1) * n + i + 1]
	var hd := _heights[(j + 1) * n + i]
	if v <= u:
		return ha + u * (hb - ha) + v * (hc - hb)
	return ha + u * (hc - hd) + v * (hd - ha)


## Terreno natural más las zonas aplanadas para la aldea y el castillo (sin leer la grilla).
func _compute_height(x: float, z: float) -> float:
	var h := base_height_at(x, z)
	var p := Vector2(x, z)
	for i in SettlementsScript.SITES.size():
		var s: Dictionary = SettlementsScript.SITES[i]
		var c: Vector2 = s["pos"]
		var wgt := 1.0 - smoothstep(float(s["r"]), float(s["r"]) + float(s["blend"]), p.distance_to(c))
		if wgt > 0.0:
			h = lerpf(h, _site_heights[i], wgt)
	return h


## El terreno natural, sin aplanar para las construcciones (lo define WorldMap).
func base_height_at(x: float, z: float) -> float:
	return WorldMapScript.height(x, z)


func _bake_heights() -> void:
	var n := _grid_n
	var half := WORLD_SIZE / 2.0
	_heights.resize(n * n)
	for j in n:
		var z := -half + j * CELL_STEP
		for i in n:
			_heights[j * n + i] = _compute_height(-half + i * CELL_STEP, z)


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.0
	var hl := height_at(x - e, z)
	var hr := height_at(x + e, z)
	var hd := height_at(x, z - e)
	var hu := height_at(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()


const REGION_COL_STEP := 4   # la grilla de colores de región es 4 veces más gruesa que la del terreno (16 m)


func _build_terrain() -> void:
	var mat := TerrainMaterial.make(WorldMapScript.SEED)
	_bake_region_colors()

	var terrain := Node3D.new()
	terrain.name = "Terrain"
	add_child(terrain)
	var chunks := int(WORLD_SIZE / CELL_STEP) / CHUNK_CELLS
	for cz in chunks:
		for cx in chunks:
			_build_chunk(terrain, cx, cz, mat)


## Color base de cada región, calculado una vez en una grilla gruesa e interpolado después (es muy lento de calcular).
func _bake_region_colors() -> void:
	var half := WORLD_SIZE / 2.0
	_region_n = (_grid_n - 1) / REGION_COL_STEP + 2
	_region_col.resize(_region_n * _region_n)
	var step := CELL_STEP * REGION_COL_STEP
	for j in _region_n:
		for i in _region_n:
			_region_col[j * _region_n + i] = WorldMapScript.blend_color(Vector2(-half + i * step, -half + j * step))


func _region_color_at(gi: int, gj: int) -> Color:
	var fi := float(gi) / REGION_COL_STEP
	var fj := float(gj) / REGION_COL_STEP
	var i := int(fi)
	var j := int(fj)
	var u := fi - i
	var v := fj - j
	var c00: Color = _region_col[j * _region_n + i]
	var c10: Color = _region_col[j * _region_n + i + 1]
	var c01: Color = _region_col[(j + 1) * _region_n + i]
	var c11: Color = _region_col[(j + 1) * _region_n + i + 1]
	return c00.lerp(c10, u).lerp(c01.lerp(c11, u), v)


## Normal del terreno en un nodo de la grilla (diferencias entre vecinos): da una superficie suave, sin facetas.
func _grid_normal(gi: int, gj: int) -> Vector3:
	var n := _grid_n
	var il := maxi(gi - 1, 0)
	var ir := mini(gi + 1, n - 1)
	var jd := maxi(gj - 1, 0)
	var ju := mini(gj + 1, n - 1)
	var hl: float = _heights[gj * n + il]
	var hr: float = _heights[gj * n + ir]
	var hd: float = _heights[jd * n + gi]
	var hu: float = _heights[ju * n + gi]
	return Vector3((hl - hr) / float(ir - il), CELL_STEP, (hd - hu) / float(ju - jd)).normalized()


## Un chunk de CHUNK_CELLS x CHUNK_CELLS cuadros, con su propia malla y colisión. Los vértices se comparten
## (malla indexada) y llevan normal suave, color de la región y los pesos de cada capa de suelo.
func _build_chunk(parent: Node3D, cx: int, cz: int, mat: Material) -> void:
	var n := _grid_n
	var half := WORLD_SIZE / 2.0
	var side := CHUNK_CELLS + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv1 := PackedVector2Array()
	var uv2 := PackedVector2Array()
	verts.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	uv1.resize(side * side)
	uv2.resize(side * side)
	for vj in side:
		for vi in side:
			var gi := cx * CHUNK_CELLS + vi
			var gj := cz * CHUNK_CELLS + vj
			var x := -half + gi * CELL_STEP
			var z := -half + gj * CELL_STEP
			var h: float = _heights[gj * n + gi]
			var nrm := _grid_normal(gi, gj)
			var w := _terrain_weights(x, z, h, nrm)
			var k := vj * side + vi
			verts[k] = Vector3(x, h, z)
			normals[k] = nrm
			colors[k] = _region_color_at(gi, gj)
			uv1[k] = Vector2(w.x, w.y)
			uv2[k] = Vector2(w.z, w.w)
	var idx := PackedInt32Array()
	idx.resize(CHUNK_CELLS * CHUNK_CELLS * 6)
	var t := 0
	for cj in CHUNK_CELLS:
		for ci in CHUNK_CELLS:
			var a := cj * side + ci          # (i, j)
			var b := a + 1                   # (i+1, j)
			var d := a + side                # (i, j+1)
			var c := d + 1                   # (i+1, j+1)
			# Misma diagonal que height_at: triángulos (a, b, c) y (a, c, d)
			idx[t] = a; idx[t + 1] = b; idx[t + 2] = c
			idx[t + 3] = a; idx[t + 4] = c; idx[t + 5] = d
			t += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv1
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Chunk_%d_%d" % [cx, cz]
	mi.mesh = mesh
	parent.add_child(mi)
	mi.create_trimesh_collision()


## Mar del sur: un plano al nivel del mar que cubre la costa (no tiene colisión).
func _build_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(WORLD_SIZE + 600.0, 800.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.10, 0.27, 0.36, 0.80)
	mat.roughness = 0.12
	mat.metallic = 0.2
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	sea.position = Vector3(0.0, WorldMapScript.SEA_LEVEL, 600.0 + 400.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


## Paredes invisibles en el borde del mundo (la cordillera ya lo cierra casi todo; el mar no).
func _build_boundary() -> void:
	var half := WORLD_SIZE / 2.0
	var thick := 20.0
	var tall := 600.0
	var specs := [
		["North", Vector3(0.0, 0.0, -half - thick * 0.5), Vector3(WORLD_SIZE + thick * 2.0, tall, thick)],
		["South", Vector3(0.0, 0.0, half + thick * 0.5), Vector3(WORLD_SIZE + thick * 2.0, tall, thick)],
		["West", Vector3(-half - thick * 0.5, 0.0, 0.0), Vector3(thick, tall, WORLD_SIZE)],
		["East", Vector3(half + thick * 0.5, 0.0, 0.0), Vector3(thick, tall, WORLD_SIZE)],
	]
	for sp in specs:
		var body := StaticBody3D.new()
		body.name = "Border" + str(sp[0])
		body.position = sp[1]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = sp[2]
		cs.shape = box
		body.add_child(cs)
		add_child(body)


## Cuánto vale cada capa del suelo en un punto: (camino de tierra, arena, roca, nieve), de 0 a 1.
## El shader del terreno las mezcla con sus texturas; el pasto es lo que queda (con el color de la región).
func _terrain_weights(x: float, z: float, h: float, n: Vector3) -> Vector4:
	var road := 0.0
	# Caminos de tierra, con el borde irregular (solo cerca de la red de caminos)
	if x > -12.0 and x < 140.0 and z > -125.0 and z < 50.0:
		var rd := SettlementsScript.road_distance(x, z) - _color_noise.get_noise_2d(x * 3.0, z * 3.0) * 0.9
		road = 1.0 - smoothstep(1.8, 3.4, rd)
	# Playa: arena en la franja de costa y bajo el agua
	var sand := 0.0
	if z > 500.0:
		var coast := WorldMapScript.coast_start(x)
		sand = smoothstep(coast - 150.0, coast - 60.0, z) * (1.0 - smoothstep(WorldMapScript.SEA_LEVEL + 3.0, WorldMapScript.SEA_LEVEL + 7.0, h))
	# Agua: fondo y orilla mojada de arena (se ve a través del agua), barro un poco más afuera
	var wd := WorldMapScript.water_distance(x, z)
	if wd < 6.0:
		var bed := 1.0 - smoothstep(-0.5, 1.0, wd)
		sand = maxf(sand, bed)
		road = maxf(road, (1.0 - smoothstep(0.5, 6.0, wd)) * 0.8 * (1.0 - bed))
	# Roca: las pendientes y las alturas grandes (las montañas)
	var rock := maxf(1.0 - smoothstep(0.70, 0.88, n.y), smoothstep(55.0, 100.0, h))
	# Nieve en las cumbres, sobre todo en lo llano
	var snow_line := WorldMapScript.SNOW_LINE + _color_noise.get_noise_2d(x * 2.0, z * 2.0) * 9.0
	var snow := smoothstep(snow_line, snow_line + 12.0, h) * smoothstep(0.55, 0.8, n.y)
	# En la nieve y la arena no asoma la roca ni el camino
	rock *= 1.0 - snow
	road *= 1.0 - sand
	return Vector4(road, sand, rock, snow)


# ---------------------------------------------------------- árboles y rocas

func _scatter_nature() -> void:
	var limit := WORLD_SIZE / 2.0 - 50.0

	# --- Árboles: varias formas distintas (3 pinos, 2 robles, 1 seco) para que no se repitan.
	var meshes: Array[Mesh] = []
	for i in 3:
		meshes.append(TreeFactory.make_pine(randi()))
	for i in 2:
		meshes.append(TreeFactory.make_oak(randi()))
	meshes.append(TreeFactory.make_dead(randi()))
	for i in 2:
		meshes.append(TreeFactory.make_sapling(randi()))   # árboles finos: dan palos

	# Árboles realistas del pack (assets/trees). Reemplazan a los pinos y robles hechos por código (tipos 0-4);
	# si faltan los archivos, quedan los de código. El seco y los finos siguen siendo los de siempre.
	var pack: Array = []
	if PackTreesScript.available():
		pack = PackTreesScript.load_all()
		for i in pack.size():
			meshes[i] = pack[i]["lods"][0]

	var xforms: Array = []
	var tints: Array = []
	for i in meshes.size():
		xforms.append([])
		tints.append([])

	var pine_shape := CylinderShape3D.new()
	pine_shape.radius = 0.5
	pine_shape.height = 6.0
	var oak_shape := CylinderShape3D.new()
	oak_shape.radius = 0.75
	oak_shape.height = 4.0

	var sapling_shape := CylinderShape3D.new()
	sapling_shape.radius = 0.3
	sapling_shape.height = 3.0

	var pack_shapes: Array = []   # colisión del tronco de cada árbol del pack
	for i in pack.size():
		var ps := CylinderShape3D.new()
		ps.radius = float(pack[i]["trunk_radius"])
		ps.height = 6.0
		pack_shapes.append(ps)

	var tree_records: Array = []   # uno por árbol: qué forma es, cuál instancia, dónde
	var placed := 0
	var attempts := 0
	while placed < TREE_COUNT and attempts < TREE_COUNT * 20:
		attempts += 1
		var x := randf_range(-limit, limit)
		var z := randf_range(-limit, limit)
		if Vector2(x, z).length() < CLEARING_RADIUS or SettlementsScript.blocked(x, z, 3.0):
			continue
		var y := height_at(x, z)
		# Cuánto bosque hay depende de la región, la altura y la cercanía al mar.
		if randf() > WorldMapScript.tree_density(x, z, y):
			continue
		# Bosques densos donde el ruido es alto, claros donde es bajo.
		if _forest_noise.get_noise_2d(x, z) < -0.15 and randf() > 0.15:
			continue
		if normal_at(x, z).y < 0.82:
			continue

		var mix := WorldMapScript.tree_mix(x, z)   # (robles, secos) según la región
		var kind := randi() % 3        # pinos
		var shape := pine_shape
		if randf() < mix.y:
			kind = 5                   # árbol seco
		elif randf() < mix.x:
			kind = 3 + randi() % 2     # robles
			shape = oak_shape

		if kind != 5 and randf() < 0.22:
			kind = 6 + randi() % 2     # árbol fino
			shape = sapling_shape

		var s := randf_range(0.8, 1.5)
		if not pack.is_empty() and kind < 5:
			s = randf_range(0.75, 1.3) * float(pack[kind]["scale"])
			shape = pack_shapes[kind]
		var basis := Basis(Vector3.UP, randf() * TAU) \
			* Basis(Vector3.RIGHT, randf_range(-0.05, 0.05)) \
			* Basis(Vector3.BACK, randf_range(-0.05, 0.05)) \
			* Basis.from_scale(Vector3(s, s, s))
		var xform := Transform3D(basis, Vector3(x, y, z))
		var tint := Color(randf_range(0.85, 1.0), randf_range(0.88, 1.0), randf_range(0.82, 0.98))
		xforms[kind].append(xform)
		tints[kind].append(tint)
		tree_records.append({
			"kind": kind, "index": xforms[kind].size() - 1,
			"xf": xform, "tint": tint, "shape": shape, "s": s,
		})
		placed += 1

	var tree_mat := TreeFactory.make_material()
	var tree_mms: Array = []
	for i in meshes.size():
		if not pack.is_empty() and i < 5:
			tree_mms.append(null)    # los del pack se dibujan por celdas con niveles de detalle (abajo)
			continue
		tree_mms.append(_add_multimesh(meshes[i], tree_mat, xforms[i], tints[i]))
	var lod_info: Array = _build_tree_lods(pack, tree_records) if not pack.is_empty() else []

	# Cada árbol se vuelve algo que se puede talar.
	for ri in tree_records.size():
		var r: Dictionary = tree_records[ri]
		var k: int = r["kind"]
		var shape: CylinderShape3D = r["shape"]
		var t: Transform3D = r["xf"]
		var h = HarvestableScript.new()
		h.kind = "tree"
		if k >= 6:
			h.max_hp = 2.0
			h.drops = 4
			h.item_drop = "Palo"
			h.label = "Talar árbol fino (palos)"
			h.trunk_radius = 0.16 * float(r["s"])   # tocón fino, como el tronco
		else:
			h.max_hp = TREE_HITS
			h.drops = TREE_DROPS[k]
			h.stick_drops = 2
		h.mm = tree_mms[k]
		h.index = r["index"]
		h.xf = t
		h.mesh = meshes[k]
		h.material = tree_mat
		h.tint = r["tint"]
		if not pack.is_empty() and k < 5:
			var pk: Dictionary = pack[k]
			var rel := float(r["s"]) / float(pk["scale"])     # tamaño de este árbol respecto al promedio
			h.drops = maxi(3, roundi(float(pk["drops"]) * rel))   # más grande = más troncos
			h.trunk_radius = float(pk["trunk_raw"]) * float(r["s"])
			h.wood_color = pk["wood_color"]
		if not lod_info.is_empty() and lod_info[ri] != null:
			var refs: Array = lod_info[ri]
			h.mm = refs[0][0]
			h.index = refs[0][1]
			h.lod_refs = refs.slice(1)
			h.material = null        # el árbol que cae usa los materiales del propio modelo
		h.position = t.origin
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(0.0, shape.height * 0.5, 0.0)
		h.add_child(cs)
		_harvest_root.add_child(h)

	# --- Arbustos (sin colisión, para decorar el suelo del bosque)
	var bush_meshes: Array[Mesh] = [TreeFactory.make_bush(randi()), TreeFactory.make_bush(randi())]
	var bush_xf: Array = [[], []]
	var bush_tint: Array = [[], []]
	var bush_records: Array = []
	var bushes := 0
	attempts = 0
	while bushes < BUSH_COUNT and attempts < BUSH_COUNT * 20:
		attempts += 1
		var x := randf_range(-limit, limit)
		var z := randf_range(-limit, limit)
		if Vector2(x, z).length() < 10.0 or SettlementsScript.blocked(x, z, 1.0) or WorldMapScript.blocked_by_water(x, z):
			continue
		if _forest_noise.get_noise_2d(x, z) < -0.25:
			continue
		var by := height_at(x, z)
		if randf() > clampf(WorldMapScript.tree_density(x, z, by) * 1.1 + 0.04, 0.0, 1.0):
			continue
		if normal_at(x, z).y < 0.85:
			continue
		var k := randi() % 2
		var s := randf_range(0.8, 1.6)
		var basis := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(s, s, s))
		bush_xf[k].append(Transform3D(basis, Vector3(x, height_at(x, z), z)))
		bush_records.append({"k": k, "index": bush_xf[k].size() - 1, "xf": bush_xf[k][-1], "s": s})
		bush_tint[k].append(Color(randf_range(0.8, 1.0), randf_range(0.85, 1.05), randf_range(0.8, 1.0)))
		bushes += 1
	var bush_mms: Array = []
	for k in 2:
		bush_mms.append(_add_multimesh(bush_meshes[k], tree_mat, bush_xf[k], bush_tint[k]))
	# Los arbustos se cortan con cualquier herramienta y dan palos. Su colisión está en la capa 16:
	# la ven los golpes pero el jugador la atraviesa.
	for r in bush_records:
		var bk: int = r["k"]
		if bush_mms[bk] == null:
			continue
		var bt: Transform3D = r["xf"]
		var bh = HarvestableScript.new()
		bh.kind = "bush"
		bh.drops = 2
		bh.mm = bush_mms[bk]
		bh.index = r["index"]
		bh.xf = bt
		bh.position = bt.origin
		bh.collision_layer = 16
		var bs := SphereShape3D.new()
		bs.radius = 0.7 * float(r["s"])
		var bcs := CollisionShape3D.new()
		bcs.shape = bs
		bcs.position = Vector3(0.0, 0.5, 0.0)
		bh.add_child(bcs)
		_harvest_root.add_child(bh)

	# --- Rocas
	var rock_xf: Array[Transform3D] = []
	var rock_radius: Array[float] = []
	var rock_color: Array = []
	var rock_ore: Array[String] = []        # mineral de cada roca ("" = roca común); depende del reino
	var rocks := 0
	attempts = 0
	while rocks < ROCK_COUNT and attempts < ROCK_COUNT * 20:
		attempts += 1
		var x := randf_range(-limit, limit)
		var z := randf_range(-limit, limit)
		if Vector2(x, z).length() < CLEARING_RADIUS * 0.6 or SettlementsScript.blocked(x, z, 2.0):
			continue
		var y := height_at(x, z)
		if randf() > WorldMapScript.rock_density(x, z, y):
			continue
		var sx := randf_range(0.8, 2.4)
		var sy := randf_range(0.6, 1.5)
		var sz := randf_range(0.8, 2.4)
		var basis := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(sx, sy, sz))
		rock_xf.append(Transform3D(basis, Vector3(x, y + sy * 0.3, z)))
		rock_radius.append(maxf(sx, sz) * 0.85)
		# Roca con mineral: el tipo depende del reino (hierro, plata, cobre, oro...) y tiñe la roca.
		var ore := ""
		if randf() < WorldMapScript.ore_chance(x, z):
			ore = WorldMapScript.ore_item(x, z, randf())
		rock_ore.append(ore)
		var g := randf_range(0.92, 1.05)
		rock_color.append(KingdomsScript.ore_color(ore) * g if ore != "" else Color(0.48 * g, 0.47 * g, 0.46 * g))
		rocks += 1

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 2.0
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 4
	var rock_mat := StandardMaterial3D.new()
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.vertex_color_is_srgb = true
	rock_mat.roughness = 1.0
	var rock_mm := _add_multimesh(rock_mesh, rock_mat, rock_xf, rock_color)

	for i in rock_xf.size():
		var h = HarvestableScript.new()
		h.kind = "rock"
		h.max_hp = ROCK_HITS
		h.drops = ROCK_DROPS
		if rock_ore[i] != "":
			h.ore_drops = 2
			h.ore_item = rock_ore[i]
			h.label = "Picar roca con " + rock_ore[i].to_lower()
		h.mm = rock_mm
		h.index = i
		h.xf = rock_xf[i]
		h.position = rock_xf[i].origin
		var sphere := SphereShape3D.new()
		sphere.radius = rock_radius[i]
		var cs := CollisionShape3D.new()
		cs.shape = sphere
		h.add_child(cs)
		_harvest_root.add_child(h)


## Dibuja los árboles del pack en celdas de VEG_CELL metros. Cada celda y tipo de árbol lleva un MultiMesh por
## nivel de detalle (cerca / medio / lejos / billboard) y el motor muestra el que corresponde según la distancia.
## Devuelve, por cada registro de árbol, la lista [[MultiMesh, índice], ...] (null si no es del pack).
func _build_tree_lods(pack: Array, records: Array) -> Array:
	var forest := Node3D.new()
	forest.name = "Forest"
	add_child(forest)
	var out: Array = []
	out.resize(records.size())
	var groups := {}
	for ri in records.size():
		var r: Dictionary = records[ri]
		var k: int = r["kind"]
		if k >= 5:
			continue
		var o: Vector3 = (r["xf"] as Transform3D).origin
		var key := Vector3i(floori(o.x / VEG_CELL), k, floori(o.z / VEG_CELL))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(ri)
	for key in groups:
		var ids: Array = groups[key]
		var info: Dictionary = pack[(key as Vector3i).y]
		var lods: Array = info["lods"]
		# Tramos de distancia de cada nivel (el último termina donde empieza el billboard).
		var ends: Array = [110.0, 300.0, 650.0]
		if lods.size() == 2:
			ends = [130.0, 400.0]
		elif lods.size() == 1:
			ends = [180.0]
		var levels: Array = []   # [malla, desde, hasta (0 = sin límite)]
		var from := 0.0
		for i in lods.size():
			levels.append([lods[i], from, ends[i]])
			from = ends[i]
		if info["billboard"] != null:
			levels.append([info["billboard"], from, 0.0])
		else:
			levels[levels.size() - 1][2] = 0.0
		for li in levels.size():
			var lv: Array = levels[li]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = lv[0]
			mm.instance_count = ids.size()
			for j in ids.size():
				mm.set_instance_transform(j, (records[ids[j]]["xf"] as Transform3D))
				if out[ids[j]] == null:
					out[ids[j]] = []
				out[ids[j]].append([mm, j])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.visibility_range_begin = float(lv[1])
			inst.visibility_range_end = float(lv[2])
			inst.visibility_range_begin_margin = 6.0 if float(lv[1]) > 0.0 else 0.0
			inst.visibility_range_end_margin = 6.0 if float(lv[2]) > 0.0 else 0.0
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if li == 0 \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			forest.add_child(inst)
	return out


## Matas de pasto repartidas por el mapa (no van sobre construcciones ni caminos).
func _scatter_grass() -> void:
	var tufts: Array[Mesh] = [TreeFactory.make_grass(randi()), TreeFactory.make_grass(randi()), TreeFactory.make_grass(randi())]
	var xforms: Array = [[], [], []]
	var tints: Array = [[], [], []]
	# Pasto solo en la zona central (llanuras y alrededores): en todo el mapa quedaría demasiado ralo.
	var count := 0
	var attempts := 0
	while count < GRASS_COUNT and attempts < GRASS_COUNT * 6:
		attempts += 1
		var x := randf_range(-350.0, 450.0)
		var z := randf_range(-400.0, 400.0)
		if SettlementsScript.near_structure(x, z, 1.0) or SettlementsScript.road_distance(x, z) < 2.2:
			continue
		if randf() > WorldMapScript.grass_density(x, z, height_at(x, z)):
			continue
		if normal_at(x, z).y < 0.85:
			continue
		var k := randi() % 3
		var s := randf_range(0.8, 1.7)
		var basis := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(s, s * randf_range(0.8, 1.3), s))
		xforms[k].append(Transform3D(basis, Vector3(x, height_at(x, z) - 0.02, z)))
		tints[k].append(Color(randf_range(0.75, 1.0), randf_range(0.8, 1.0), randf_range(0.7, 0.95)))
		count += 1
	var mat := TreeFactory.make_grass_material()
	for k in 3:
		_add_multimesh(tufts[k], mat, xforms[k], tints[k])


## Dibuja muchas copias de una malla de una sola vez (rápido). Si se pasan colores, cada copia lleva el suyo.
func _add_multimesh(mesh: Mesh, mat: Material, transforms: Array, colors: Array = []) -> MultiMesh:
	if transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	instance.material_override = mat
	add_child(instance)
	return mm


# ------------------------------------------------------------ jugador y HUD

func _spawn_player() -> void:
	_player = PlayerScript.new()
	_player.name = "Player"
	_player.position = Vector3(0.0, height_at(0.0, 0.0) + 2.0, 0.0)
	add_child(_player)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_clock_label = _make_label(Vector2(16, 12), 24)
	layer.add_child(_clock_label)

	var help := _make_label(Vector2(16, 48), 15)
	help.text = "WASD moverte  ·  Shift correr  ·  Espacio saltar  ·  Clic izquierdo golpear  ·  1 / 2 / 3 cambiar herramienta (3 = martillo, para construir)  ·  E usar  ·  Esc soltar el mouse"
	layer.add_child(help)

	# Mira en el centro de la pantalla
	var dot := ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.8)
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 0.5
	dot.anchor_bottom = 0.5
	dot.offset_left = -2.0
	dot.offset_right = 2.0
	dot.offset_top = -2.0
	dot.offset_bottom = 2.0
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dot)

	# Qué estás apuntando ("Talar árbol", "Picar roca")
	_target_label = _make_label(Vector2.ZERO, 18)
	_target_label.anchor_left = 0.5
	_target_label.anchor_right = 0.5
	_target_label.anchor_top = 0.5
	_target_label.anchor_bottom = 0.5
	_target_label.offset_left = -300.0
	_target_label.offset_right = 300.0
	_target_label.offset_top = 16.0
	_target_label.offset_bottom = 44.0
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_target_label)

	# Qué pieza estás por construir (solo con el martillo)
	_build_label = _make_label(Vector2.ZERO, 17)
	_build_label.anchor_left = 0.5
	_build_label.anchor_right = 0.5
	_build_label.anchor_top = 1.0
	_build_label.anchor_bottom = 1.0
	_build_label.offset_left = -420.0
	_build_label.offset_right = 420.0
	_build_label.offset_top = -120.0
	_build_label.offset_bottom = -64.0
	_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_build_label)

	# Avisos tipo "+1 Tronco"
	_msg_box = VBoxContainer.new()
	_msg_box.anchor_left = 0.5
	_msg_box.anchor_right = 0.5
	_msg_box.anchor_top = 0.72
	_msg_box.anchor_bottom = 0.72
	_msg_box.offset_left = -120.0
	_msg_box.offset_right = 120.0
	_msg_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_msg_box)

	# Mochila, abajo a la izquierda
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.04, 0.55)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 16.0
	panel.offset_bottom = -16.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	_inv_label = _make_label(Vector2.ZERO, 18)
	panel.add_child(_inv_label)

	# Herramientas, abajo al centro
	var bar := HBoxContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -200.0
	bar.offset_right = 200.0
	bar.offset_bottom = -16.0
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	for entry in [["axe", "1  Hacha"], ["pickaxe", "2  Pico"], ["hammer", "3  Martillo"]]:
		var slot := PanelContainer.new()
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.05, 0.05, 0.04, 0.55)
		slot_style.set_corner_radius_all(6)
		slot_style.set_border_width_all(2)
		slot_style.content_margin_left = 14.0
		slot_style.content_margin_right = 14.0
		slot_style.content_margin_top = 8.0
		slot_style.content_margin_bottom = 8.0
		slot.add_theme_stylebox_override("panel", slot_style)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var slot_label := _make_label(Vector2.ZERO, 17)
		slot_label.text = entry[1]
		slot.add_child(slot_label)
		bar.add_child(slot)
		_slot_styles[entry[0]] = slot_style

	_player.target_changed.connect(_on_target_changed)
	_player.collected.connect(_on_collected)
	_player.tool_changed.connect(_refresh_hotbar)
	_player.builder.notice.connect(_show_message)
	_player.builder.info_changed.connect(func(t: String): _build_label.text = t)
	_refresh_hotbar(_player.current_tool)
	_player.inventory.changed.connect(_refresh_inventory)
	_refresh_inventory()


func _refresh_hotbar(active: String) -> void:
	for id in _slot_styles:
		var style: StyleBoxFlat = _slot_styles[id]
		style.border_color = Color(1.0, 0.82, 0.40, 1.0) if id == active else Color(1.0, 1.0, 1.0, 0.12)


func _on_target_changed(text: String) -> void:
	if text == "":
		_target_label.text = ""
		return
	# La primera línea es la acción del clic; las siguientes (por ejemplo "[E] Abrir") van tal cual.
	# Las líneas que empiezan con "@" se muestran tal cual.
	var lines := text.split("\n")
	for i in lines.size():
		if lines[i].begins_with("@"):
			lines[i] = lines[i].substr(1)
		elif i == 0 and lines[i] != "":
			lines[i] = "Clic izquierdo: " + lines[i]
	_target_label.text = "\n".join(lines).strip_edges()


func _on_collected(item: String, amount: int) -> void:
	_show_message("+%d %s" % [amount, item])


func _show_message(text: String) -> void:
	var label := _make_label(Vector2.ZERO, 20)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_box.add_child(label)
	var tw := label.create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(label, "modulate:a", 0.0, 0.6)
	tw.tween_callback(label.queue_free)


func _refresh_inventory() -> void:
	var items: Dictionary = _player.inventory.items
	var lines := PackedStringArray(["MOCHILA"])
	if items.is_empty():
		lines.append("vacía")
	else:
		for item in items:
			lines.append("%s  ×%d" % [item, items[item]])
	_inv_label.text = "\n".join(lines)


func _make_label(pos: Vector2, size: int) -> Label:
	var label := Label.new()
	label.position = pos
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 5)
	return label
