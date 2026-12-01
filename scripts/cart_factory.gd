extends RefCounted
## Fabrica el modelo de la carreta, todo por código: bastidor, piso de tablones, laterales, asiento del cochero,
## carga (cajón, barril y bolsas), varas hacia el caballo y dos ruedas con rayos que giran.
## El origen está en el suelo, entre las ruedas y sobre el eje; la carreta mira hacia -Z.
## make() devuelve un Node3D con los metas "wheels" (las dos ruedas, para hacerlas girar) y "seat" (donde se sienta el cochero).

const WHEEL_RADIUS := 0.55
const TRACK := 0.84                      # separación del eje a cada rueda
const SEAT_POS := Vector3(0.0, 1.27, -0.64)
const HORSE_ANCHOR := Vector3(0.0, 0.0, -2.65)   # dónde pisa el caballo enganchado

const COLORS := {
	"plank_a": Color(0.47, 0.32, 0.19),
	"plank_b": Color(0.42, 0.28, 0.16),
	"plank_c": Color(0.51, 0.35, 0.21),
	"frame": Color(0.27, 0.18, 0.1),
	"wheelwood": Color(0.36, 0.24, 0.13),
	"iron": Color(0.13, 0.13, 0.15),
	"leather": Color(0.26, 0.14, 0.07),
	"crate": Color(0.53, 0.39, 0.23),
	"sack": Color(0.66, 0.56, 0.38),
	"barrel": Color(0.4, 0.26, 0.14)
}

## Partes: k = box | cyl | sphere | pole. Para pole: a y b son los extremos y r el radio.
## Para las demás: centro, rotación en grados, escala y medidas d (box: x, y, z; cyl: radio arriba, radio abajo, alto; sphere: radio).
const PARTS := [
	{"k": "box", "pos": Vector3(-0.6, 0.84, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.235, 0.05, 2.4], "c": "plank_a"},
	{"k": "box", "pos": Vector3(-0.36, 0.84, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.235, 0.05, 2.4], "c": "plank_b"},
	{"k": "box", "pos": Vector3(-0.12, 0.84, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.235, 0.05, 2.4], "c": "plank_c"},
	{"k": "box", "pos": Vector3(0.12, 0.84, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.235, 0.05, 2.4], "c": "plank_a"},
	{"k": "box", "pos": Vector3(0.36, 0.84, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.235, 0.05, 2.4], "c": "plank_c"},
	{"k": "box", "pos": Vector3(0.6, 0.84, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.235, 0.05, 2.4], "c": "plank_b"},
	{"k": "box", "pos": Vector3(-0.62, 0.755, 0.1), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.09, 0.11, 2.7], "c": "frame"},
	{"k": "box", "pos": Vector3(0.62, 0.755, 0.1), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.09, 0.11, 2.7], "c": "frame"},
	{"k": "box", "pos": Vector3(0.0, 0.755, -0.8), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.5, 0.08, 0.1], "c": "frame"},
	{"k": "box", "pos": Vector3(0.0, 0.755, 0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.5, 0.08, 0.1], "c": "frame"},
	{"k": "box", "pos": Vector3(0.0, 0.755, 1.3), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.5, 0.08, 0.1], "c": "frame"},
	{"k": "cyl", "pos": Vector3(0.0, 0.55, 0.0), "rot": Vector3(0.0, 0.0, 90.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.045, 0.045, 1.75], "c": "iron"},
	{"k": "box", "pos": Vector3(-0.6, 0.66, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.14, 0.1, 0.22], "c": "frame"},
	{"k": "box", "pos": Vector3(0.6, 0.66, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.14, 0.1, 0.22], "c": "frame"},
	{"k": "box", "pos": Vector3(-0.745, 1.01, 0.6), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.05, 0.22, 1.75], "c": "plank_a"},
	{"k": "box", "pos": Vector3(-0.745, 1.24, 0.6), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.05, 0.17, 1.75], "c": "plank_c"},
	{"k": "box", "pos": Vector3(-0.745, 1.1, -0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(-0.745, 1.1, 0.35), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(-0.745, 1.1, 0.95), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(-0.745, 1.1, 1.45), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(0.745, 1.01, 0.6), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.05, 0.22, 1.75], "c": "plank_a"},
	{"k": "box", "pos": Vector3(0.745, 1.24, 0.6), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.05, 0.17, 1.75], "c": "plank_c"},
	{"k": "box", "pos": Vector3(0.745, 1.1, -0.25), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(0.745, 1.1, 0.35), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(0.745, 1.1, 0.95), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(0.745, 1.1, 1.45), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.07, 0.5, 0.07], "c": "frame"},
	{"k": "box", "pos": Vector3(0.0, 1.01, 1.47), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.5, 0.2, 0.05], "c": "plank_b"},
	{"k": "box", "pos": Vector3(0.0, 1.23, 1.47), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.5, 0.2, 0.05], "c": "plank_a"},
	{"k": "box", "pos": Vector3(0.0, 1.1, -0.28), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.5, 0.5, 0.05], "c": "plank_b"},
	{"k": "box", "pos": Vector3(0.0, 1.22, -0.64), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.36, 0.09, 0.48], "c": "leather"},
	{"k": "box", "pos": Vector3(0.0, 1.03, -0.9), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.36, 0.3, 0.05], "c": "plank_c"},
	{"k": "box", "pos": Vector3(-0.68, 1.03, -0.64), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.05, 0.3, 0.5], "c": "plank_a"},
	{"k": "box", "pos": Vector3(-0.6, 1.46, -0.45), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.06, 0.4, 0.06], "c": "frame"},
	{"k": "box", "pos": Vector3(0.68, 1.03, -0.64), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.05, 0.3, 0.5], "c": "plank_a"},
	{"k": "box", "pos": Vector3(0.6, 1.46, -0.45), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.06, 0.4, 0.06], "c": "frame"},
	{"k": "box", "pos": Vector3(0.0, 1.52, -0.43), "rot": Vector3(10.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.3, 0.42, 0.05], "c": "leather"},
	{"k": "box", "pos": Vector3(0.0, 0.92, -1.12), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.3, 0.05, 0.4], "c": "plank_b"},
	{"k": "box", "pos": Vector3(0.0, 0.98, -1.32), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.3, 0.14, 0.04], "c": "plank_c"},
	{"k": "box", "pos": Vector3(-0.2, 1.12, 0.8), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.7, 0.46, 0.56], "c": "crate"},
	{"k": "box", "pos": Vector3(-0.2, 0.98, 0.8), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.72, 0.05, 0.58], "c": "frame"},
	{"k": "box", "pos": Vector3(-0.2, 1.26, 0.8), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.72, 0.05, 0.58], "c": "frame"},
	{"k": "cyl", "pos": Vector3(0.38, 1.14, 1.05), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.24, 0.24, 0.55], "c": "barrel"},
	{"k": "cyl", "pos": Vector3(0.38, 1.0, 1.05), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.255, 0.255, 0.04], "c": "iron"},
	{"k": "cyl", "pos": Vector3(0.38, 1.28, 1.05), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [0.255, 0.255, 0.04], "c": "iron"},
	{"k": "sphere", "pos": Vector3(0.36, 1.06, 0.35), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 0.8, 1.2), "d": [0.26], "c": "sack"},
	{"k": "sphere", "pos": Vector3(-0.05, 1.04, 0.28), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 0.85, 1.1), "d": [0.22], "c": "sack"},
	{"k": "pole", "a": Vector3(-0.62, 0.76, 0.2), "b": Vector3(-0.5, 1.06, -3.15), "r": 0.045, "c": "frame"},
	{"k": "pole", "a": Vector3(0.62, 0.76, 0.2), "b": Vector3(0.5, 1.06, -3.15), "r": 0.045, "c": "frame"},
	{"k": "box", "pos": Vector3(0.0, 1.06, -3.1), "rot": Vector3(0.0, 0.0, 0.0), "sc": Vector3(1.0, 1.0, 1.0), "d": [1.15, 0.035, 0.05], "c": "leather"}
]

static var _mats: Dictionary = {}


static func make() -> Node3D:
	var root := Node3D.new()
	root.name = "CartVisual"
	for part in PARTS:
		root.add_child(_part(part))

	var wheels := []
	for sx in [-1.0, 1.0]:
		var w := _make_wheel()
		w.position = Vector3(sx * TRACK, WHEEL_RADIUS, 0.0)
		root.add_child(w)
		wheels.append(w)
	root.set_meta("wheels", wheels)

	var seat := Marker3D.new()
	seat.name = "Seat"
	seat.position = SEAT_POS
	root.add_child(seat)
	root.set_meta("seat", seat)
	return root


static func _material(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = COLORS[key]
	m.roughness = 0.35 if key == "iron" else 0.85
	m.metallic = 0.5 if key == "iron" else 0.0
	_mats[key] = m
	return m


static func _part(part: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var kind: String = part["k"]
	if kind == "pole":
		var a: Vector3 = part["a"]
		var b: Vector3 = part["b"]
		var m := CylinderMesh.new()
		m.top_radius = part["r"]
		m.bottom_radius = part["r"]
		m.height = a.distance_to(b)
		m.radial_segments = 8
		m.rings = 1
		mi.mesh = m
		mi.position = (a + b) * 0.5
		mi.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	else:
		var d: Array = part["d"]
		match kind:
			"box":
				var m := BoxMesh.new()
				m.size = Vector3(d[0], d[1], d[2])
				mi.mesh = m
			"cyl":
				var m := CylinderMesh.new()
				m.top_radius = d[0]
				m.bottom_radius = d[1]
				m.height = d[2]
				m.radial_segments = 14
				m.rings = 1
				mi.mesh = m
			_:
				var m := SphereMesh.new()
				m.radius = d[0]
				m.height = d[0] * 2.0
				m.radial_segments = 12
				m.rings = 8
				mi.mesh = m
		mi.position = part["pos"]
		mi.rotation_degrees = part["rot"]
		mi.scale = part["sc"]
	mi.material_override = _material(part["c"])
	return mi


## Rueda: aro de hierro, llanta de madera, cubo y 10 rayos. Gira alrededor de X.
static func _make_wheel() -> Node3D:
	var w := Node3D.new()
	w.name = "Wheel"
	w.add_child(_torus(0.51, 0.035, "iron"))
	w.add_child(_torus(0.455, 0.045, "wheelwood"))

	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.09
	hm.bottom_radius = 0.09
	hm.height = 0.20
	hm.radial_segments = 12
	hm.rings = 1
	hub.mesh = hm
	hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	hub.material_override = _material("frame")
	w.add_child(hub)

	var spokes := 10
	for i in spokes:
		var pivot := Node3D.new()
		pivot.rotation.x = TAU * float(i) / float(spokes)
		var sp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.045, 0.46, 0.04)
		sp.mesh = bm
		sp.position = Vector3(0.0, 0.27, 0.0)
		sp.material_override = _material("wheelwood")
		pivot.add_child(sp)
		w.add_child(pivot)
	return w


static func _torus(ring: float, tube: float, color: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = ring - tube
	t.outer_radius = ring + tube
	t.rings = 28
	t.ring_segments = 8
	mi.mesh = t
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)       # el aro queda en el plano YZ (eje en X)
	mi.material_override = _material(color)
	return mi
