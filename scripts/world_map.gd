extends RefCounted
## Diseño geográfico del Reino de Valdoria: regiones, relieve, costa y densidades de recursos.
## Todo son datos y funciones puras, sin azar: el mundo es el mismo en cada partida y en cada cliente.
## Ejes: X = este, Z = sur (el norte es -Z). El centro del mapa es (0, 0).
##
## Mapa (2000 x 2000 m):
##   norte ........ Cordillera Norte (nieve, minas) con un paso para el camino real
##   oeste ........ Gran Bosque de Occidente (madera)
##   centro ....... Llanuras Reales (capital, aldeas, campos)
##   este ......... Pinar del Este (madera), Tierras Baldías al noreste, Marisma al sureste
##   sur .......... Costa: playas al oeste y acantilados al este
##   bordes E/O ... sierras que cierran el mapa

const WORLD_SIZE := 2000.0
const SEA_LEVEL := -2.0
const SEED := 20260609        # semilla fija del mundo
const CLEARING_RADIUS := 25.0 # claro plano donde aparece el jugador

const WaterMapScript := preload("res://scripts/water_map.gd")   # ríos, lagos y puentes
const KingdomsScript := preload("res://scripts/kingdoms.gd")     # los seis reinos y sus recursos

## Regiones del suelo. "center" y "radius" definen una elipse; los bordes se mezclan suavemente.
## trees / rocks / ore / grass: densidades 0..1 (ore = proporción de rocas con mineral).
const REGIONS := {
	"llanuras_reales": {
		"name": "Llanuras Reales", "center": Vector2(60.0, -20.0), "radius": Vector2(430.0, 330.0),
		"base": 5.0, "amp": 8.0, "trees": 0.10, "rocks": 0.30, "ore": 0.12, "grass": 1.00,
		"color": Color(0.33, 0.43, 0.18),
	},
	"bosque_oeste": {
		"name": "Gran Bosque de Occidente", "center": Vector2(-590.0, 40.0), "radius": Vector2(420.0, 700.0),
		"base": 14.0, "amp": 12.0, "trees": 0.95, "rocks": 0.35, "ore": 0.18, "grass": 0.55,
		"color": Color(0.20, 0.31, 0.14),
	},
	"bosque_este": {
		"name": "Pinar del Este", "center": Vector2(640.0, 110.0), "radius": Vector2(340.0, 290.0),
		"base": 9.0, "amp": 9.0, "trees": 0.75, "rocks": 0.35, "ore": 0.20, "grass": 0.60,
		"color": Color(0.25, 0.36, 0.16),
	},
	"marisma": {
		"name": "Marisma de Fenmoor", "center": Vector2(560.0, 610.0), "radius": Vector2(380.0, 240.0),
		"base": 0.6, "amp": 1.2, "trees": 0.22, "rocks": 0.15, "ore": 0.10, "grass": 0.80,
		"color": Color(0.26, 0.30, 0.15),
	},
	"baldias": {
		"name": "Tierras Baldías", "center": Vector2(640.0, -470.0), "radius": Vector2(340.0, 270.0),
		"base": 9.0, "amp": 10.0, "trees": 0.04, "rocks": 1.00, "ore": 0.45, "grass": 0.12,
		"color": Color(0.46, 0.39, 0.25),
	},
}

const MOUNTAIN_NAMES := {
	"cordillera_norte": "Cordillera Norte",
	"montanas_borde": "Sierras del Borde",
	"costa_sur": "Costa Sur",
}

const NORTH_START := 400.0     # a partir de z = -540 empiezan las estribaciones
const NORTH_FULL := 820.0      # y en z = -880 es cordillera completa
const SIDE_START := 780.0      # sierras de los bordes este y oeste
const SIDE_FULL := 940.0
const PASS_X := 120.0          # paso de montaña del camino real
const COAST_Z := 780.0         # donde empieza la costa (varía con ruido)
const SNOW_LINE := 92.0

static var _ready_noise := false
static var _hills := FastNoiseLite.new()
static var _detail := FastNoiseLite.new()
static var _ridge := FastNoiseLite.new()
static var _warp := FastNoiseLite.new()
static var _coast := FastNoiseLite.new()


static func _ensure() -> void:
	if _ready_noise:
		return
	_ready_noise = true
	_hills.seed = SEED
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 0.0045
	_hills.fractal_octaves = 4
	_detail.seed = SEED + 1
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail.frequency = 0.035
	_detail.fractal_octaves = 2
	_ridge.seed = SEED + 2
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.frequency = 0.0032
	_ridge.fractal_octaves = 5
	_warp.seed = SEED + 3
	_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp.frequency = 0.0022
	_coast.seed = SEED + 4
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.frequency = 0.0035
	# El agua se calcula sobre el terreno natural (sin agua): ver natural_height.
	WaterMapScript.build(natural_height)


# ------------------------------------------------------------- máscaras

static func _warped(p: Vector2) -> Vector2:
	return p + Vector2(_warp.get_noise_2d(p.x, p.y), _warp.get_noise_2d(p.y + 500.0, p.x - 300.0)) * 90.0


static func north_mask(p: Vector2) -> float:
	_ensure()
	var zz := -(p.y + _warp.get_noise_2d(p.x * 1.3, 77.0) * 70.0)
	return smoothstep(NORTH_START, NORTH_FULL, zz)


static func side_mask(p: Vector2) -> float:
	_ensure()
	var ex := absf(p.x) + _warp.get_noise_2d(p.y * 1.3, 210.0) * 40.0
	return smoothstep(SIDE_START, SIDE_FULL, ex)


static func mountain_mask(p: Vector2) -> float:
	return maxf(north_mask(p), side_mask(p))


static func coast_start(x: float) -> float:
	_ensure()
	return COAST_Z + _coast.get_noise_2d(x, 0.0) * 70.0


## Peso de cada región del suelo en el punto p (mezcla suave en los bordes).
static func region_weights(p: Vector2) -> Dictionary:
	_ensure()
	var q := _warped(p)
	var out := {}
	for id in REGIONS:
		var r: Dictionary = REGIONS[id]
		var c: Vector2 = r["center"]
		var rad: Vector2 = r["radius"]
		var d := Vector2((q.x - c.x) / rad.x, (q.y - c.y) / rad.y).length()
		out[id] = 1.0 - smoothstep(0.55, 1.0, d)
	return out


## Valor mezclado de una propiedad numérica de las regiones ("trees", "rocks", ...).
static func blend(p: Vector2, key: String) -> float:
	return _blend_from(region_weights(p), key)


static func _blend_from(w: Dictionary, key: String) -> float:
	var sum := 0.0
	var acc := 0.0
	for id in w:
		sum += w[id]
		acc += w[id] * float(REGIONS[id][key])
	if sum < 0.001:
		return float(REGIONS["llanuras_reales"][key])
	return acc / sum


static func blend_color(p: Vector2) -> Color:
	var w := region_weights(p)
	var sum := 0.0
	var acc := Color(0, 0, 0, 0)
	for id in w:
		sum += w[id]
		var c: Color = REGIONS[id]["color"]
		acc += c * float(w[id])
	if sum < 0.001:
		return REGIONS["llanuras_reales"]["color"]
	return acc / sum


## Id de la región que manda en el punto (x, z).
static func region_at(x: float, z: float) -> String:
	var p := Vector2(x, z)
	if north_mask(p) > 0.40:
		return "cordillera_norte"
	if side_mask(p) > 0.40:
		return "montanas_borde"
	if z > coast_start(x) - 50.0:
		return "costa_sur"
	var w := region_weights(p)
	var best := "llanuras_reales"
	var best_w := 0.02
	for id in w:
		if w[id] > best_w:
			best_w = w[id]
			best = id
	return best


## Reino al que pertenece el punto (x, z): "corona", "nieve", "bosque", "pinar", "baldias" o "pantano".
## Cada región del suelo es de un reino; las sierras de los bordes y la costa se reparten entre los vecinos.
static func kingdom_at(x: float, z: float) -> String:
	match region_at(x, z):
		"cordillera_norte": return "nieve"
		"bosque_oeste": return "bosque"
		"bosque_este": return "pinar"
		"baldias": return "baldias"
		"marisma": return "pantano"
		"montanas_borde":
			if x < 0.0:
				return "bosque"
			if z < -200.0:
				return "baldias"
			return "pinar" if z < 400.0 else "pantano"
		"costa_sur":
			return "corona" if x < 300.0 else "pantano"
		_: return "corona"


static func kingdom_name(id: String) -> String:
	return KingdomsScript.kingdom_name(id)


## Mineral que lleva una roca en (x, z) según el reino, con r de 0 a 1 para elegir entre los suyos.
## Devuelve "" si el reino no tiene vetas.
static func ore_item(x: float, z: float, r: float) -> String:
	return KingdomsScript.pick_ore(kingdom_at(x, z), r)


static func region_name(id: String) -> String:
	if REGIONS.has(id):
		return REGIONS[id]["name"]
	return MOUNTAIN_NAMES.get(id, id)


# ---------------------------------------------------------------- relieve

## Altura del terreno con los ríos y lagos ya excavados (sin aplanar para construcciones).
static func height(x: float, z: float) -> float:
	_ensure()
	return WaterMapScript.carve(x, z, natural_height(x, z))


## Altura natural del terreno: relieve y costa, sin ríos ni lagos (con eso se calcula el agua).
static func natural_height(x: float, z: float) -> float:
	_ensure()
	var p := Vector2(x, z)

	# 1. Suelo: colinas suaves según la región.
	var w := region_weights(p)
	var h := _blend_from(w, "base") + _blend_from(w, "amp") * _hills.get_noise_2d(x, z) + _detail.get_noise_2d(x, z) * 0.9
	h = lerpf(float(REGIONS["llanuras_reales"]["base"]), h, smoothstep(CLEARING_RADIUS, CLEARING_RADIUS + 45.0, p.length()))
	# Tierras Baldías: mesetas y cerros rocosos.
	var wb: float = w["baldias"]
	if wb > 0.0:
		var rb := clampf(_ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
		h += wb * rb * rb * 26.0

	# 2. Montañas: cordillera al norte y sierras en los bordes este y oeste.
	var nm := north_mask(p)
	var sm := side_mask(p)
	var ridge01 := clampf(_ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
	var peaks := pow(ridge01, 1.25)
	var mtn_n := nm * (30.0 + 175.0 * peaks)
	# Paso de montaña: la cordillera baja donde pasa el camino real.
	var pass_x := PASS_X + _warp.get_noise_2d(z * 0.8, 400.0) * 60.0
	var pass_mask := smoothstep(10.0, 110.0, absf(x - pass_x))
	mtn_n *= lerpf(0.28, 1.0, pass_mask)
	var mtn_s := sm * (25.0 + 120.0 * peaks)
	h += maxf(mtn_n, mtn_s)

	# 3. Costa sur: playas al oeste, acantilados al este.
	var z0 := coast_start(x)
	var cliff := smoothstep(150.0, 480.0, x)
	var width := lerpf(230.0, 55.0, cliff)
	var t := smoothstep(z0, z0 + width, z)
	var shelf := cliff * 7.0 * smoothstep(z0 - 170.0, z0 - 25.0, z) * (1.0 - t)
	h = h * (1.0 - t) + (-16.0) * t + shelf
	return h


# ------------------------------------------------- recursos y vegetación
## Densidades 0..1 que usa el reparto de árboles, rocas y pasto. Son una primera versión por región;
## la etapa de vegetación y recursos las afina.

static func _beach(x: float, z: float) -> float:
	## 1 en la franja de playa y costa, 0 tierra adentro.
	return smoothstep(coast_start(x) - 150.0, coast_start(x) - 40.0, z)


## 0 en el agua y en las rampas de los puentes, 1 a partir de "full" metros de la orilla.
## "start" es la distancia a la orilla (en metros) donde empieza a crecer.
static func _shore_clear(x: float, z: float, start: float, full: float) -> float:
	if WaterMapScript.near_bridge(x, z, 2.0):
		return 0.0
	var wd := WaterMapScript.water_distance(x, z)
	if wd >= WaterMapScript.NO_RIVER:
		return 1.0
	return smoothstep(start, full, wd)


static func tree_density(x: float, z: float, h: float) -> float:
	var p := Vector2(x, z)
	var mm := mountain_mask(p)
	var d := lerpf(blend(p, "trees"), 0.55, smoothstep(0.0, 0.5, mm))
	d *= 1.0 - smoothstep(60.0, 115.0, h)                    # límite del bosque en altura
	d *= smoothstep(SEA_LEVEL + 1.0, SEA_LEVEL + 5.0, h)     # nada bajo el agua ni en la orilla
	if z > 400.0:
		d *= 1.0 - _beach(x, z)
	d *= _shore_clear(x, z, 0.5, 4.0)                        # ni en el agua ni pegado a la orilla
	return d


## (probabilidad de roble, probabilidad de árbol seco) según la región.
static func tree_mix(x: float, z: float) -> Vector2:
	match region_at(x, z):
		"llanuras_reales": return Vector2(0.60, 0.03)
		"bosque_oeste": return Vector2(0.08, 0.02)
		"bosque_este": return Vector2(0.20, 0.02)
		"marisma": return Vector2(0.15, 0.50)
		"baldias": return Vector2(0.0, 0.80)
		"costa_sur": return Vector2(0.30, 0.05)
		_: return Vector2(0.0, 0.06)


static func rock_density(x: float, z: float, h: float) -> float:
	var p := Vector2(x, z)
	var d := lerpf(blend(p, "rocks"), 1.0, smoothstep(0.0, 0.6, mountain_mask(p)))
	d *= smoothstep(SEA_LEVEL + 0.5, SEA_LEVEL + 3.0, h)
	d *= _shore_clear(x, z, -0.5, 1.5)                       # las rocas sí pueden asomar en la orilla
	return d


## Proporción de rocas que llevan mineral.
static func ore_chance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var base := lerpf(blend(p, "ore"), 0.5, mountain_mask(p))
	return clampf(base * float(KingdomsScript.KINGDOMS[kingdom_at(x, z)]["ore_scale"]), 0.0, 0.9)


static func grass_density(x: float, z: float, h: float) -> float:
	var p := Vector2(x, z)
	var d := blend(p, "grass") * (1.0 - smoothstep(0.1, 0.6, mountain_mask(p)))
	d *= 1.0 - smoothstep(70.0, 110.0, h)
	d *= smoothstep(SEA_LEVEL + 1.0, SEA_LEVEL + 5.0, h)
	if z > 400.0:
		d *= 1.0 - _beach(x, z)
	d *= _shore_clear(x, z, 0.3, 2.5)
	return d


# ------------------------------------------------------------------ agua

## Distancia en metros a la orilla del agua más cercana (negativa dentro del agua; enorme si no hay agua cerca).
static func water_distance(x: float, z: float) -> float:
	_ensure()
	return WaterMapScript.water_distance(x, z)


## true si (x, z) está dentro del agua o sobre un puente o sus rampas (ahí no va vegetación ni nada suelto).
static func blocked_by_water(x: float, z: float) -> bool:
	_ensure()
	return WaterMapScript.near_bridge(x, z, 2.0) or WaterMapScript.water_distance(x, z) < 0.4


static func is_water(x: float, z: float) -> bool:
	_ensure()
	return WaterMapScript.is_water(x, z)


## Altura de la superficie del agua en (x, z), o -1e9 si ahí no hay agua (el mar no cuenta).
static func water_surface(x: float, z: float) -> float:
	_ensure()
	return WaterMapScript.surface_at(x, z)
