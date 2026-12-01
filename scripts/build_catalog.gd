extends RefCounted
## Las piezas que se pueden construir, como en Rust: se colocan con el PLANO siempre de PAJA (100 de vida) y
## después se mejoran con el MARTILLO a madera, piedra o metal. Cada nivel cuesta un material distinto.
## Medidas: la grilla es de 3 m. Un muro mide 3 m de largo y 2.6 m de alto sobre el piso.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const MedievalFactory := preload("res://scripts/medieval_factory.gd")

const CELL := 3.0
const WALL_H := 2.6
const WINDOW_HALF_W := 0.6      # medio ancho del hueco de la ventana
const WINDOW_SILL := 1.0        # altura del borde de abajo del hueco
const WINDOW_TOP := 1.95        # altura del borde de arriba
const STAIR_W := 2.7            # ancho de la escalera

const TIERS := ["Paja", "Madera", "Piedra", "Metal"]
const TIER_ITEM := ["Palo", "Tronco", "Piedra", "Hierro"]   # con qué se paga cada nivel
const STRAW_HP := 100.0                                      # vida de toda pieza de paja
const TIER_HP_MULT := [1.0, 2.5, 6.0, 10.0]                  # paja 100, madera 250, piedra 600, metal 1000
const TIER_COST := [1.0, 0.8, 1.2, 0.7]                      # multiplicador del costo base

const LOG := Color(0.43, 0.30, 0.18)
const LOG_DARK := Color(0.33, 0.23, 0.14)
const PLANK := Color(0.52, 0.38, 0.23)
const ROOF := Color(0.40, 0.27, 0.17)
const STRAW_A := Color(0.76, 0.63, 0.30)
const STRAW_B := Color(0.66, 0.52, 0.24)
const ROPE := Color(0.30, 0.22, 0.12)
const STONE_A := Color(0.50, 0.48, 0.44)
const STONE_B := Color(0.44, 0.43, 0.41)
const SLATE := Color(0.32, 0.34, 0.38)
const METAL := Color(0.27, 0.29, 0.33)
const METAL_LIGHT := Color(0.42, 0.45, 0.50)

## Orden en el que se recorren con la rueda del mouse.
const ORDER := ["floor", "wall", "window", "door", "stairs", "deck", "roof", "palisade", "campfire"]

## snap: "cell" = va en una casilla de la grilla, "edge" = en el borde entre casillas,
## "free" = donde apuntes. units: costo base (piezas con niveles). cost: costo fijo (sin niveles).
## hp: solo para piezas sin niveles (las demás nacen con STRAW_HP). needs: qué pide el plano para poder ponerla.
const PIECES := {
	"floor":    {"name": "Cimiento",          "short": "Cimiento",  "units": 8,  "snap": "cell", "needs": "Suelo firme, fuera del agua"},
	"wall":     {"name": "Pared",             "short": "Pared",     "units": 8,  "snap": "edge", "needs": "Borde de un cimiento o entrepiso"},
	"window":   {"name": "Pared con ventana", "short": "Ventana",   "units": 7,  "snap": "edge", "needs": "Borde de un cimiento o entrepiso"},
	"door":     {"name": "Pared con puerta",  "short": "Puerta",    "units": 6,  "snap": "edge", "needs": "Borde de un cimiento o entrepiso"},
	"stairs":   {"name": "Escalera",          "short": "Escalera",  "units": 10, "snap": "cell", "needs": "Cimiento libre, junto a un entrepiso"},
	"deck":     {"name": "Entrepiso",         "short": "Entrepiso", "units": 8,  "snap": "cell", "needs": "Cimiento con paredes abajo"},
	"roof":     {"name": "Techo",             "short": "Techo",     "units": 8,  "snap": "cell", "needs": "Pared al lado (sobre cimiento o entrepiso)"},
	"palisade": {"name": "Empalizada",        "short": "Empalizada", "units": 6, "snap": "edge", "needs": "Suelo firme, fuera del agua"},
	"campfire": {"name": "Fogata",            "short": "Fogata",    "cost": {"Tronco": 2, "Piedra": 3}, "hp": 20.0, "snap": "free", "needs": "Suelo firme, fuera del agua"},
}


static func is_tiered(id: String) -> bool:
	return PIECES[id].has("units")


## Cuánto cuesta tener la pieza en ese nivel (0 = paja ... 3 = metal).
static func cost(id: String, tier: int) -> Dictionary:
	if not is_tiered(id):
		return PIECES[id]["cost"]
	return {TIER_ITEM[tier]: int(ceil(float(PIECES[id]["units"]) * TIER_COST[tier]))}


static func max_hp(id: String, tier: int) -> float:
	if not is_tiered(id):
		return float(PIECES[id]["hp"])
	return STRAW_HP * float(TIER_HP_MULT[tier])


static func cost_text(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for item in c:
		parts.append("%d %s" % [c[item], item])
	return ", ".join(parts)


## Devuelve el modelo terminado. Siempre trae un nodo "Body" con las colisiones.
static func make_model(id: String, tier: int = 0) -> Node3D:
	match id:
		"floor": return _floor(tier)
		"deck": return _floor(tier, 0.3)
		"wall": return _wall("wall", tier)
		"door": return _wall("door", tier)
		"window": return _wall("window", tier)
		"stairs": return _stairs(tier)
		"roof": return _roof(tier)
		"palisade": return _palisade(tier)
		"campfire":
			var model := MedievalFactory.make_campfire(5)
			_add_body(model, _cyl_shape(0.9, 0.7), Vector3(0.0, 0.35, 0.0))
			return model
	return _floor(tier)


## Igual que el modelo pero sin fuego, luces ni colisiones: para el fantasma.
static func make_preview(id: String) -> Node3D:
	var model := make_model(id, 0)
	for n in model.find_children("*", "CPUParticles3D", true, false):
		n.queue_free()
	for n in model.find_children("*", "OmniLight3D", true, false):
		n.queue_free()
	for n in model.find_children("*", "StaticBody3D", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()
	return model


# ------------------------------------------------------------ superficies

## Rellena un tramo de muro (de x0 a x1, de y0 a y1) con el material del nivel.
static func _surface(b, tier: int, x0: float, x1: float, y0: float, y1: float, seed_v: int = 0) -> void:
	var span := x1 - x0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + int(x0 * 10.0) + tier * 7
	match tier:
		0:
			# Palitos parados, atados con una soga.
			var n := maxi(int(span / 0.11), 1)
			for i in n:
				var x := x0 + (i + 0.5) * span / n
				var extra := rng.randf_range(-0.05, 0.12)
				b.cylinder(Transform3D(Basis.IDENTITY, Vector3(x, y0, rng.randf_range(-0.03, 0.03))),
					0.055, y1 - y0 + extra, 5, STRAW_A if i % 2 == 0 else STRAW_B, false)
			for f in [0.28, 0.68]:
				b.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y0 + (y1 - y0) * f, 0.0)),
					Vector3(span, 0.07, 0.2), ROPE, false)
		1:
			var y := y0
			while y < y1 - 0.1:
				b.cylinder(Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(x0, y, 0.0)),
					0.17, span, 7, LOG if int(y * 10.0) % 2 == 0 else LOG_DARK, false)
				y += 0.34
		2:
			var row := 0
			var y := y0
			while y < y1 - 0.05:
				var x := x0
				var w := 0.45 if row % 2 == 1 else 0.7
				while x < x1 - 0.01:
					var bw := minf(w, x1 - x)
					b.box(Transform3D(Basis.IDENTITY, Vector3(x + bw * 0.5, y + 0.17, 0.0)),
						Vector3(bw - 0.03, minf(0.31, y1 - y), 0.32), STONE_A if (int(x * 3.0) + row) % 2 == 0 else STONE_B, false)
					x += bw
					w = 0.7
				y += 0.34
				row += 1
		_:
			b.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0.0)),
				Vector3(span, y1 - y0, 0.2), METAL, false)
			var ribs := maxi(int(span / 0.5), 1)
			for i in ribs + 1:
				var x := x0 + i * span / ribs
				b.box(Transform3D(Basis.IDENTITY, Vector3(x, (y0 + y1) * 0.5, 0.0)),
					Vector3(0.07, y1 - y0, 0.27), METAL_LIGHT, false)
			for f in [0.3, 0.7]:
				b.box(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y0 + (y1 - y0) * f, 0.0)),
					Vector3(span, 0.07, 0.27), METAL_LIGHT, false)


static func _floor(tier: int, thick: float = 0.5) -> Node3D:
	var b := MeshBuilder.new(11 + tier + (5 if thick < 0.4 else 0))
	var cols := [STRAW_B, PLANK, STONE_B, METAL]
	var lines := [STRAW_A, LOG_DARK, Color(0.30, 0.30, 0.30), METAL_LIGHT]
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -thick * 0.5, 0.0)), Vector3(CELL, thick, CELL), cols[tier])
	for i in 5:
		var x := -1.2 + i * 0.6
		b.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.005, 0.0)), Vector3(0.04, 0.02, CELL), lines[tier], false)
	if tier >= 2:
		for i in 5:
			var z := -1.2 + i * 0.6
			b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.006, z)), Vector3(CELL, 0.02, 0.04), lines[tier], false)
	return b.build("Floor")


static func _wall(kind: String, tier: int) -> Node3D:
	var with_door := kind == "door"
	var b := MeshBuilder.new(20 + tier + (4 if with_door else 0) + (8 if kind == "window" else 0))
	var top := WALL_H
	if with_door:
		_surface(b, tier, -CELL * 0.5, -0.6, -0.6, top, 1)
		_surface(b, tier, 0.6, CELL * 0.5, -0.6, top, 2)
		_surface(b, tier, -0.6, 0.6, 2.05, top, 3)
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(-1.05, 0.7, 0.0)), Vector3(0.9, 2.6, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(1.05, 0.7, 0.0)), Vector3(0.9, 2.6, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, 0.0)), Vector3(1.2, 0.8, 0.34))
	elif kind == "window":
		# Pared con un hueco de ventana (abierto: el vidrio o los postigos se van a craftear después).
		_surface(b, tier, -CELL * 0.5, -WINDOW_HALF_W, -0.6, top, 1)
		_surface(b, tier, WINDOW_HALF_W, CELL * 0.5, -0.6, top, 2)
		_surface(b, tier, -WINDOW_HALF_W, WINDOW_HALF_W, -0.6, WINDOW_SILL, 3)
		_surface(b, tier, -WINDOW_HALF_W, WINDOW_HALF_W, WINDOW_TOP, top, 4)
		var side_w := CELL * 0.5 - WINDOW_HALF_W
		var side_x := WINDOW_HALF_W + side_w * 0.5
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(-side_x, 0.9, 0.0)), Vector3(side_w, 3.4, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(side_x, 0.9, 0.0)), Vector3(side_w, 3.4, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, (WINDOW_SILL - 0.6) * 0.5, 0.0)), Vector3(WINDOW_HALF_W * 2.0, WINDOW_SILL + 0.6, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, (WINDOW_TOP + top) * 0.5, 0.0)), Vector3(WINDOW_HALF_W * 2.0, top - WINDOW_TOP, 0.34))
		# Marco de madera alrededor del hueco.
		var fh := WINDOW_TOP - WINDOW_SILL
		for sx in [-WINDOW_HALF_W, WINDOW_HALF_W]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(sx, (WINDOW_SILL + WINDOW_TOP) * 0.5, 0.0)), Vector3(0.1, fh + 0.1, 0.3), PLANK, false)
		for sy in [WINDOW_SILL, WINDOW_TOP]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, sy, 0.0)), Vector3(WINDOW_HALF_W * 2.0 + 0.1, 0.1, 0.3), PLANK, false)
	else:
		_surface(b, tier, -CELL * 0.5, CELL * 0.5, -0.6, top)
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), Vector3(CELL, 3.4, 0.34))
	var model := b.build("Door" if with_door else ("Window" if kind == "window" else "Wall"))
	if kind == "window":
		# Punto donde se va a colgar la ventana que se craftee más adelante.
		var slot := Node3D.new()
		slot.name = "WindowSlot"
		slot.position = Vector3(0.0, (WINDOW_SILL + WINDOW_TOP) * 0.5, 0.0)
		model.add_child(slot)
	if with_door:
		# La hoja gira sobre una bisagra a la izquierda del hueco.
		var leaf_cols := [STRAW_B, PLANK, LOG_DARK, METAL]
		var pivot := Node3D.new()
		pivot.name = "DoorPivot"
		pivot.position = Vector3(-0.58, 0.0, 0.0)
		var lb := MeshBuilder.new(14 + tier)
		lb.box(Transform3D(Basis.IDENTITY, Vector3(0.58, 1.0, 0.0)), Vector3(1.14, 2.0, 0.1), leaf_cols[tier])
		var band := METAL_LIGHT if tier >= 2 else LOG_DARK
		lb.box(Transform3D(Basis.IDENTITY, Vector3(0.58, 0.55, 0.0)), Vector3(1.14, 0.1, 0.14), band, false)
		lb.box(Transform3D(Basis.IDENTITY, Vector3(0.58, 1.55, 0.0)), Vector3(1.14, 0.1, 0.14), band, false)
		lb.box(Transform3D(Basis.IDENTITY, Vector3(1.0, 1.0, 0.07)), Vector3(0.08, 0.16, 0.06), MedievalFactory.GOLD, false)
		pivot.add_child(lb.build("Leaf"))
		model.add_child(pivot)
	return model


## Escalera: sube WALL_H (un piso) a lo largo de la casilla, hacia +X del modelo. Los escalones se ven de a uno,
## pero se camina por una rampa lisa (la colisión) para no trabarse.
static func _stairs(tier: int) -> Node3D:
	var b := MeshBuilder.new(50 + tier)
	var cols := [STRAW_B, PLANK, STONE_B, METAL]
	var steps := 13
	var rise := WALL_H / steps
	var run := CELL / steps
	for i in steps:
		var h := (i + 1) * rise
		var x := -CELL * 0.5 + (i + 0.5) * run
		b.box(Transform3D(Basis.IDENTITY, Vector3(x, h * 0.5, 0.0)), Vector3(run, h, STAIR_W),
			cols[tier] if i % 2 == 0 else cols[tier].darkened(0.12), false)
	for sz in [-STAIR_W * 0.5, STAIR_W * 0.5]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, WALL_H * 0.25, sz)), Vector3(CELL, WALL_H * 0.5 + 0.1, 0.12), LOG_DARK, false)
	var ang := atan2(WALL_H, CELL)
	var slope := sqrt(CELL * CELL + WALL_H * WALL_H)
	var n := Vector2(-sin(ang), cos(ang))
	var center := Vector2(0.0, WALL_H * 0.5) - n * 0.2
	b.add_box_collider(Transform3D(Basis(Vector3.BACK, ang), Vector3(center.x, center.y, 0.0)), Vector3(slope, 0.4, STAIR_W))
	return b.build("Stairs")


static func _roof(tier: int) -> Node3D:
	var b := MeshBuilder.new(30 + tier)
	var cols := [STRAW_A, ROOF, SLATE, METAL]
	var thick := 0.26 if tier == 0 else 0.16
	b.gable_roof(Transform3D.IDENTITY, CELL, CELL, 1.1, cols[tier], 0.3, thick)
	var tri := PackedVector2Array([Vector2(-CELL * 0.5, 0.0), Vector2(CELL * 0.5, 0.0), Vector2(0.0, 1.1)])
	var fill := [STRAW_B, LOG, STONE_B, METAL_LIGHT]
	for z in [-CELL * 0.5, CELL * 0.5]:
		b.extrude(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), tri, 0.1, fill[tier])
	b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), Vector3(CELL, 1.0, CELL))
	return b.build("Roof")


static func _palisade(tier: int) -> Node3D:
	var b := MeshBuilder.new(40 + tier)
	var rng := RandomNumberGenerator.new()
	rng.seed = 16 + tier
	if tier == 0:
		for i in 22:
			var x := -1.45 + i * (2.9 / 21.0)
			b.cylinder(Transform3D(Basis.IDENTITY, Vector3(x, -0.6, rng.randf_range(-0.04, 0.04))),
				0.07, 3.0 + rng.randf_range(-0.2, 0.3), 5, STRAW_A if i % 2 == 0 else STRAW_B, false, 0.02)
		for f in [0.3, 0.65]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0 * f - 0.6, 0.0)), Vector3(CELL, 0.07, 0.22), ROPE, false)
	elif tier == 1:
		for i in 7:
			var x := -1.2 + i * 0.4
			var h := 3.0 + rng.randf_range(-0.2, 0.35)
			b.cylinder(Transform3D(Basis.IDENTITY, Vector3(x, -0.6, 0.0)), 0.2, h, 7,
				LOG if i % 2 == 0 else LOG_DARK, false, 0.06)
	else:
		_surface(b, tier, -CELL * 0.5, CELL * 0.5, -0.6, 2.8)
		if tier == 3:
			for i in 7:
				b.cone(Transform3D(Basis.IDENTITY, Vector3(-1.2 + i * 0.4, 2.8, 0.0)), 0.1, 0.35, 4, METAL_LIGHT)
	b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), Vector3(CELL, 3.2, 0.4))
	return b.build("Palisade")


static func _cyl_shape(radius: float, height: float) -> Shape3D:
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	return s


static func _add_body(model: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)
	model.add_child(body)
