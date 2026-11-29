extends RefCounted
## El agua del Reino de Valdoria: ríos, lagos y los sitios de los puentes.
## Igual que WorldMap, todo son datos y funciones puras, sin azar: el agua es la misma en cada partida.
## Ejes: X = este, Z = sur (el norte es -Z). WorldMap la usa para excavar el terreno (carve) y para
## saber dónde no van árboles; WaterBuilder la usa para dibujar la superficie y los puentes.
##
## Cómo funciona:
##  - Cada río es una curva de puntos de control. Se suaviza (Catmull-Rom), se le agrega un meandro con
##    ruido y se calcula la altura de su superficie: siempre baja río abajo y nunca queda sobre el terreno.
##  - La distancia de cada punto del mapa al río más cercano se guarda en una grilla de 4 m (la misma que
##    la malla del terreno), así que consultarla cuesta casi nada.
##  - El cauce es una parábola bajo la superficie; después viene una orilla suave que sube hasta el terreno.
##  - Los lagos son elipses con la orilla irregular. Su nivel es el del punto más bajo de la orilla.

const WORLD_SIZE := 2000.0     # igual que WorldMap.WORLD_SIZE (no se importa para evitar una referencia circular)
const STEP := 4.0              # metros por cuadro de la grilla (igual que CELL_STEP de main.gd)
const SEA_LEVEL := -2.0
const SEED := 20260609 + 40
const SAMPLE_SPACING := 8.0    # metros entre muestras de un río
const SLOPE_FLOOR := 0.003     # caída mínima de la superficie del río (30 cm cada 100 m)
const MAX_EXCESS := 40.0       # diferencia máxima (en metros) entre el agua y el terreno que se corrige con la orilla
const BANK_SLOPE := 1.6        # metros de orilla por cada metro de diferencia entre el agua y el terreno (laderas suaves)
const NO_RIVER := 100000.0

## Ríos. pts: puntos de control de la naciente a la desembocadura (se corta solo al llegar al mar).
## w0 / w1: medio ancho al nacer y al desembocar. bank: orilla en metros. depth: profundidad del cauce.
## lake: si nace de un lago, la superficie arranca al nivel de ese lago.
const RIVERS := {
	"rio_valdor": {
		"name": "Río Valdor", "w0": 14.0, "w1": 24.0, "bank": 12.0, "depth": 3.2, "lake": "lago_boreal",
		"pts": [
			Vector2(205, -420), Vector2(208, -340), Vector2(220, -250), Vector2(234, -190), Vector2(238, -130),
			Vector2(232, -60), Vector2(215, 70), Vector2(190, 170), Vector2(170, 280), Vector2(150, 390),
			Vector2(130, 500), Vector2(110, 610), Vector2(95, 700), Vector2(85, 790), Vector2(80, 900),
		],
	},
	"rio_hojarasca": {
		"name": "Río Hojarasca", "w0": 4.0, "w1": 8.0, "bank": 9.0, "depth": 1.6, "lake": "lago_espejo",
		"pts": [
			Vector2(-500, -150), Vector2(-470, -120), Vector2(-440, -40), Vector2(-455, 60), Vector2(-430, 160),
			Vector2(-380, 260), Vector2(-330, 360), Vector2(-300, 460), Vector2(-300, 560), Vector2(-310, 660),
			Vector2(-320, 760), Vector2(-325, 900),
		],
	},
	"arroyo_claro": {
		"name": "Arroyo Claro", "w0": 3.0, "w1": 5.5, "bank": 8.0, "depth": 1.4, "lake": "lago_rey",
		"pts": [
			Vector2(-120, -260), Vector2(-190, -230), Vector2(-250, -150), Vector2(-260, -30), Vector2(-240, 90),
			Vector2(-220, 200), Vector2(-200, 320), Vector2(-190, 440), Vector2(-195, 560), Vector2(-205, 680),
			Vector2(-215, 790), Vector2(-215, 900),
		],
	},
}

## Lagos. center / radius (elipse en metros), depth: profundidad en el centro.
const LAKES := {
	"lago_boreal": {"name": "Lago Boreal", "center": Vector2(205, -420), "radius": Vector2(95, 55), "depth": 7.0},
	"lago_espejo": {"name": "Lago Espejo", "center": Vector2(-500, -150), "radius": Vector2(75, 55), "depth": 4.5},
	"lago_rey": {"name": "Lago del Rey", "center": Vector2(-120, -260), "radius": Vector2(95, 65), "depth": 4.0},
	"charca_fenmoor_1": {"name": "Charca de Fenmoor", "center": Vector2(520, 560), "radius": Vector2(45, 30), "depth": 1.2},
	"charca_fenmoor_2": {"name": "Charca de Fenmoor", "center": Vector2(610, 650), "radius": Vector2(35, 28), "depth": 1.2},
	"charca_fenmoor_3": {"name": "Charca de Fenmoor", "center": Vector2(470, 650), "radius": Vector2(30, 24), "depth": 1.0},
	"charca_fenmoor_4": {"name": "Charca de Fenmoor", "center": Vector2(655, 565), "radius": Vector2(26, 20), "depth": 1.0},
}

## Fosos: un anillo de agua alrededor de un lugar (la capital). center / radius: el centro y el radio del
## eje del anillo; half_width: medio ancho; river: el río con el que se junta (el foso toma su nivel de agua
## en el punto de ese río más cercano a "near"). El Valdor pasa tangente al anillo, así que se juntan.
const MOATS := {
	"foso_capital": {
		"name": "Foso de la Capital", "center": Vector2(125, -130), "radius": 100.0, "half_width": 10.0,
		"bank": 12.0, "depth": 3.0, "river": "rio_valdor", "near": Vector2(238, -130),
	},
}

## Puentes. near: punto aproximado; el puente se coloca en el punto del río más cercano. Los del foso llevan
## moat (el foso) y angle (grados, 0 = este, 90 = sur): la capital tiene UN solo puente de entrada.
## kind: "stone" (piedra, con pilares y parapetos) o "wood" (madera, con barandas).
const BRIDGES := [
	{"name": "Puente de la Capital", "moat": "foso_capital", "angle": 104.0, "kind": "stone", "deck_w": 6.0},
	{"name": "Puente del Rey", "river": "rio_valdor", "near": Vector2(215, 60), "kind": "stone"},
	{"name": "Puente de los Molinos", "river": "rio_valdor", "near": Vector2(150, 390), "kind": "wood"},
	{"name": "Pasarela del Claro", "river": "arroyo_claro", "near": Vector2(-240, 90), "kind": "wood"},
	{"name": "Puente del Bosque", "river": "rio_hojarasca", "near": Vector2(-380, 260), "kind": "wood"},
]

static var _built := false
static var _noise := FastNoiseLite.new()
static var _n := 0
static var _dist := PackedFloat32Array()
static var _surf := PackedFloat32Array()
static var _wid := PackedFloat32Array()
static var _ridx := PackedInt32Array()
static var _rivers := {}        # id -> {pts, surf, wid, params, index}
static var _river_list: Array = []
static var _lakes := {}         # id -> {c, r, level, depth, rmin}
static var _lake_list: Array = []
static var _moats := {}         # id -> {c, r, w, level, depth, bank, name}
static var _moat_list: Array = []
static var _bridges: Array = []

# resultado de la última consulta a la grilla (para no crear un arreglo en cada llamada)
static var _q_d := NO_RIVER
static var _q_s := 0.0
static var _q_w := 0.0
static var _q_i := -1


## La llama WorldMap una sola vez. "natural" es WorldMap.natural_height (el terreno sin agua).
static func build(natural: Callable) -> void:
	if _built:
		return
	_built = true
	_noise.seed = SEED
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_n = int(WORLD_SIZE / STEP) + 1
	_dist.resize(_n * _n)
	_dist.fill(NO_RIVER)
	_surf.resize(_n * _n)
	_surf.fill(0.0)
	_wid.resize(_n * _n)
	_wid.fill(0.0)
	_ridx.resize(_n * _n)
	_ridx.fill(-1)

	# Los lagos primero: algunos ríos nacen de ellos.
	for id in LAKES:
		_make_lake(id, natural)
	var k := 0
	for id in RIVERS:
		_make_river(id, k, natural)
		_river_list.append(id)
		k += 1
	for id in MOATS:
		_make_moat(id)
	_place_bridges()


# ------------------------------------------------------------------ foso

static func _make_moat(id: String) -> void:
	var def: Dictionary = MOATS[id]
	var rv: Dictionary = _rivers[def["river"]]
	var pts: PackedVector2Array = rv["pts"]
	var near: Vector2 = def["near"]
	var best := 0
	var best_d := 1e18
	for i in pts.size():
		var d := pts[i].distance_squared_to(near)
		if d < best_d:
			best_d = d
			best = i
	var surf: PackedFloat32Array = rv["surf"]
	_moats[id] = {
		"c": def["center"], "r": float(def["radius"]), "w": float(def["half_width"]), "level": float(surf[best]),
		"depth": float(def["depth"]), "bank": float(def["bank"]), "name": def["name"],
	}
	_moat_list.append(_moats[id])


static func moat_ids() -> Array:
	return MOATS.keys()


## {c, r, w, level, depth, bank, name} del foso, o {} si no existe.
static func moat(id: String) -> Dictionary:
	return _moats.get(id, {})


# ------------------------------------------------------------------ lagos

static func _lake_shore(p: Vector2) -> float:
	## Factor que vuelve irregular la orilla (0,80 a 1,20 del radio).
	return 1.0 + 0.2 * _noise.get_noise_2d(p.x * 0.012, p.y * 0.012 + 77.0)


static func _make_lake(id: String, natural: Callable) -> void:
	var def: Dictionary = LAKES[id]
	var c: Vector2 = def["center"]
	var r: Vector2 = def["radius"]
	var lowest: float = natural.call(c.x, c.y)
	for i in 32:
		var a := TAU * i / 32.0
		var p := c + Vector2(cos(a) * r.x, sin(a) * r.y) * 1.2 * _lake_shore(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		lowest = minf(lowest, natural.call(p.x, p.y))
	_lakes[id] = {
		"c": c, "r": r, "level": lowest - 0.5, "depth": float(def["depth"]), "rmin": minf(r.x, r.y),
		"name": def["name"],
	}
	_lake_list.append(_lakes[id])


## Distancia normalizada al centro del lago (1 = orilla), con la orilla irregular.
static func _lake_d(l: Dictionary, x: float, z: float) -> float:
	var c: Vector2 = l["c"]
	var r: Vector2 = l["r"]
	var dx := (x - c.x) / r.x
	var dz := (z - c.y) / r.y
	return sqrt(dx * dx + dz * dz) / _lake_shore(Vector2(x, z))


static func lake_ids() -> Array:
	return LAKES.keys()


## {c, r, level, depth, rmin, name} del lago, o {} si no existe.
static func lake(id: String) -> Dictionary:
	return _lakes.get(id, {})


## Punto del contorno del lago (radio multiplicado por "factor"), para dibujar la superficie.
static func lake_outline_point(id: String, angle: float, factor: float) -> Vector2:
	var l: Dictionary = _lakes[id]
	var c: Vector2 = l["c"]
	var r: Vector2 = l["r"]
	var dir := Vector2(cos(angle) * r.x, sin(angle) * r.y)
	return c + dir * factor * _lake_shore(c + dir)


# ------------------------------------------------------------------ ríos

static func _make_river(id: String, index: int, natural: Callable) -> void:
	var def: Dictionary = RIVERS[id]
	var ctrl: Array = def["pts"]
	var pts := PackedVector2Array()

	# 1. Curva suave por los puntos de control (Catmull-Rom).
	for i in ctrl.size() - 1:
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, ctrl.size() - 1)]
		var steps := maxi(2, int(ceil(p1.distance_to(p2) / SAMPLE_SPACING)))
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t
			var t3 := t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	pts.append(ctrl[ctrl.size() - 1])

	# 2. Meandro: un desvío lateral con ruido (más suave en la naciente y en la desembocadura).
	var meander := PackedVector2Array()
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var tg := (b - a).normalized()
		var nrm := Vector2(-tg.y, tg.x)
		var taper := minf(1.0, minf(float(i) / 8.0, float(pts.size() - 1 - i) / 8.0))
		var off := _noise.get_noise_2d(pts[i].x * 0.006 + index * 31.0, pts[i].y * 0.006) * 16.0 * taper
		meander.append(pts[i] + nrm * off)
	pts = meander

	# 3. Se corta donde el terreno ya está bajo el mar (la desembocadura).
	var cut := pts.size()
	var h_nat := PackedFloat32Array()
	for i in pts.size():
		var h: float = natural.call(pts[i].x, pts[i].y)
		h_nat.append(h)
		if i > 6 and h < SEA_LEVEL - 0.3:
			cut = i + 1
			break
	pts = pts.slice(0, cut)
	h_nat = h_nat.slice(0, cut)
	var n := pts.size()

	# 4. Superficie: sigue al terreno suavizado, siempre baja, y nunca queda sobre el cauce.
	var smooth := PackedFloat32Array()
	smooth.resize(n)
	for i in n:
		var acc := 0.0
		var cnt := 0
		for j in range(maxi(0, i - 12), mini(n, i + 13)):
			acc += h_nat[j]
			cnt += 1
		smooth[i] = acc / cnt
	var surf := PackedFloat32Array()
	surf.resize(n)
	var floor_drop := SLOPE_FLOOR * SAMPLE_SPACING
	for i in n:
		var s: float = smooth[i] - 0.9
		if i == 0:
			if def.has("lake"):
				s = float(_lakes[def["lake"]]["level"])
		else:
			s = minf(s, surf[i - 1] - floor_drop)
		surf[i] = maxf(s, SEA_LEVEL + 0.05)
	# Al final el río se junta con el mar sin escalón: la superficie baja hasta el nivel del mar.
	var tail := mini(12, n - 1)
	for i in range(n - tail, n):
		var f := smoothstep(float(n - 1 - tail), float(n - 1), float(i))
		surf[i] = minf(surf[i], lerpf(surf[i], SEA_LEVEL + 0.05, f))

	# 5. Ancho: crece río abajo, con variaciones.
	var wid := PackedFloat32Array()
	wid.resize(n)
	for i in n:
		var t := float(i) / maxf(1.0, n - 1.0)
		var wob := 1.0 + 0.18 * _noise.get_noise_2d(pts[i].x * 0.02 + 500.0, pts[i].y * 0.02)
		wid[i] = lerpf(float(def["w0"]), float(def["w1"]), t) * wob

	_rivers[id] = {
		"pts": pts, "surf": surf, "wid": wid, "index": index, "name": def["name"],
		"bank": float(def["bank"]), "depth": float(def["depth"]),
	}

	# 6. Grilla de distancias: cada segmento del río se "estampa" en los cuadros cercanos.
	var reach := float(def["w1"]) * 1.4 + float(def["bank"]) + BANK_SLOPE * MAX_EXCESS + 6.0
	var half := WORLD_SIZE / 2.0
	for k in n - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 0.0001)
		var i0 := clampi(int(floor((minf(a.x, b.x) - reach + half) / STEP)), 0, _n - 1)
		var i1 := clampi(int(ceil((maxf(a.x, b.x) + reach + half) / STEP)), 0, _n - 1)
		var j0 := clampi(int(floor((minf(a.y, b.y) - reach + half) / STEP)), 0, _n - 1)
		var j1 := clampi(int(ceil((maxf(a.y, b.y) + reach + half) / STEP)), 0, _n - 1)
		for j in range(j0, j1 + 1):
			var pz := -half + j * STEP
			for i in range(i0, i1 + 1):
				var px := -half + i * STEP
				var t := clampf((Vector2(px, pz) - a).dot(ab) / len2, 0.0, 1.0)
				var d := Vector2(px, pz).distance_to(a + ab * t)
				var idx := j * _n + i
				if d < _dist[idx]:
					_dist[idx] = d
					_surf[idx] = lerpf(surf[k], surf[k + 1], t)
					_wid[idx] = lerpf(wid[k], wid[k + 1], t)
					_ridx[idx] = index


static func river_ids() -> Array:
	return _river_list


## {pts, surf, wid, index, name, bank, depth} del río, o {} si no existe.
static func river(id: String) -> Dictionary:
	return _rivers.get(id, {})


# ------------------------------------------------------------- consultas

## Interpola la grilla en (x, z). Deja el resultado en _q_d (distancia al eje del río más cercano),
## _q_s (superficie), _q_w (medio ancho) y _q_i (qué río). _q_d = NO_RIVER si no hay ninguno cerca.
static func _query(x: float, z: float) -> void:
	_q_d = NO_RIVER
	_q_i = -1
	if _n == 0:
		return
	var half := WORLD_SIZE / 2.0
	var fx := clampf((x + half) / STEP, 0.0, float(_n - 1) - 0.0001)
	var fz := clampf((z + half) / STEP, 0.0, float(_n - 1) - 0.0001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var i00 := j * _n + i
	var d00 := _dist[i00]
	var d10 := _dist[i00 + 1]
	var d01 := _dist[i00 + _n]
	var d11 := _dist[i00 + _n + 1]
	if minf(minf(d00, d10), minf(d01, d11)) >= NO_RIVER:
		return
	var w00 := (1.0 - u) * (1.0 - v)
	var w10 := u * (1.0 - v)
	var w01 := (1.0 - u) * v
	var w11 := u * v
	# Si algún vértice no tiene río cerca, no se interpola: el río no llega hasta ahí.
	if maxf(maxf(d00, d10), maxf(d01, d11)) >= NO_RIVER:
		return
	_q_d = d00 * w00 + d10 * w10 + d01 * w01 + d11 * w11
	_q_s = _surf[i00] * w00 + _surf[i00 + 1] * w10 + _surf[i00 + _n] * w01 + _surf[i00 + _n + 1] * w11
	_q_w = _wid[i00] * w00 + _wid[i00 + 1] * w10 + _wid[i00 + _n] * w01 + _wid[i00 + _n + 1] * w11
	_q_i = _ridx[i00 if w00 + w01 >= w10 + w11 and w00 + w10 >= w01 + w11 else i00 + _n + 1]
	if _q_i < 0:
		_q_i = maxi(maxi(_ridx[i00], _ridx[i00 + 1]), maxi(_ridx[i00 + _n], _ridx[i00 + _n + 1]))


## Terreno con los cauces de los ríos y las cubetas de los lagos. h es la altura natural en (x, z).
static func carve(x: float, z: float, h: float) -> float:
	if not _built:
		return h
	var out := h
	var touched := false

	_query(x, z)
	if _q_i >= 0:
		var rv: Dictionary = _rivers[_river_list[_q_i]]
		var w := _q_w
		var s := _q_s
		var rh := h
		if _q_d <= w:
			var q := _q_d / w
			rh = s - float(rv["depth"]) * (1.0 - q * q)
			out = rh
			touched = true
		else:
			var excess := clampf(absf(h - s), 0.0, MAX_EXCESS)
			var beff := float(rv["bank"]) + BANK_SLOPE * excess
			if _q_d < w + beff:
				rh = lerpf(s + 0.1, h, smoothstep(w, w + beff, _q_d))
				out = rh
				touched = true

	for l in _lake_list:
		var c: Vector2 = l["c"]
		var rmax := maxf(float(l["r"].x), float(l["r"].y)) * 1.25 + 60.0
		if absf(x - c.x) > rmax or absf(z - c.y) > rmax:
			continue
		var d := _lake_d(l, x, z)
		var level: float = l["level"]
		var lh := h
		if d <= 1.0:
			lh = level - float(l["depth"]) * (1.0 - d * d)
		else:
			var excess := clampf(absf(h - level), 0.0, MAX_EXCESS)
			var beff := 9.0 + BANK_SLOPE * excess
			var out_m := (d - 1.0) * float(l["rmin"])
			if out_m >= beff:
				continue
			lh = lerpf(level + 0.05, h, smoothstep(0.0, beff, out_m))
		out = lh if not touched else minf(out, lh)
		touched = true
	for m in _moat_list:
		var mc: Vector2 = m["c"]
		var dr := absf(Vector2(x, z).distance_to(mc) - float(m["r"]))
		var mw: float = m["w"]
		var ml: float = m["level"]
		var mh := h
		if dr <= mw:
			var q := dr / mw
			mh = ml - float(m["depth"]) * (1.0 - q * q)
		else:
			var excess := clampf(absf(h - ml), 0.0, MAX_EXCESS)
			var beff := float(m["bank"]) + BANK_SLOPE * excess
			if dr >= mw + beff:
				continue
			mh = lerpf(ml + 0.1, h, smoothstep(mw, mw + beff, dr))
		out = mh if not touched else minf(out, mh)
		touched = true
	return out


## Distancia en metros a la orilla del agua más cercana: negativa si (x, z) está dentro del agua.
## Vale NO_RIVER (muy grande) lejos de toda agua.
static func water_distance(x: float, z: float) -> float:
	if not _built:
		return NO_RIVER
	var best := NO_RIVER
	_query(x, z)
	if _q_i >= 0:
		best = _q_d - _q_w
	for l in _lake_list:
		var c: Vector2 = l["c"]
		var rmax := maxf(float(l["r"].x), float(l["r"].y)) * 1.25 + 60.0
		if absf(x - c.x) > rmax or absf(z - c.y) > rmax:
			continue
		best = minf(best, (_lake_d(l, x, z) - 1.0) * float(l["rmin"]))
	for m in _moat_list:
		var mc: Vector2 = m["c"]
		best = minf(best, absf(Vector2(x, z).distance_to(mc) - float(m["r"])) - float(m["w"]))
	return best


static func is_water(x: float, z: float) -> bool:
	return water_distance(x, z) < 0.0


## Altura de la superficie del agua en (x, z), o -1e9 si ahí no hay agua.
static func surface_at(x: float, z: float) -> float:
	if not _built:
		return -1e9
	_query(x, z)
	if _q_i >= 0 and _q_d < _q_w:
		return _q_s
	for l in _lake_list:
		var c: Vector2 = l["c"]
		var rmax := maxf(float(l["r"].x), float(l["r"].y)) * 1.25 + 60.0
		if absf(x - c.x) > rmax or absf(z - c.y) > rmax:
			continue
		if _lake_d(l, x, z) < 1.0:
			return l["level"]
	for m in _moat_list:
		var mc: Vector2 = m["c"]
		if absf(Vector2(x, z).distance_to(mc) - float(m["r"])) < float(m["w"]):
			return m["level"]
	return -1e9


# --------------------------------------------------------------- puentes

static func _place_bridges() -> void:
	_bridges.clear()
	for def in BRIDGES:
		if def.has("moat"):
			var m: Dictionary = _moats[def["moat"]]
			var a := deg_to_rad(float(def["angle"]))
			var radial := Vector2(cos(a), sin(a))
			var mc: Vector2 = m["c"]
			_bridges.append({
				"name": def["name"], "kind": def["kind"], "moat": def["moat"], "river": "",
				"pos": mc + radial * float(m["r"]), "dir": -radial,   # de afuera hacia el centro
				"half_width": float(m["w"]), "surface": float(m["level"]), "depth": float(m["depth"]),
				"deck_w": float(def.get("deck_w", 0.0)),
			})
			continue
		var rv: Dictionary = _rivers.get(def["river"], {})
		if rv.is_empty():
			continue
		var pts: PackedVector2Array = rv["pts"]
		var near: Vector2 = def["near"]
		var best := 1
		var best_d := 1e18
		for i in range(1, pts.size() - 1):
			var d := pts[i].distance_squared_to(near)
			if d < best_d:
				best_d = d
				best = i
		var tg := (pts[best + 1] - pts[best - 1]).normalized()
		var wid: PackedFloat32Array = rv["wid"]
		var surf: PackedFloat32Array = rv["surf"]
		_bridges.append({
			"name": def["name"], "kind": def["kind"], "river": def["river"],
			"pos": pts[best], "dir": Vector2(-tg.y, tg.x),   # eje del puente: de orilla a orilla
			"half_width": wid[best], "surface": surf[best],
			"depth": float(rv["depth"]),
		})


## Un diccionario por puente: name, kind, river, pos (Vector2), dir (Vector2 unitario de orilla a orilla),
## half_width (medio ancho del río), surface (altura del agua) y depth (profundidad del cauce).
static func bridges() -> Array:
	return _bridges


## true si (x, z) está sobre un puente o en sus rampas de acceso (más "margin" metros).
static func near_bridge(x: float, z: float, margin: float = 0.0) -> bool:
	var p := Vector2(x, z)
	for b in _bridges:
		var pos: Vector2 = b["pos"]
		if p.distance_to(pos) < float(b["half_width"]) + 15.0 + margin:
			return true
	return false
