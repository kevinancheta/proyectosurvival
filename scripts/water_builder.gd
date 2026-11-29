extends RefCounted
## Dibuja el agua del mundo (ríos, lagos y el foso de la capital) y arma los puentes. El diseño está en WaterMap; el terreno ya
## viene excavado por WorldMap.height, así que aquí solo se pone la superficie encima y los puentes.
##   Water/River_<id>, Lake_<id>, Moat_<id>   superficies transparentes (sin colisión: se puede vadear)
##   Quays/Quay_<id>                     muro de piedra en el borde interior del foso: sin él se podría vadear
##                                       el foso y entrar a la isla; así solo se entra por el puente
##   Bridges/<nombre>                    puentes con colisión (de piedra o de madera)

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const MedievalFactory := preload("res://scripts/medieval_factory.gd")
const WorldMapScript := preload("res://scripts/world_map.gd")
const WaterMapScript := preload("res://scripts/water_map.gd")

const WATER_COLOR := Color(0.11, 0.29, 0.36, 0.78)
const EDGE_OVERLAP := 1.2        # la superficie se mete bajo la orilla para que no queden huecos
const LAKE_SIDES := 56
const MOAT_SIDES := 128
const QUAY_SIDES := 96
const QUAY_TOP := 1.4              # el muro sobresale tanto del agua (más que un salto, menos que la cubierta del puente)


## Arma toda el agua. "world" es el nodo principal (necesita height_at) y "parent" donde cuelgan los nodos.
static func build(world: Node3D, parent: Node3D) -> Dictionary:
	WorldMapScript.height(0.0, 0.0)   # asegura que el mapa y el agua estén calculados
	var info := {"rivers": [], "lakes": [], "moats": [], "bridges": []}
	var root := Node3D.new()
	root.name = "Water"
	parent.add_child(root)
	var mat := make_material()
	for id in WaterMapScript.river_ids():
		var mi := MeshInstance3D.new()
		mi.name = "River_" + str(id)
		mi.mesh = river_mesh(WaterMapScript.river(id))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		info["rivers"].append(mi)
	for id in WaterMapScript.lake_ids():
		var mi := MeshInstance3D.new()
		mi.name = "Lake_" + str(id)
		mi.mesh = lake_mesh(str(id))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		info["lakes"].append(mi)

	for id in WaterMapScript.moat_ids():
		var mi := MeshInstance3D.new()
		mi.name = "Moat_" + str(id)
		mi.mesh = moat_mesh(WaterMapScript.moat(id))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		info["moats"].append(mi)

	var quays := Node3D.new()
	quays.name = "Quays"
	parent.add_child(quays)
	for id in WaterMapScript.moat_ids():
		quays.add_child(make_quay(WaterMapScript.moat(id), str(id)))

	var bridges := Node3D.new()
	bridges.name = "Bridges"
	parent.add_child(bridges)
	for spec in WaterMapScript.bridges():
		var br := make_bridge(world, spec)
		bridges.add_child(br)
		info["bridges"].append(br)
	return info


static func make_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = WATER_COLOR
	mat.roughness = 0.12
	mat.metallic = 0.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


# --------------------------------------------------------------- superficies

## Cinta de agua a lo largo del río, a la altura de su superficie en cada punto.
static func river_mesh(r: Dictionary) -> ArrayMesh:
	var pts: PackedVector2Array = r["pts"]
	var surf: PackedFloat32Array = r["surf"]
	var wid: PackedFloat32Array = r["wid"]
	var n := pts.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in n:
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, n - 1)]
		var tg := (b - a).normalized()
		var nrm := Vector2(-tg.y, tg.x)
		var half := wid[i] + EDGE_OVERLAP
		var l := pts[i] + nrm * half
		var rr := pts[i] - nrm * half
		left.append(Vector3(l.x, surf[i], l.y))
		right.append(Vector3(rr.x, surf[i], rr.y))
	for i in n - 1:
		_quad(st, left[i], right[i], left[i + 1], right[i + 1])
	return st.commit()


## Disco irregular a la altura del lago (se mete un poco bajo la orilla).
static func lake_mesh(id: String) -> ArrayMesh:
	var l := WaterMapScript.lake(id)
	var level: float = l["level"]
	var c: Vector2 = l["c"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(c.x, level, c.y)
	for i in LAKE_SIDES:
		var p0 := WaterMapScript.lake_outline_point(id, TAU * i / LAKE_SIDES, 1.04)
		var p1 := WaterMapScript.lake_outline_point(id, TAU * (i + 1) / LAKE_SIDES, 1.04)
		for v in [center, Vector3(p0.x, level, p0.y), Vector3(p1.x, level, p1.y)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


## Anillo de agua del foso, a la altura de su nivel (se mete un poco bajo las dos orillas).
static func moat_mesh(m: Dictionary) -> ArrayMesh:
	var c: Vector2 = m["c"]
	var level: float = m["level"]
	var r_in: float = float(m["r"]) - float(m["w"]) - EDGE_OVERLAP
	var r_out: float = float(m["r"]) + float(m["w"]) + EDGE_OVERLAP
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in MOAT_SIDES:
		var a0 := TAU * i / MOAT_SIDES
		var a1 := TAU * (i + 1) / MOAT_SIDES
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var i0 := c + d0 * r_in
		var o0 := c + d0 * r_out
		var i1 := c + d1 * r_in
		var o1 := c + d1 * r_out
		_quad(st, Vector3(i0.x, level, i0.y), Vector3(o0.x, level, o0.y), Vector3(i1.x, level, i1.y), Vector3(o1.x, level, o1.y))
	return st.commit()


## Muro de piedra con colisión en el borde interior del foso (donde empieza la isla). Sobresale QUAY_TOP del
## agua y baja hasta el fondo. El puente de la capital pasa por encima.
static func make_quay(m: Dictionary, id: String) -> Node3D:
	var c: Vector2 = m["c"]
	var level: float = m["level"]
	var r: float = float(m["r"]) - float(m["w"]) + 0.6
	var base_y: float = level - float(m["depth"]) - 0.4
	var height: float = level + QUAY_TOP - base_y
	var seg_len := TAU * r / QUAY_SIDES + 0.4
	var b := MeshBuilder.new(77)
	for i in QUAY_SIDES:
		var a := TAU * (i + 0.5) / QUAY_SIDES
		var p := c + Vector2(cos(a), sin(a)) * r
		var basis := Basis(Vector3.UP, atan2(-cos(a), -sin(a)))
		b.box(Transform3D(basis, Vector3(p.x, base_y + height * 0.5, p.y)), Vector3(seg_len, height, 1.4), MedievalFactory.STONE)
	return b.build("Quay_" + id)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# a, b: lado izquierdo y derecho del tramo anterior; c, d: los del tramo siguiente
	for v in [a, c, b, b, c, d]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


# ------------------------------------------------------------------- puentes

## Puente sobre un río. "spec" es uno de WaterMap.bridges(). Es una cubierta que sube sobre el agua y baja
## en rampas hasta el suelo de las dos orillas (sigue el terreno donde éste sube más que la rampa).
static func make_bridge(world: Node3D, spec: Dictionary) -> Node3D:
	var pos: Vector2 = spec["pos"]
	var dir: Vector2 = spec["dir"]
	var w: float = spec["half_width"]
	var s: float = spec["surface"]
	var depth: float = spec["depth"]
	var stone: bool = spec["kind"] == "stone"
	var deck_w := 4.2 if stone else 3.0
	if float(spec.get("deck_w", 0.0)) > 0.0:
		deck_w = float(spec["deck_w"])
	var rise := 2.0 if stone else 1.4        # altura de la cubierta sobre el agua
	var ramp := 0.20 if stone else 0.16      # pendiente de las rampas
	var water_half := w + 1.5                # hasta aquí la cubierta es plana (sobre el agua y la orilla)
	var rail_half := w + 3.0                 # barandas y parapetos llegan hasta aquí
	var lh := w + 14.0
	var count := int(ceil(2.0 * lh / 2.0))
	var step := 2.0 * lh / count

	var deck_col: Color = MedievalFactory.STONE_LIGHT if stone else MedievalFactory.WOOD
	var side_col: Color = MedievalFactory.STONE if stone else MedievalFactory.TIMBER
	var pier_col: Color = MedievalFactory.STONE_DARK if stone else MedievalFactory.TIMBER
	var b := MeshBuilder.new(int(abs(pos.x * 7.0 + pos.y * 13.0)) + 1)

	# Estaciones a lo largo del eje: posición, distancia al centro y altura de la cubierta.
	var ts: Array[float] = []
	var pts: Array[Vector3] = []
	for k in count + 1:
		var t := -lh + k * step
		var x := pos.x + dir.x * t
		var z := pos.y + dir.y * t
		var ground: float = world.height_at(x, z)
		var arch := s + rise - maxf(0.0, absf(t) - water_half) * ramp
		ts.append(t)
		pts.append(Vector3(x, maxf(ground + 0.12, arch), z))

	for k in count:
		var p0: Vector3 = pts[k]
		var p1: Vector3 = pts[k + 1]
		var along := (p1 - p0).normalized()
		var zax := along.cross(Vector3.UP).normalized()
		var yax := zax.cross(along).normalized()
		var basis := Basis(along, yax, zax)
		var mid := (p0 + p1) * 0.5
		var length := p0.distance_to(p1) + 0.3
		# Cubierta: la cara de arriba queda a la altura de p0 - p1.
		b.box(Transform3D(basis, mid - yax * 0.2), Vector3(length, 0.4, deck_w), deck_col)
		var tm := (ts[k] + ts[k + 1]) * 0.5
		if absf(tm) <= rail_half:
			for side in [-1.0, 1.0]:
				var off: float = side * (deck_w * 0.5 - 0.25)
				if stone:
					# Parapeto macizo de piedra.
					b.box(Transform3D(basis, mid + zax * off + yax * 0.6), Vector3(length, 1.2, 0.5), side_col)
				else:
					# Baranda: poste, travesaño y una colisión fina e invisible (más alta que un salto).
					b.box(Transform3D(basis, mid + zax * off + yax * 1.1), Vector3(length, 0.12, 0.12), side_col, false)
					b.box(Transform3D(basis, mid + zax * off + yax * 0.6), Vector3(length, 0.1, 0.1), side_col, false)
					b.cylinder(Transform3D(Basis.IDENTITY, p0 + zax * off), 0.08, 1.2, 6, side_col, false)
					b.add_box_collider(Transform3D(basis, mid + zax * off + yax * 0.7), Vector3(length, 1.4, 0.12))

	# Soportes bajo el agua: pilares de piedra o pilotes de madera.
	var base_y := s - depth - 0.3
	if stone:
		for side in [-1.0, 1.0]:
			var t: float = side * w * 0.5
			var py := _deck_y_at(ts, pts, t)
			var px := pos.x + dir.x * t
			var pz := pos.y + dir.y * t
			b.cylinder(Transform3D(Basis.IDENTITY, Vector3(px, base_y, pz)), 1.0, py - base_y - 0.3, 8, pier_col, true)
	else:
		var t := -w
		while t <= w + 0.01:
			var py := _deck_y_at(ts, pts, t)
			for side in [-1.0, 1.0]:
				var sd: float = side
				var lat: Vector2 = Vector2(-dir.y, dir.x) * sd * (deck_w * 0.5 - 0.3)
				var px: float = pos.x + dir.x * t + lat.x
				var pz: float = pos.y + dir.y * t + lat.y
				b.cylinder(Transform3D(Basis.IDENTITY, Vector3(px, base_y, pz)), 0.22, py - base_y - 0.3, 6, pier_col, false)
			t += 3.5

	var node := b.build(str(spec["name"]))
	node.set_meta("spec", spec)
	return node


## Altura de la cubierta a la distancia t del centro del puente (interpolada entre estaciones).
static func _deck_y_at(ts: Array[float], pts: Array[Vector3], t: float) -> float:
	for k in ts.size() - 1:
		if t >= ts[k] and t <= ts[k + 1]:
			var f := (t - ts[k]) / (ts[k + 1] - ts[k])
			return lerpf(pts[k].y, pts[k + 1].y, f)
	return pts[pts.size() / 2].y
