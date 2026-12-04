extends RefCounted
## Las piezas que se pueden construir, como en Rust: se colocan con el PLANO siempre de PAJA (100 de vida) y
## después se mejoran con el MARTILLO a madera, piedra o metal. Cada nivel cuesta un material distinto.
## Medidas: la grilla es de 3 m. Un muro mide 3 m de largo y 3.2 m de alto sobre el piso.
## Las puertas y las ventanas NO vienen con la pared: la pared trae solo el marco (el hueco con su borde de madera) y la
## puerta o ventana es un objeto aparte (se va a craftear) que se coloca en el marco, se abre, se quita y se cambia por una mejor.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const MedievalFactory := preload("res://scripts/medieval_factory.gd")

const CELL := 3.0
const WALL_H := 3.2
const DOOR_HALF_W := 0.7        # medio ancho del hueco de la puerta (1,4 m: se pasa sin chocar)
const DOOR_TOP := 2.5           # altura del hueco de la puerta
const WINDOW_HALF_W := 0.7      # medio ancho del hueco de la ventana
const WINDOW_SILL := 1.1        # altura del borde de abajo del hueco
const WINDOW_TOP := 2.4         # altura del borde de arriba

# Escalera en L dentro de una casilla: sube hacia +X pegada al costado -Z, gira en la esquina (descansillo) y sube hacia
# +Z pegada al costado +X. Los últimos 0.45 m quedan como descanso al ras del entrepiso (que tiene el hueco de la escalera).
const STAIR_W := 1.05           # ancho de la escalera
const STAIR_END := 0.45         # descanso al ras del entrepiso, al final del segundo tramo (cabe el jugador pegado a la pared)
const STAIR_RUN1 := CELL - STAIR_W                       # largo del primer tramo
const STAIR_RUN2 := CELL - STAIR_W - STAIR_END           # largo del segundo tramo
const STAIR_RISE1 := WALL_H * STAIR_RUN1 / (STAIR_RUN1 + STAIR_RUN2)   # lo que sube el primero (misma inclinación en los dos)
const STAIR_RISE2 := WALL_H - STAIR_RISE1
const STAIR_Z := -(CELL * 0.5 - STAIR_W * 0.5)           # centro del primer tramo a lo ancho
const STAIR_X2 := CELL * 0.5 - STAIR_W * 0.5             # centro del segundo tramo a lo ancho

# Puertas y ventanas que se colocan en los marcos (una por nivel). Todavía no se craftean: por ahora se consiguen de prueba.
const LEAF_ITEMS := {
	"door": ["Puerta de paja", "Puerta de madera", "Puerta de piedra", "Puerta de metal"],
	"window": ["Ventana de paja", "Ventana de madera", "Ventana de piedra", "Ventana de metal"],
}

const TIERS := ["Paja", "Madera", "Piedra", "Metal"]
const TIER_ITEM := ["Palo", "Tronco", "Piedra", "Hierro"]   # con qué se paga cada nivel
const STRAW_HP := 100.0                                      # vida de toda pieza de paja
const TIER_HP_MULT := [1.0, 2.5, 6.0, 10.0]                  # paja 100, madera 250, piedra 600, metal 1000
const LEVEL_LOSS := 0.85        # cada piso aguanta el 85% del de abajo: 100%, 85%, 72%, 61%, 52%, 44%...
const LEVEL_MIN := 0.1          # y nunca baja del 10%: los pisos son ilimitados pero cada vez más frágiles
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
	"window":   {"name": "Pared con marco de ventana",  "short": "M. ventana", "units": 7,  "snap": "edge", "needs": "Borde de un cimiento o entrepiso"},
	"door":     {"name": "Pared con marco de puerta",   "short": "M. puerta",  "units": 6,  "snap": "edge", "needs": "Borde de un cimiento o entrepiso"},
	"stairs":   {"name": "Escalera en L",     "short": "Escalera",  "units": 10, "snap": "cell", "needs": "Sobre un cimiento (ocupa un costado)"},
	"deck":     {"name": "Entrepiso",         "short": "Entrepiso", "units": 8,  "snap": "cell", "needs": "Cimiento con paredes abajo"},
	"roof":     {"name": "Techo",             "short": "Techo",     "units": 8,  "snap": "cell", "needs": "Pared al lado (sobre cimiento o entrepiso)"},
	"palisade": {"name": "Empalizada",        "short": "Empalizada", "units": 6, "snap": "edge", "needs": "Suelo firme, fuera del agua"},
	"campfire": {"name": "Fogata",            "short": "Fogata",    "cost": {"Tronco": 2, "Piedra": 3}, "hp": 20.0, "snap": "free", "needs": "Suelo firme, fuera del agua"},
}


## Nombre del objeto que se coloca en un marco ("Puerta de madera"). id: "door" o "window".
static func leaf_item(id: String, tier: int) -> String:
	return LEAF_ITEMS[id][tier]


static func has_leaf_slot(id: String) -> bool:
	return LEAF_ITEMS.has(id)


static func is_tiered(id: String) -> bool:
	return PIECES[id].has("units")


## Cuánto cuesta tener la pieza en ese nivel (0 = paja ... 3 = metal).
static func cost(id: String, tier: int) -> Dictionary:
	if not is_tiered(id):
		return PIECES[id]["cost"]
	return {TIER_ITEM[tier]: int(ceil(float(PIECES[id]["units"]) * TIER_COST[tier]))}


## Cuánto de su resistencia conserva una pieza según el piso en el que está (0 = el de abajo: 100%).
static func level_factor(level: int) -> float:
	return maxf(pow(LEVEL_LOSS, maxi(level, 0)), LEVEL_MIN)


static func max_hp(id: String, tier: int, level: int = 0) -> float:
	if not is_tiered(id):
		return float(PIECES[id]["hp"])
	return STRAW_HP * float(TIER_HP_MULT[tier]) * level_factor(level)


static func cost_text(c: Dictionary) -> String:
	var parts := PackedStringArray()
	for item in c:
		parts.append("%d %s" % [c[item], item])
	return ", ".join(parts)


## Devuelve el modelo terminado. Siempre trae un nodo "Body" con las colisiones.
## variant: "hole" = entrepiso con el hueco de la escalera.
static func make_model(id: String, tier: int = 0, variant: String = "") -> Node3D:
	match id:
		"floor": return _floor(tier)
		"deck": return _deck(tier, variant == "hole")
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
	var b := MeshBuilder.new(20 + tier + (4 if kind == "door" else 0) + (8 if kind == "window" else 0))
	var top := WALL_H
	var side_cy := (top - 0.8) * 0.5          # los colisionadores de las partes macizas van de -0.8 a la altura de la pared
	var side_h := top + 0.8
	if kind == "door":
		# Marco de puerta: el hueco hasta el piso, con su borde de madera. La puerta se coloca después.
		_surface(b, tier, -CELL * 0.5, -DOOR_HALF_W, -0.6, top, 1)
		_surface(b, tier, DOOR_HALF_W, CELL * 0.5, -0.6, top, 2)
		_surface(b, tier, -DOOR_HALF_W, DOOR_HALF_W, DOOR_TOP, top, 3)
		var side_w := CELL * 0.5 - DOOR_HALF_W
		var side_x := DOOR_HALF_W + side_w * 0.5
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(-side_x, side_cy, 0.0)), Vector3(side_w, side_h, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(side_x, side_cy, 0.0)), Vector3(side_w, side_h, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, (DOOR_TOP + top) * 0.5, 0.0)), Vector3(DOOR_HALF_W * 2.0, top - DOOR_TOP, 0.34))
		for sx in [-DOOR_HALF_W, DOOR_HALF_W]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(sx, DOOR_TOP * 0.5, 0.0)), Vector3(0.1, DOOR_TOP + 0.1, 0.3), PLANK, false)
		b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, DOOR_TOP, 0.0)), Vector3(DOOR_HALF_W * 2.0 + 0.1, 0.1, 0.3), PLANK, false)
	elif kind == "window":
		# Marco de ventana: el hueco con su borde de madera. La ventana se coloca después.
		_surface(b, tier, -CELL * 0.5, -WINDOW_HALF_W, -0.6, top, 1)
		_surface(b, tier, WINDOW_HALF_W, CELL * 0.5, -0.6, top, 2)
		_surface(b, tier, -WINDOW_HALF_W, WINDOW_HALF_W, -0.6, WINDOW_SILL, 3)
		_surface(b, tier, -WINDOW_HALF_W, WINDOW_HALF_W, WINDOW_TOP, top, 4)
		var side_w := CELL * 0.5 - WINDOW_HALF_W
		var side_x := WINDOW_HALF_W + side_w * 0.5
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(-side_x, side_cy, 0.0)), Vector3(side_w, side_h, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(side_x, side_cy, 0.0)), Vector3(side_w, side_h, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, (WINDOW_SILL - 0.6) * 0.5, 0.0)), Vector3(WINDOW_HALF_W * 2.0, WINDOW_SILL + 0.6, 0.34))
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, (WINDOW_TOP + top) * 0.5, 0.0)), Vector3(WINDOW_HALF_W * 2.0, top - WINDOW_TOP, 0.34))
		var fh := WINDOW_TOP - WINDOW_SILL
		for sx in [-WINDOW_HALF_W, WINDOW_HALF_W]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(sx, (WINDOW_SILL + WINDOW_TOP) * 0.5, 0.0)), Vector3(0.1, fh + 0.1, 0.3), PLANK, false)
		for sy in [WINDOW_SILL, WINDOW_TOP]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, sy, 0.0)), Vector3(WINDOW_HALF_W * 2.0 + 0.1, 0.1, 0.3), PLANK, false)
	else:
		_surface(b, tier, -CELL * 0.5, CELL * 0.5, -0.6, top)
		b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(0.0, side_cy, 0.0)), Vector3(CELL, side_h, 0.34))
	var model := b.build("Door" if kind == "door" else ("Window" if kind == "window" else "Wall"))
	if kind == "door" or kind == "window":
		# Donde se engancha la hoja (la bisagra, a la izquierda del hueco) de la puerta o ventana que se coloque.
		var slot := Node3D.new()
		slot.name = "LeafSlot"
		slot.position = Vector3(-(DOOR_HALF_W if kind == "door" else WINDOW_HALF_W), 0.0 if kind == "door" else WINDOW_SILL, 0.0)
		model.add_child(slot)
	return model


## La puerta o ventana que se coloca en un marco, de ese nivel. Su origen es la bisagra: al abrirse gira sobre ese punto.
## id: "door" o "window".
static func make_leaf(id: String, tier: int) -> Node3D:
	var door := id == "door"
	var half := DOOR_HALF_W if door else WINDOW_HALF_W
	var w := half * 2.0 - 0.04
	var h := (DOOR_TOP if door else WINDOW_TOP - WINDOW_SILL) - 0.04
	var cols := [STRAW_B, PLANK, STONE_B, METAL]
	var bars := [ROPE, LOG_DARK, Color(0.30, 0.30, 0.30), METAL_LIGHT]
	var b := MeshBuilder.new(60 + tier + (4 if door else 0))
	b.box(Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.02, h * 0.5, 0.0)), Vector3(w, h, 0.09), cols[tier])
	for f in [0.25, 0.75]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.02, h * f, 0.0)), Vector3(w, 0.09, 0.13), bars[tier], false)
	if not door:
		b.box(Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.02, h * 0.5, 0.0)), Vector3(0.09, h, 0.13), bars[tier], false)
	else:
		b.box(Transform3D(Basis.IDENTITY, Vector3(w - 0.12, h * 0.48, 0.07)), Vector3(0.08, 0.16, 0.06), MedievalFactory.GOLD, false)
	var leaf := b.build("Leaf")
	return leaf


## Entrepiso. Con hueco: deja libre el espacio de la escalera en L y conserva el descanso al ras al final del segundo tramo,
## para pasar de la escalera al piso de arriba caminando.
static func _deck(tier: int, hole: bool) -> Node3D:
	if not hole:
		return _floor(tier, 0.3)
	var b := MeshBuilder.new(16 + tier)
	var cols := [STRAW_B, PLANK, STONE_B, METAL]
	var lines := [STRAW_A, LOG_DARK, Color(0.30, 0.30, 0.30), METAL_LIGHT]
	var thick := 0.3
	var split := CELL * 0.5 - STAIR_W                    # donde empieza el segundo tramo (a lo ancho de X)
	var zs := -CELL * 0.5 + STAIR_W                       # donde termina el primer tramo (a lo ancho de Z)
	var big_w := split + CELL * 0.5                       # la parte grande del piso de arriba: x desde el borde hasta `split`
	var big_d := CELL * 0.5 - zs
	b.box(Transform3D(Basis.IDENTITY, Vector3(-CELL * 0.5 + big_w * 0.5, -thick * 0.5, zs + big_d * 0.5)), Vector3(big_w, thick, big_d), cols[tier])
	b.box(Transform3D(Basis.IDENTITY, Vector3(STAIR_X2, -thick * 0.5, CELL * 0.5 - STAIR_END * 0.5)), Vector3(STAIR_W, thick, STAIR_END), cols[tier])
	for i in 3:
		var x := -CELL * 0.5 + 0.3 + i * 0.6
		b.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.005, zs + big_d * 0.5)), Vector3(0.04, 0.02, big_d), lines[tier], false)
	return b.build("DeckHole")


## Escalera en L dentro de una casilla, con escalones abiertos: tablas sueltas con aire entre una y otra y dos largueros
## inclinados por tramo, como una escalera de madera de verdad. Se camina por rampas lisas (las colisiones) para no
## trabarse; las tablas quedan a la altura de esa rampa (los pies se hunden un poco en cada una, nunca flotan).
static func _stairs(tier: int) -> Node3D:
	var b := MeshBuilder.new(50 + tier)
	var cols := [STRAW_B, PLANK, STONE_B, METAL]
	var n1 := 9
	var n2 := 7
	var side: Color = cols[tier].darkened(0.2)    # largueros y patas: la misma madera, un poco más oscura
	var plank := 0.06                       # grosor de una tabla
	var gap := 0.6                          # cuánto del paso ocupa la tabla (el resto es aire)
	var z0 := -CELL * 0.5 + STAIR_W         # donde empieza el segundo tramo (a lo largo de Z)
	var a1 := atan2(STAIR_RISE1, STAIR_RUN1)
	var a2 := atan2(STAIR_RISE2, STAIR_RUN2)
	var s1 := sqrt(STAIR_RUN1 * STAIR_RUN1 + STAIR_RISE1 * STAIR_RISE1)
	var s2 := sqrt(STAIR_RUN2 * STAIR_RUN2 + STAIR_RISE2 * STAIR_RISE2)

	# Primer tramo (hacia +X, pegado al costado -Z): tablas y dos largueros.
	for i in n1:
		var run := STAIR_RUN1 / n1
		var h := (i + 0.5) / n1 * STAIR_RISE1
		b.box(Transform3D(Basis.IDENTITY, Vector3(-CELL * 0.5 + (i + 0.5) * run, h - plank * 0.5, STAIR_Z)),
			Vector3(run * gap, plank, STAIR_W - 0.1), cols[tier], false)
	var mid1 := Vector2(-CELL * 0.5 + STAIR_RUN1 * 0.5, STAIR_RISE1 * 0.5) - Vector2(-sin(a1), cos(a1)) * 0.11
	for sz in [-1.0, 1.0]:
		b.box(Transform3D(Basis(Vector3.BACK, a1), Vector3(mid1.x, mid1.y, STAIR_Z + sz * (STAIR_W * 0.5 - 0.035))),
			Vector3(s1 + 0.08, 0.2, 0.06), side, false)

	# Descansillo de la esquina: una losa fina con su borde y cuatro patas hasta el piso.
	var lx := STAIR_X2
	b.box(Transform3D(Basis.IDENTITY, Vector3(lx, STAIR_RISE1 - 0.05, STAIR_Z)), Vector3(STAIR_W, 0.1, STAIR_W), cols[tier], false)
	for dx in [-1.0, 1.0]:
		b.box(Transform3D(Basis.IDENTITY, Vector3(lx + dx * (STAIR_W * 0.5 - 0.035), STAIR_RISE1 - 0.19, STAIR_Z)),
			Vector3(0.07, 0.18, STAIR_W), side, false)
	for dz in [-1.0, 1.0]:
		for dx in [-1.0, 1.0]:
			b.box(Transform3D(Basis.IDENTITY, Vector3(lx + dx * (STAIR_W * 0.5 - 0.06), (STAIR_RISE1 - 0.1) * 0.5, STAIR_Z + dz * (STAIR_W * 0.5 - 0.06))),
				Vector3(0.07, STAIR_RISE1 - 0.1, 0.07), side, false)

	# Segundo tramo (hacia +Z, pegado al costado +X): tablas y dos largueros.
	for i in n2:
		var run := STAIR_RUN2 / n2
		var h := STAIR_RISE1 + (i + 0.5) / n2 * STAIR_RISE2
		b.box(Transform3D(Basis.IDENTITY, Vector3(STAIR_X2, h - plank * 0.5, z0 + (i + 0.5) * run)),
			Vector3(STAIR_W - 0.1, plank, run * gap), cols[tier], false)
	var mid2 := Vector2(z0 + STAIR_RUN2 * 0.5, STAIR_RISE1 + STAIR_RISE2 * 0.5) + Vector2(sin(a2), -cos(a2)) * 0.11
	for sx in [-1.0, 1.0]:
		b.box(Transform3D(Basis(Vector3.RIGHT, -a2), Vector3(STAIR_X2 + sx * (STAIR_W * 0.5 - 0.035), mid2.y, mid2.x)),
			Vector3(0.06, 0.2, s2 + 0.08), side, false)

	# Colisiones: dos rampas y el descansillo (no se ven, y no tienen huecos).
	var m1 := Vector2(-CELL * 0.5 + STAIR_RUN1 * 0.5, STAIR_RISE1 * 0.5) - Vector2(-sin(a1), cos(a1)) * 0.2
	b.add_box_collider(Transform3D(Basis(Vector3.BACK, a1), Vector3(m1.x, m1.y, STAIR_Z)), Vector3(s1 + 0.02, 0.4, STAIR_W))
	b.add_box_collider(Transform3D(Basis.IDENTITY, Vector3(STAIR_X2, STAIR_RISE1 - 0.2, STAIR_Z)), Vector3(STAIR_W, 0.4, STAIR_W))
	var mid_z := z0 + STAIR_RUN2 * 0.5
	var mid_y := STAIR_RISE1 + STAIR_RISE2 * 0.5
	var c2 := Vector2(mid_z + 0.2 * sin(a2), mid_y - 0.2 * cos(a2))
	b.add_box_collider(Transform3D(Basis(Vector3.RIGHT, -a2), Vector3(STAIR_X2, c2.y, c2.x)), Vector3(STAIR_W, 0.4, s2 + 0.02))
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
