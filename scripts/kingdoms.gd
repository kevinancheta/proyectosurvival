extends RefCounted
## Los seis reinos de Valdoria. Solo son datos: nombre, sede, materiales y animales de cada uno.
## WorldMap.kingdom_at(x, z) dice a qué reino pertenece un punto; con eso el mapa reparte el mineral
## (rocas con hierro, plata, oro...) y más adelante el tributo, los castillos y los animales.
##
## El rey vive en la capital de la Corona. Los otros cinco reinos le deben tributo, pero pueden
## rebelarse para derrocarlo (eso es del sistema de rey, todavía por hacer).

const CROWN := "corona"

## name: nombre del reino. seat: dónde irá su castillo principal (el de la Corona ya existe).
## ore_scale: multiplica la proporción de rocas con mineral de la región (0 = no hay vetas).
## ores: qué mineral sale y con qué peso relativo. materials: otros recursos propios (para el futuro).
## fauna: animales propios (para la etapa de supervivencia).
const KINGDOMS := {
	"corona": {
		"name": "Reino de la Corona", "seat": Vector2(125, -130), "color": Color(0.85, 0.70, 0.25),
		"ore_scale": 0.6, "ores": {"Hierro": 1.0},
		"materials": ["Trigo", "Lino", "Arcilla", "Piedra de cantera"],
		"fauna": ["Oveja", "Vaca", "Caballo", "Gallina"],
	},
	"nieve": {
		"name": "Reino de la Nieve", "seat": Vector2(60, -700), "color": Color(0.70, 0.82, 0.95),
		"ore_scale": 1.0, "ores": {"Hierro": 0.6, "Plata": 0.4},
		"materials": ["Piedra dura", "Pieles"],
		"fauna": ["Lobo", "Oso", "Alce", "Cabra de montaña", "Zorro"],
	},
	"bosque": {
		"name": "Reino del Bosque", "seat": Vector2(-560, 40), "color": Color(0.20, 0.55, 0.25),
		"ore_scale": 0.0, "ores": {},
		"materials": ["Madera de roble", "Madera de abedul", "Resina", "Hierbas"],
		"fauna": ["Ciervo", "Jabalí", "Conejo", "Zorro", "Lobo del bosque"],
	},
	"pinar": {
		"name": "Reino del Pinar", "seat": Vector2(640, 110), "color": Color(0.15, 0.40, 0.35),
		"ore_scale": 1.0, "ores": {"Cobre": 1.0},
		"materials": ["Madera de pino", "Brea"],
		"fauna": ["Oso", "Lince", "Alce", "Lobo"],
	},
	"baldias": {
		"name": "Reino de las Baldías", "seat": Vector2(640, -470), "color": Color(0.75, 0.40, 0.20),
		"ore_scale": 1.0, "ores": {"Oro": 0.25, "Carbón": 0.5, "Azufre": 0.25},
		"materials": ["Piedra roja"],
		"fauna": ["Buitre", "Serpiente", "Escorpión", "Chacal"],
	},
	"pantano": {
		"name": "Reino del Pantano", "seat": Vector2(560, 600), "color": Color(0.45, 0.50, 0.25),
		"ore_scale": 2.0, "ores": {"Estaño": 1.0},
		"materials": ["Turba", "Juncos", "Hierbas raras"],
		"fauna": ["Cocodrilo", "Serpiente", "Rana", "Jabalí de pantano"],
	},
}

## Color de la roca según el mineral que tiene.
const ORE_COLORS := {
	"Hierro": Color(0.40, 0.27, 0.24),
	"Plata": Color(0.62, 0.66, 0.72),
	"Cobre": Color(0.55, 0.36, 0.22),
	"Oro": Color(0.72, 0.58, 0.20),
	"Carbón": Color(0.14, 0.14, 0.15),
	"Azufre": Color(0.72, 0.68, 0.22),
	"Estaño": Color(0.50, 0.52, 0.50),
}


static func ids() -> Array:
	return KINGDOMS.keys()


static func kingdom_name(id: String) -> String:
	return KINGDOMS[id]["name"] if KINGDOMS.has(id) else id


## Mineral que sale en las rocas de ese reino, elegido con un número r de 0 a 1 (según los pesos).
## Devuelve "" si el reino no tiene vetas.
static func pick_ore(id: String, r: float) -> String:
	var ores: Dictionary = KINGDOMS[id]["ores"]
	var total := 0.0
	for item in ores:
		total += float(ores[item])
	if total <= 0.0:
		return ""
	var acc := 0.0
	var last := ""
	for item in ores:
		acc += float(ores[item]) / total
		last = item
		if r < acc:
			return item
	return last


static func ore_color(item: String) -> Color:
	return ORE_COLORS.get(item, Color(0.40, 0.27, 0.24))


## Todos los minerales que existen en el mundo.
static func all_ores() -> Array:
	return ORE_COLORS.keys()
