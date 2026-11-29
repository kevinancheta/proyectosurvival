extends RefCounted
## Arma estructuras (casas, torres, castillos) combinando cajas, techos, cilindros y conos
## en UNA sola malla con colores por vértice, y recuerda las colisiones para armarlas después.
## Todas las funciones reciben un Transform3D "t" con la posición y el giro de la pieza.

const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const BuildingMaterial := preload("res://scripts/building_material.gd")

## Tipos de material de una cara (los resuelve shaders/building.gdshader).
const K_PLAIN := 0      # solo color
const K_WOOD := 1       # madera con veta
const K_THATCH := 2     # paja
const K_PLANKS := 3     # tablones
const K_STONE := 4      # piedra con mortero
const K_ENDGRAIN := 5   # testa del tronco
const K_IRON := 6       # hierro viejo, con óxido

var st := SurfaceTool.new()
var colliders: Array = []        # cada uno: {"type": "box"|"cyl", "xf": Transform3D, ...}
var shade_jitter := 0.045        # variación de tono entre caras, para el aspecto "pintado a mano"
var _rng := RandomNumberGenerator.new()
var _rng_uv := RandomNumberGenerator.new()   # desplazamientos de textura (aparte, para no alterar los colores)
var textured := false            # true si alguna cara usa material con textura


func _init(seed_value: int = 1) -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rng.seed = seed_value
	_rng_uv.seed = seed_value * 7 + 13


# ------------------------------------------------------------ primitivas

## Caja. t.origin es el centro. Si collide es true, también suma una colisión.
## kind = material de la caja (K_*). grain = eje local de la veta o las hebras (0 = X, 1 = Y, 2 = Z).
func box(t: Transform3D, size: Vector3, col: Color, collide: bool = true, kind: int = 0, grain: int = 0) -> void:
	var h := size * 0.5
	var off := Vector2.ZERO
	if kind != K_PLAIN:
		textured = true
		off = Vector2(_rng_uv.randf() * 40.0, _rng_uv.randf() * 40.0)
	for axis in AXES:
		var n: Vector3 = axis
		var u := Vector3(n.y, n.z, n.x)
		var v := n.cross(u)
		var hu := absf(u.x) * h.x + absf(u.y) * h.y + absf(u.z) * h.z
		var hv := absf(v.x) * h.x + absf(v.y) * h.y + absf(v.z) * h.z
		var c := n * h
		var f := _face_color(col, n)
		var want := t.basis * n
		var l0 := c - u * hu - v * hv
		var l1 := c + u * hu - v * hv
		var l2 := c + u * hu + v * hv
		var l3 := c - u * hu + v * hv
		var p0 := t * l0
		var p1 := t * l1
		var p2 := t * l2
		var p3 := t * l3
		if kind == K_PLAIN:
			_tri(p0, p1, p2, f, want)
			_tri(p0, p2, p3, f, want)
		else:
			var e0 := _face_uv(l0, n, kind, grain, off)
			var e1 := _face_uv(l1, n, kind, grain, off)
			var e2 := _face_uv(l2, n, kind, grain, off)
			var e3 := _face_uv(l3, n, kind, grain, off)
			_tri(p0, p1, p2, f, want, [e0, e1, e2])
			_tri(p0, p2, p3, f, want, [e0, e2, e3])
	if collide:
		add_box_collider(t, size)


## Tipo de material y coordenadas de textura (en metros) de un vértice de una cara de caja, en el espacio local de la caja.
func _face_uv(local: Vector3, n: Vector3, kind: int, grain: int, off: Vector2) -> Array:
	var na := 0
	if absf(n.y) > 0.5:
		na = 1
	elif absf(n.z) > 0.5:
		na = 2
	var ia := 0 if na != 0 else 1
	var ib := 2 if na != 2 else 1
	if kind == K_STONE or kind == K_IRON:
		return [kind, Vector2(local[ia], local[ib]) + off]
	if grain == na or kind == K_ENDGRAIN:
		return [K_ENDGRAIN, Vector2(local[ia], local[ib])]      # la cara es la testa de la pieza
	var other := ib if grain == ia else ia
	return [kind, Vector2(local[grain], local[other]) + off]


## Cilindro (o tronco de cono) parado sobre t.origin, con "sides" lados.
func cylinder(t: Transform3D, radius: float, height: float, sides: int, col: Color,
		collide: bool = true, top_radius: float = -1.0, cap: bool = true) -> void:
	var r2 := radius if top_radius < 0.0 else top_radius
	var phase := PI / sides
	for i in sides:
		var a0 := phase + TAU * i / sides
		var a1 := phase + TAU * (i + 1) / sides
		var b0 := t * Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var b1 := t * Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var t0 := t * Vector3(cos(a0) * r2, height, sin(a0) * r2)
		var t1 := t * Vector3(cos(a1) * r2, height, sin(a1) * r2)
		var am := (a0 + a1) * 0.5
		var out := Vector3(cos(am), 0.0, sin(am))
		var f := _face_color(col, out)
		_tri(b0, b1, t1, f, t.basis * out)
		_tri(b0, t1, t0, f, t.basis * out)
		if cap and r2 > 0.0:
			var tc := t * Vector3(0.0, height, 0.0)
			_tri(t0, t1, tc, _face_color(col, Vector3.UP), t.basis * Vector3.UP)
	if collide:
		colliders.append({
			"type": "cyl",
			"xf": Transform3D(t.basis, t * Vector3(0.0, height * 0.5, 0.0)),
			"radius": radius, "height": height,
		})


## Cono (techo de torre). Con sides = 4 sale una pirámide de base cuadrada.
func cone(t: Transform3D, radius: float, height: float, sides: int, col: Color) -> void:
	cylinder(t, radius, height, sides, col, false, 0.0, false)


## Techo a dos aguas. t.origin es el centro de la parte de arriba de las paredes y
## la cumbrera corre a lo largo de Z. "rise" es lo que sube la cumbrera.
func gable_roof(t: Transform3D, width: float, depth: float, rise: float, col: Color,
		overhang: float = 0.55, thick: float = 0.2, kind: int = 0) -> void:
	var half_w := width * 0.5
	var ang := atan2(rise, half_w)
	var run := half_w + overhang
	var length := run / cos(ang)
	for side in [-1.0, 1.0]:
		var s: float = side
		var eave := Vector2(s * run, rise - run * tan(ang))
		var ridge := Vector2(0.0, rise)
		var mid := (eave + ridge) * 0.5 + Vector2(s * sin(ang), cos(ang)) * thick * 0.5
		var basis := Basis(Vector3.BACK, -s * ang)
		box(t * Transform3D(basis, Vector3(mid.x, mid.y, 0.0)),
			Vector3(length, thick, depth + overhang * 2.0), col, false, kind, 0)
	box(t * Transform3D(Basis.IDENTITY, Vector3(0.0, rise + 0.08, 0.0)),
		Vector3(0.34, 0.26, depth + overhang * 2.0 + 0.1), col.darkened(0.3), false, kind, 2)


## Silueta plana (en X e Y) con grosor "thick" en Z. Sirve para los triángulos de los
## frentes del techo, las hojas de las herramientas, etc.
func extrude(t: Transform3D, pts: PackedVector2Array, thick: float, col: Color, kind: int = 0) -> void:
	var h := thick * 0.5
	var idx := Geometry2D.triangulate_polygon(pts)
	var off := Vector2.ZERO
	if kind != K_PLAIN:
		textured = true
		off = Vector2(_rng_uv.randf() * 40.0, _rng_uv.randf() * 40.0)
	for i in range(0, idx.size(), 3):
		var a := pts[idx[i]]
		var b := pts[idx[i + 1]]
		var c := pts[idx[i + 2]]
		var ex = null
		if kind != K_PLAIN:
			# En las dos caras grandes: la veta corre a lo largo de Y (tablones parados)
			ex = [[kind, Vector2(a.y, a.x) + off], [kind, Vector2(b.y, b.x) + off], [kind, Vector2(c.y, c.x) + off]]
		_tri(t * Vector3(a.x, a.y, h), t * Vector3(b.x, b.y, h), t * Vector3(c.x, c.y, h),
			_face_color(col, Vector3.BACK), t.basis * Vector3.BACK, ex)
		_tri(t * Vector3(a.x, a.y, -h), t * Vector3(b.x, b.y, -h), t * Vector3(c.x, c.y, -h),
			_face_color(col, Vector3.FORWARD), t.basis * Vector3.FORWARD, ex)
	var area := 0.0
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		area += p.x * q.y - q.x * p.y
	var winding := 1.0 if area > 0.0 else -1.0
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		var e := q - p
		var out := Vector2(e.y, -e.x) * winding
		var want := t.basis * Vector3(out.x, out.y, 0.0)
		var f := _face_color(col, Vector3(out.x, out.y, 0.0).normalized())
		var pf := t * Vector3(p.x, p.y, h)
		var qf := t * Vector3(q.x, q.y, h)
		var qb := t * Vector3(q.x, q.y, -h)
		var pb := t * Vector3(p.x, p.y, -h)
		_tri(pf, qf, qb, f, want)
		_tri(pf, qb, pb, f, want)


## Tronco horizontal con la veta a lo largo de la X local de t, con normales suaves y testas en los extremos.
func log_x(t: Transform3D, length: float, radius: float, col: Color, sides: int = 8, caps: bool = true, kind: int = K_WOOD) -> void:
	textured = true
	var off := _rng_uv.randf() * 40.0
	var f := _face_color(col, Vector3.RIGHT)
	var hl := length * 0.5
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var n0 := t.basis * Vector3(0.0, cos(a0), sin(a0))
		var n1 := t.basis * Vector3(0.0, cos(a1), sin(a1))
		var p00 := t * Vector3(-hl, cos(a0) * radius, sin(a0) * radius)
		var p01 := t * Vector3(hl, cos(a0) * radius, sin(a0) * radius)
		var p10 := t * Vector3(-hl, cos(a1) * radius, sin(a1) * radius)
		var p11 := t * Vector3(hl, cos(a1) * radius, sin(a1) * radius)
		var v0 := a0 * radius + off
		var v1 := a1 * radius + off
		var want := (n0 + n1).normalized()
		_tri(p00, p01, p11, f, want, [[kind, Vector2(-hl + off, v0)], [kind, Vector2(hl + off, v0)], [kind, Vector2(hl + off, v1)]], [n0, n0, n1])
		_tri(p00, p11, p10, f, want, [[kind, Vector2(-hl + off, v0)], [kind, Vector2(hl + off, v1)], [kind, Vector2(-hl + off, v1)]], [n0, n1, n1])
	if caps:
		for sgn in [-1.0, 1.0]:
			var sg: float = sgn
			var ctr := t * Vector3(sg * hl, 0.0, 0.0)
			var nc := t.basis * Vector3(sg, 0.0, 0.0)
			var fc := _face_color(col, Vector3.RIGHT)
			var kc := K_ENDGRAIN if kind == K_WOOD else kind
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var q0 := t * Vector3(sg * hl, cos(a0) * radius, sin(a0) * radius)
				var q1 := t * Vector3(sg * hl, cos(a1) * radius, sin(a1) * radius)
				_tri(ctr, q0, q1, fc, nc, [[kc, Vector2.ZERO], [kc, Vector2(cos(a0), sin(a0)) * radius], [kc, Vector2(cos(a1), sin(a1)) * radius]])


## Estaca vertical con la punta tallada (empalizadas). La base está en t.origin.
func stake(t: Transform3D, radius: float, height: float, point: float, col: Color, sides: int = 8) -> void:
	textured = true
	var off := _rng_uv.randf() * 40.0
	var f := _face_color(col, Vector3.RIGHT)
	var tip := t * Vector3(0.0, height + point, 0.0)
	var slope := radius / maxf(point, 0.01)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var b0 := t * (d0 * radius)
		var b1 := t * (d1 * radius)
		var t0 := t * (d0 * radius + Vector3(0.0, height, 0.0))
		var t1 := t * (d1 * radius + Vector3(0.0, height, 0.0))
		var n0 := t.basis * d0
		var n1 := t.basis * d1
		var w := (n0 + n1).normalized()
		_tri(b0, b1, t1, f, w, [[K_WOOD, Vector2(off, a0 * radius)], [K_WOOD, Vector2(off, a1 * radius)], [K_WOOD, Vector2(off + height, a1 * radius)]], [n0, n1, n1])
		_tri(b0, t1, t0, f, w, [[K_WOOD, Vector2(off, a0 * radius)], [K_WOOD, Vector2(off + height, a1 * radius)], [K_WOOD, Vector2(off + height, a0 * radius)]], [n0, n1, n0])
		# La punta: cono con normales inclinadas
		var c0 := t.basis * (d0 + Vector3(0.0, slope, 0.0)).normalized()
		var c1 := t.basis * (d1 + Vector3(0.0, slope, 0.0)).normalized()
		var cm := (c0 + c1).normalized()
		_tri(t0, t1, tip, f, cm, [[K_WOOD, Vector2(off + height, a0 * radius)], [K_WOOD, Vector2(off + height, a1 * radius)], [K_WOOD, Vector2(off + height + point, (a0 + a1) * 0.5 * radius)]], [c0, c1, cm])


# ------------------------------------------------------------- colisiones

func add_box_collider(t: Transform3D, size: Vector3) -> void:
	colliders.append({"type": "box", "xf": t, "size": size})


# ----------------------------------------------------------- resultado

## Devuelve un Node3D con la malla y, si hay, un StaticBody3D con todas las colisiones.
func build(node_name: String = "Structure") -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	var mat: Material
	if textured:
		mat = BuildingMaterial.shared()
	else:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = true
		sm.roughness = 1.0
		mat = sm
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	root.add_child(mi)
	if not colliders.is_empty():
		var body := StaticBody3D.new()
		body.name = "Body"
		for c in colliders:
			var cs := CollisionShape3D.new()
			if c["type"] == "box":
				var shape := BoxShape3D.new()
				shape.size = c["size"]
				cs.shape = shape
			else:
				var shape := CylinderShape3D.new()
				shape.radius = c["radius"]
				shape.height = c["height"]
				cs.shape = shape
			cs.transform = c["xf"]
			body.add_child(cs)
		root.add_child(body)
	return root


# ---------------------------------------------------------------- interno

## Triángulo. "want" es hacia dónde debe mirar la cara; el giro se corrige solo.
## extra (opcional) = [[tipo, uv2], [tipo, uv2], [tipo, uv2]] (material y coordenadas de cada vértice).
## normals (opcional) = una normal por vértice (para superficies redondeadas); si no, la del plano.
func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, want: Vector3, extra = null, normals = null) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	var ex: Array = [null, null, null] if extra == null else extra.duplicate()
	var nn: Array = [null, null, null] if normals == null else normals.duplicate()
	if n.dot(want) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
		var te = ex[1]
		ex[1] = ex[2]
		ex[2] = te
		var tn = nn[1]
		nn[1] = nn[2]
		nn[2] = tn
	n = n.normalized()
	var vs := [a, b, c]
	for i in 3:
		st.set_normal(n if nn[i] == null else (nn[i] as Vector3).normalized())
		st.set_color(col)
		if ex[i] != null:
			st.set_uv(Vector2(float(ex[i][0]), 0.0))
			st.set_uv2(ex[i][1])
		else:
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2.ZERO)
		st.add_vertex(vs[i])


func _face_color(col: Color, n: Vector3) -> Color:
	var s := _rng.randf_range(-shade_jitter, shade_jitter)
	if n.y > 0.5:
		s += 0.07
	elif n.y < -0.5:
		s -= 0.2
	else:
		s -= 0.03 * absf(n.x)
	return col.lightened(s) if s >= 0.0 else col.darkened(-s)
