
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
const HudScript := preload("res://scripts/hud.gd")
const RockMaterialScript := preload("res://scripts/rock_material.gd")
const PropertyManagerScript := preload("res://scripts/property_manager.gd")
const HorseSpawnerScript := preload("res://scripts/horse_spawner.gd")

const WORLD_SIZE := WorldMapScript.WORLD_SIZE
const CELL_STEP := 4.0
const CHUNK_CELLS := 25
const TREE_COUNT := 3200
const VEG_CELL := 128.0
const BUSH_COUNT := 1500
const ROCK_COUNT := 900
const GRASS_COUNT := 30000
const CLEARING_RADIUS := WorldMapScript.CLEARING_RADIUS

const TREE_HITS := 6
const ROCK_HITS := 4
const ROCK_DROPS := 2
const TREE_DROPS := [3, 3, 3, 4, 4, 2]

var _forest_noise := FastNoiseLite.new()
var _color_noise := FastNoiseLite.new()
var _region_col := PackedColorArray()
var _region_n := 0
var _heights := PackedFloat32Array()
var _grid_n := 0
var _site_heights: Array[float] = []
var settlement_info := {}
var water_info := {}
var _day_night
var property_manager
var _player
var _harvest_root: Node3D


func _ready() -> void:
	seed(WorldMapScript.SEED)
	_forest_noise.seed = WorldMapScript.SEED + 10
	_forest_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest_noise.frequency = 0.012

	_color_noise.seed = WorldMapScript.SEED + 11
	_color_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_color_noise.frequency = 0.02

	_grid_n = int(WORLD_SIZE / CELL_STEP) + 1

	# Altura plana de la aldea y del castillo.
	for s in SettlementsScript.SITES:
		var c: Vector2 = s["pos"]
		_site_heights.append(base_height_at(c.x, c.y) + float(s["lift"]))

	_day_night = DayNightScript.new()
	add_child(_day_night)

	property_manager = PropertyManagerScript.new()
	property_manager.name = "Propiedades"
	property_manager.day_night = _day_night
	add_child(property_manager)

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

	# ---------------------------------------------------------
	# CABALLOS: generador de caballos y manadas
	# ---------------------------------------------------------
	var horses = HorseSpawnerScript.new()
	horses.name = "HorseSpawner"
	add_child(horses)
	horses.setup(self)

	var buildings := Node3D.new()
	buildings.name = "Buildings"
	add_child(buildings)

	_player.setup_building(self, buildings)

	# HUD con la mochila.
	var hud = HudScript.new()
	hud.name = "Hud"
	add_child(hud)
	hud.setup(_player, _day_night, property_manager)

	randomize()


# ---------------------------------------------------------------- terreno

## Altura del terreno en un punto (x, z).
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


## Terreno natural más las zonas aplanadas.
func _compute_height(x: float, z: float) -> float:
	var h := base_height_at(x, z)
	var p := Vector2(x, z)

	for i in SettlementsScript.SITES.size():
		var s: Dictionary = SettlementsScript.SITES[i]
		var c: Vector2 = s["pos"]
		var wgt := 1.0 - smoothstep(
			float(s["r"]),
			float(s["r"]) + float(s["blend"]),
			p.distance_to(c)
		)

		if wgt > 0.0:
			h = lerpf(h, _site_heights[i], wgt)

	return h


## El terreno natural, sin aplanar.
func base_height_at(x: float, z: float) -> float:
	return WorldMapScript.height(x, z)


func _bake_heights() -> void:
	var n := _grid_n
	var half := WORLD_SIZE / 2.0

	_heights.resize(n * n)

	for j in n:
		var z := -half + j * CELL_STEP

		for i in n:
			_heights[j * n + i] = _compute_height(
				-half + i * CELL_STEP,
				z
			)


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.0
	var hl := height_at(x - e, z)
	var hr := height_at(x + e, z)
	var hd := height_at(x, z - e)
	var hu := height_at(x, z + e)

	return Vector3(
		hl - hr,
		2.0 * e,
		hd - hu
	).normalized()


const REGION_COL_STEP := 4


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


## Colores de las regiones.
func _bake_region_colors() -> void:
	var half := WORLD_SIZE / 2.0
	_region_n = (_grid_n - 1) / REGION_COL_STEP + 2
	_region_col.resize(_region_n * _region_n)

	var step := CELL_STEP * REGION_COL_STEP

	for j in _region_n:
		for i in _region_n:
			_region_col[j * _region_n + i] = WorldMapScript.blend_color(
				Vector2(-half + i * step, -half + j * step)
			)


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

	return Vector3(
		(hl - hr) / float(ir - il),
		CELL_STEP,
		(hd - hu) / float(ju - jd)
	).normalized()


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
			var a := cj * side + ci
			var b := a + 1
			var d := a + side
			var c := d + 1

			idx[t] = a
			idx[t + 1] = b
			idx[t + 2] = c
			idx[t + 3] = a
			idx[t + 4] = c
			idx[t + 5] = d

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


## Mar del sur.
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
	sea.position = Vector3(
		0.0,
		WorldMapScript.SEA_LEVEL,
		600.0 + 400.0
	)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(sea)


## Paredes invisibles en el borde del mundo.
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


func _terrain_weights(x: float, z: float, h: float, n: Vector3) -> Vector4:
	var road := 0.0

	if x > -12.0 and x < 140.0 and z > -125.0 and z < 50.0:
		var rd := SettlementsScript.road_distance(x, z) - _color_noise.get_noise_2d(x * 3.0, z * 3.0) * 0.9
		road = 1.0 - smoothstep(1.8, 3.4, rd)

	var sand := 0.0

	if z > 500.0:
		var coast := WorldMapScript.coast_start(x)
		sand = smoothstep(coast - 150.0, coast - 60.0, z) * (1.0 - smoothstep(WorldMapScript.SEA_LEVEL + 3.0, WorldMapScript.SEA_LEVEL + 7.0, h))

	var wd := WorldMapScript.water_distance(x, z)

	if wd < 6.0:
		var bed := 1.0 - smoothstep(-0.5, 1.0, wd)
		sand = maxf(sand, bed)
		road = maxf(road, (1.0 - smoothstep(0.5, 6.0, wd)) * 0.8 * (1.0 - bed))

	var rock := maxf(
		1.0 - smoothstep(0.70, 0.88, n.y),
		smoothstep(55.0, 100.0, h)
	)

	var snow_line := WorldMapScript.SNOW_LINE + _color_noise.get_noise_2d(x * 2.0, z * 2.0) * 9.0
	var snow := smoothstep(snow_line, snow_line + 12.0, h) * smoothstep(0.55, 0.8, n.y)

	rock *= 1.0 - snow
	road *= 1.0 - sand

	return Vector4(road, sand, rock, snow)


# ---------------------------------------------------------- árboles y rocas

func _scatter_nature() -> void:
	var limit := WORLD_SIZE / 2.0 - 50.0

	var meshes: Array[Mesh] = []

	for i in 3:
		meshes.append(TreeFactory.make_pine(randi()))

	for i in 2:
		meshes.append(TreeFactory.make_oak(randi()))

	meshes.append(TreeFactory.make_dead(randi()))

	for i in 2:
		meshes.append(TreeFactory.make_sapling(randi()))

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

	var pack_shapes: Array = []

	for i in pack.size():
		var ps := CylinderShape3D.new()
		ps.radius = float(pack[i]["trunk_radius"])
		ps.height = 6.0
		pack_shapes.append(ps)

	var tree_records: Array = []
	var placed := 0
	var attempts := 0

	while placed < TREE_COUNT and attempts < TREE_COUNT * 20:
		attempts += 1

		var x := randf_range(-limit, limit)
		var z := randf_range(-limit, limit)

		if Vector2(x, z).length() < CLEARING_RADIUS or SettlementsScript.blocked(x, z, 3.0):
			continue

		var y := height_at(x, z)

		if randf() > WorldMapScript.tree_density(x, z, y):
			continue

		if _forest_noise.get_noise_2d(x, z) < -0.15 and randf() > 0.15:
			continue

		if normal_at(x, z).y < 0.82:
			continue

		var mix := WorldMapScript.tree_mix(x, z)
		var kind := randi() % 3
		var shape := pine_shape

		if randf() < mix.y:
			kind = 5
		elif randf() < mix.x:
			kind = 3 + randi() % 2
			shape = oak_shape

		if kind != 5 and randf() < 0.22:
			kind = 6 + randi() % 2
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
		var tint := Color(
			randf_range(0.85, 1.0),
			randf_range(0.88, 1.0),
			randf_range(0.82, 0.98)
		)

		xforms[kind].append(xform)
		tints[kind].append(tint)

		tree_records.append({
			"kind": kind,
			"index": xforms[kind].size() - 1,
			"xf": xform,
			"tint": tint,
			"shape": shape,
			"s": s,
		})

		placed += 1

	var tree_mat := TreeFactory.make_material()
	var tree_mms: Array = []

	for i in meshes.size():
		if not pack.is_empty() and i < 5:
			tree_mms.append(null)
			continue

		tree_mms.append(_add_multimesh(meshes[i], tree_mat, xforms[i], tints[i]))

	var lod_info: Array = _build_tree_lods(pack, tree_records) if not pack.is_empty() else []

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
			h.trunk_radius = 0.16 * float(r["s"])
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
			var rel := float(r["s"]) / float(pk["scale"])
			h.drops = maxi(3, roundi(float(pk["drops"]) * rel))
			h.trunk_radius = float(pk["trunk_raw"]) * float(r["s"])
			h.wood_color = pk["wood_color"]

		if not lod_info.is_empty() and lod_info[ri] != null:
			var refs: Array = lod_info[ri]
			h.mm = refs[0][0]
			h.index = refs[0][1]
			h.lod_refs = refs.slice(1)
			h.material = null

		h.position = t.origin

		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(0.0, shape.height * 0.5, 0.0)

		h.add_child(cs)
		_harvest_root.add_child(h)

	# Arbustos
	var bush_meshes: Array[Mesh] = [
		TreeFactory.make_bush(randi()),
		TreeFactory.make_bush(randi())
	]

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

		bush_records.append({
			"k": k,
			"index": bush_xf[k].size() - 1,
			"xf": bush_xf[k][-1],
			"s": s
		})

		bush_tint[k].append(Color(
			randf_range(0.8, 1.0),
			randf_range(0.85, 1.05),
			randf_range(0.8, 1.0)
		))

		bushes += 1

	var bush_mms: Array = []

	for k in 2:
		bush_mms.append(_add_multimesh(bush_meshes[k], tree_mat, bush_xf[k], bush_tint[k]))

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

	# Rocas
	var rock_xf: Array[Transform3D] = []
	var rock_radius: Array[float] = []
	var rock_color: Array = []
	var rock_ore: Array[String] = []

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

		var ore := ""

		if randf() < WorldMapScript.ore_chance(x, z):
			ore = WorldMapScript.ore_item(x, z, randf())

		rock_ore.append(ore)

		var g := randf_range(0.92, 1.05)
		rock_color.append(RockMaterialScript.instance_color(ore, g))   # alfa = número del mineral (0 = roca común)
		rocks += 1

	var rock_mesh := RockMaterialScript.make_mesh()   # roca angulosa e irregular (ver rock_material.gd)
	var rock_mat := RockMaterialScript.make()   # shader con vetas de mineral (ver rock_material.gd)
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


## Dibuja los árboles del pack en celdas con niveles de detalle.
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

		var ends: Array = [110.0, 300.0, 650.0]

		if lods.size() == 2:
			ends = [130.0, 400.0]
		elif lods.size() == 1:
			ends = [180.0]

		var levels: Array = []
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
				mm.set_instance_transform(j, records[ids[j]]["xf"])

				if out[ids[j]] == null:
					out[ids[j]] = []

				out[ids[j]].append([mm, j])

			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.visibility_range_begin = float(lv[1])
			inst.visibility_range_end = float(lv[2])
			inst.visibility_range_begin_margin = 6.0 if float(lv[1]) > 0.0 else 0.0
			inst.visibility_range_end_margin = 6.0 if float(lv[2]) > 0.0 else 0.0
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if li == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			forest.add_child(inst)

	return out


## Matas de pasto repartidas por el mapa.
func _scatter_grass() -> void:
	var tufts: Array[Mesh] = [
		TreeFactory.make_grass(randi()),
		TreeFactory.make_grass(randi()),
		TreeFactory.make_grass(randi())
	]

	var xforms: Array = [[], [], []]
	var tints: Array = [[], [], []]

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

		var basis := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(
			Vector3(s, s * randf_range(0.8, 1.3), s)
		)

		xforms[k].append(Transform3D(basis, Vector3(x, height_at(x, z) - 0.02, z)))

		tints[k].append(Color(
			randf_range(0.75, 1.0),
			randf_range(0.8, 1.0),
			randf_range(0.7, 0.95)
		))

		count += 1

	var mat := TreeFactory.make_grass_material()

	for k in 3:
		_add_multimesh(tufts[k], mat, xforms[k], tints[k])


## Dibuja muchas copias de una malla de una sola vez.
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

	# Equipo de prueba para las casas y para construir.
	_player.inventory.add("Moneda", 120)
	_player.inventory.add("Ganzúa", 3)
	_player.inventory.add("Palo", 250)
	_player.inventory.add("Tronco", 250)
	# Puertas y ventanas de prueba (todavía no se pueden craftear): una de cada nivel, para los marcos.
	for leaf in ["Puerta de paja", "Puerta de madera", "Puerta de piedra", "Puerta de metal",
			"Ventana de paja", "Ventana de madera", "Ventana de piedra", "Ventana de metal"]:
		_player.inventory.add(leaf, 1)
