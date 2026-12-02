extends Node
## Modo construcción con el PLANO: muestra la pieza fantasma (verde = se puede, rojo = no, con el motivo) pegada
## a la grilla, deja elegir la pieza con un menú circular (clic derecho mantenido, como en Rust) y la coloca de paja.
## Dos pisos: el cimiento es el piso de abajo; el entrepiso (sobre paredes) es el piso de arriba, y arriba también
## van paredes, ventanas, puertas y techo. La escalera va sobre un solo cimiento y sube al entrepiso de esa misma casilla (que se abre para dejarla pasar).
## Reglas: nada en el agua; las paredes piden cimiento al lado; las de arriba piden un entrepiso al lado o una pared
## abajo (pared sobre pared: apuntando a una pared de abajo, la nueva va encima); el entrepiso y el techo piden una
## pared que los sostenga. Si se destruye lo que sostenía a otra pieza, esa pieza se derrumba.
## Mejorar de nivel (paja, madera, piedra, metal) es cosa del martillo.
##
## Claves de las piezas (para saber qué ocupa cada lugar):
##   f:cx:cz cimiento · d:cx:cz entrepiso · s:cx:cz escalera · r:cx:cz techo de abajo · r1:cx:cz techo de arriba
##   e:x|z:a:b borde de abajo · e1:x|z:a:b borde de arriba

const Catalog := preload("res://scripts/build_catalog.gd")
const PieceScript := preload("res://scripts/piece.gd")
const SettlementsScript := preload("res://scripts/settlements.gd")
const WorldMapScript := preload("res://scripts/world_map.gd")
const WheelScript := preload("res://scripts/build_wheel.gd")

signal info_changed(text: String)
signal notice(text: String)      # avisos tipo "Te faltan: 3 Palo"

const CELL := Catalog.CELL
const BUILD_REACH := 9.0
const MAX_SLOPE := 1.1      # desnivel máximo (m) bajo un cimiento
const MAX_GAP := 1.3        # cuánto puede quedar en el aire el cimiento sobre el punto más bajo del suelo
const MAX_BURY := 0.9       # cuánto puede quedar enterrado
const WATER_MARGIN := 1.5   # metros de orilla que también cuentan como agua
const SEA_MARGIN := 1.0     # altura sobre el nivel del mar que todavía cuenta como playa mojada
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var player
var world                     # el nodo principal: tiene height_at(x, z)
var root: Node3D              # acá cuelgan las piezas
var active := false
var piece_index := 0
var rotation_steps := 0
var wheel_open := false
var pieces: Dictionary = {}   # key -> Piece (cimientos, bordes y techos)

var wheel                     # el menú circular
var _ghost: Node3D
var _ghost_id := ""
var _ghost_mat_ok: StandardMaterial3D
var _ghost_mat_bad: StandardMaterial3D
var _current := {"valid": false, "reason": ""}
var _last_info := ""
var _collapse_pending := false


func setup(p, w, container: Node3D) -> void:
	player = p
	world = w
	root = container
	_ghost_mat_ok = _make_ghost_mat(Color(0.3, 1.0, 0.4, 0.45))
	_ghost_mat_bad = _make_ghost_mat(Color(1.0, 0.25, 0.2, 0.45))
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	wheel = WheelScript.new()
	layer.add_child(wheel)


func _make_ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func current_id() -> String:
	return Catalog.ORDER[piece_index]


func select(id: String) -> void:
	var i := Catalog.ORDER.find(id)
	if i >= 0:
		piece_index = i
		_last_info = ""


func set_active(on: bool) -> void:
	if not on and wheel_open:
		close_wheel(false)
	active = on
	if not on and _ghost:
		_ghost.queue_free()
		_ghost = null
		_ghost_id = ""
	_last_info = ""
	if not on:
		info_changed.emit("")


func rotate_piece() -> void:
	rotation_steps = (rotation_steps + 1) % 4


# ------------------------------------------------------------ menú circular

func _can_afford(id: String) -> bool:
	var c := Catalog.cost(id, 0)
	for item in c:
		if player.inventory.get_count(item) < int(c[item]):
			return false
	return true


func wheel_items() -> Array:
	var list: Array = []
	for id in Catalog.ORDER:
		list.append({"id": id, "name": Catalog.PIECES[id]["short"], "full": Catalog.PIECES[id]["name"],
			"cost": Catalog.cost_text(Catalog.cost(id, 0)), "afford": _can_afford(id), "needs": Catalog.PIECES[id]["needs"]})
	return list


func open_wheel() -> void:
	if not active or wheel_open:
		return
	wheel_open = true
	wheel.open(wheel_items(), piece_index)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp := get_viewport()
	vp.warp_mouse(vp.get_visible_rect().size * 0.5)


## Cierra el menú. Con apply = true queda elegida la pieza que señalaba el mouse.
func close_wheel(apply: bool) -> void:
	if not wheel_open:
		return
	wheel_open = false
	var picked: int = wheel.close()
	if apply and picked >= 0:
		piece_index = picked
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_last_info = ""


func _process(_delta: float) -> void:
	if not active or player == null:
		return
	_current = compute()
	_update_ghost()
	var text := _info_text()
	if text != _last_info:
		_last_info = text
		info_changed.emit(text)


func _info_text() -> String:
	var id := current_id()
	var how := "de paja; mejorala con el martillo" if Catalog.is_tiered(id) else "al instante"
	var text := "%s  ·  cuesta %s  (%s)" % [Catalog.PIECES[id]["name"], Catalog.cost_text(Catalog.cost(id, 0)), how]
	if not bool(_current.get("valid", false)):
		text += "\nNO SE PUEDE: " + String(_current.get("reason", ""))
	text += "\nClic izquierdo: colocar  ·  Clic derecho (mantener): elegir pieza  ·  R: girar"
	return text


# --------------------------------------------------------------- colocar

## Coloca la pieza donde está el fantasma, pagándola con la mochila. Devuelve true si lo logró.
func try_place() -> bool:
	if not active:
		return false
	_current = compute()
	if not _current["valid"]:
		notice.emit(String(_current.get("reason", "")))
		return false
	var id := current_id()
	var c := Catalog.cost(id, 0)
	var lacking := PackedStringArray()
	for item in c:
		var have: int = player.inventory.get_count(item)
		if have < int(c[item]):
			lacking.append("%d %s" % [int(c[item]) - have, item])
	if not lacking.is_empty():
		notice.emit("Te faltan: " + ", ".join(lacking))
		return false
	for item in c:
		player.inventory.remove(item, int(c[item]))
	place_at(id, _current["xf"], _current["key"], 0)
	return true


## Pone una pieza ya hecha (lo usan try_place y las pruebas).
func place_at(id: String, xf: Transform3D, key: String, tier: int = 0) -> Node3D:
	var cell := _parse_cell(key)
	var variant := ""
	if id == "deck" and not cell.is_empty() and _stairs_at(cell[0], cell[1]) != null:
		variant = "hole"   # el entrepiso sobre una escalera nace con el hueco
	var piece := PieceScript.new()
	piece.name = "Piece_" + id
	piece.key = key
	root.add_child(piece)
	piece.global_transform = xf
	piece.setup(id, tier, variant)
	if key != "":
		pieces[key] = piece
	piece.destroyed.connect(_on_piece_destroyed)
	if id == "stairs" and not cell.is_empty():
		var deck = _deck_at(cell[0], cell[1])
		if deck != null:
			# Había un entrepiso entero: se abre el hueco y se gira igual que la escalera.
			deck.global_transform = Transform3D(xf.basis, deck.global_position)
			deck.set_variant("hole")
	return piece


func _on_piece_destroyed(piece) -> void:
	if piece.key != "" and pieces.get(piece.key) == piece:
		pieces.erase(piece.key)
	if piece.id == "stairs":
		var cell := _parse_cell(piece.key)
		if not cell.is_empty():
			var deck = _deck_at(cell[0], cell[1])
			if deck != null:
				deck.set_variant("")   # sin escalera, el entrepiso se cierra
	if not _collapse_pending:
		_collapse_pending = true
		_collapse_unsupported.call_deferred()


## [cx, cz] de una clave de casilla ("f:3:4", "d:3:4", "s:3:4", "r:3:4", "r1:3:4"); vacío si no lo es.
func _parse_cell(key: String) -> Array:
	var parts := key.split(":")
	if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return []
	return [int(parts[1]), int(parts[2])]


# ---------------------------------------------------------------- soporte

func _piece(key: String):
	var p = pieces.get(key)
	return p if is_instance_valid(p) else null


func _floor_at(cx: int, cz: int):
	return _piece("f:%d:%d" % [cx, cz])


func _deck_at(cx: int, cz: int):
	return _piece("d:%d:%d" % [cx, cz])


func _stairs_at(cx: int, cz: int):
	return _piece("s:%d:%d" % [cx, cz])


func _roof_at(cx: int, cz: int, level: int = 0):
	return _piece(("r:%d:%d" if level == 0 else "r1:%d:%d") % [cx, cz])


## El piso de ese nivel en la casilla: cimiento (0) o entrepiso (1).
func _base_at(cx: int, cz: int, level: int):
	return _floor_at(cx, cz) if level == 0 else _deck_at(cx, cz)


## Cuántas paredes, ventanas o puertas de ese nivel rodean la casilla. La empalizada no sostiene nada.
func _cell_walls(cx: int, cz: int, level: int) -> int:
	var pre := "e" if level == 0 else "e1"
	var n := 0
	for key in ["%s:x:%d:%d" % [pre, cx, cz], "%s:x:%d:%d" % [pre, cx + 1, cz], "%s:z:%d:%d" % [pre, cx, cz], "%s:z:%d:%d" % [pre, cx, cz + 1]]:
		var p = _piece(key)
		if p != null and p.id != "palisade":
			n += 1
	return n


## Lo que sostiene a un entrepiso o techo de ese nivel en la casilla: el cimiento (abajo) o el entrepiso (arriba);
## arriba, sin entrepiso, alcanza con el cimiento de abajo (paredes apiladas hasta el techo).
func _slab_base(cx: int, cz: int, level: int):
	if level == 1:
		var d = _deck_at(cx, cz)
		if d != null:
			return d
	return _floor_at(cx, cz)


## Un entrepiso o techo se sostiene si su casilla (o la de una pieza vecina conectada del mismo tipo) tiene piso
## y una pared de ese nivel. prefix: "d" entrepiso, "r" techo de abajo, "r1" techo de arriba.
func _slab_supported(prefix: String, level: int, cx: int, cz: int) -> bool:
	var start := Vector2i(cx, cz)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		if _slab_base(cur.x, cur.y, level) != null and _cell_walls(cur.x, cur.y, level) > 0:
			return true
		for d in DIRS:
			var n := cur + d
			if seen.has(n):
				continue
			seen[n] = true
			if _piece("%s:%d:%d" % [prefix, n.x, n.y]) != null and _slab_base(n.x, n.y, level) != null:
				queue.append(n)
	return false


## Casillas a los dos lados de un borde, según su clave "e:x:ix:cz", "e:z:cx:iz" (abajo) o "e1:..." (arriba).
## Vacío si la clave no es de la grilla.
func _edge_sides(key: String) -> Array:
	var parts := key.split(":")
	if parts.size() != 4 or (parts[0] != "e" and parts[0] != "e1") or not parts[2].is_valid_int() or not parts[3].is_valid_int():
		return []
	var a := int(parts[2])
	var b := int(parts[3])
	if parts[1] == "x":
		return [Vector2i(a - 1, b), Vector2i(a, b)]
	return [Vector2i(a, b - 1), Vector2i(a, b)]


func _is_supported(p) -> bool:
	var key := String(p.key)
	var parts := key.split(":")
	match p.id:
		"wall", "door", "window":
			var sides := _edge_sides(key)
			if sides.is_empty():
				return true
			var level := 0 if parts[0] == "e" else 1
			for s in sides:
				if _base_at(s.x, s.y, level) != null:
					return true
			if level == 1:
				# Pared sobre pared: se sostiene de la de abajo, aunque no haya entrepiso.
				var below = _piece("e:" + ":".join(parts.slice(1)))
				return below != null and below.id != "palisade"
			return false
		"deck", "roof", "stairs":
			if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int():
				return true
			var cx := int(parts[1])
			var cz := int(parts[2])
			match parts[0]:
				"d":
					return _floor_at(cx, cz) != null and _slab_supported("d", 0, cx, cz)
				"r":
					return _floor_at(cx, cz) != null and _slab_supported("r", 0, cx, cz)
				"r1":
					return _floor_at(cx, cz) != null and _slab_supported("r1", 1, cx, cz)
				"s":
					return _floor_at(cx, cz) != null
	return true


## Derrumba (y suelta la mitad de los materiales) lo que se quedó sin nada que lo sostenga.
func _collapse_unsupported() -> void:
	_collapse_pending = false
	var fallen := 0
	for round in 12:
		var fall: Array = []
		for key in pieces.keys():
			var p = pieces[key]
			if is_instance_valid(p) and not _is_supported(p):
				fall.append(p)
		if fall.is_empty():
			break
		for p in fall:
			fallen += 1
			p.collapse()
	if fallen > 0:
		notice.emit("¡Se derrumbó lo que quedó sin soporte!")


# ------------------------------------------------------------- cálculo

func _ground(x: float, z: float) -> float:
	return world.height_at(x, z)


func _cell_of(v: float) -> int:
	return int(floorf(v / CELL))


func _cell_center(cx: int, cz: int) -> Vector3:
	return Vector3((cx + 0.5) * CELL, 0.0, (cz + 0.5) * CELL)


## true si ahí hay agua: río, lago, foso, orilla cercana, puente o mar (y su playa mojada).
func _wet(x: float, z: float) -> bool:
	if WorldMapScript.blocked_by_water(x, z) or WorldMapScript.water_distance(x, z) < WATER_MARGIN:
		return true
	return _ground(x, z) < WorldMapScript.SEA_LEVEL + SEA_MARGIN


func _cell_wet(c: Vector3) -> bool:
	for dx in [-1.5, 0.0, 1.5]:
		for dz in [-1.5, 0.0, 1.5]:
			if _wet(c.x + dx, c.z + dz):
				return true
	return false


func _corner_heights(c: Vector3) -> Vector2:
	var lo := 1e9
	var hi := -1e9
	for dx in [-1.5, 0.0, 1.5]:
		for dz in [-1.5, 0.0, 1.5]:
			var h := _ground(c.x + dx, c.z + dz)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)


func _fail(xf: Transform3D, reason: String) -> Dictionary:
	return {"valid": false, "aim": true, "xf": xf, "key": "", "reason": reason}


func _ok(xf: Transform3D, key: String) -> Dictionary:
	return {"valid": true, "aim": true, "xf": xf, "key": key, "reason": ""}


## Mira hacia donde apunta el jugador y calcula dónde iría la pieza.
## Devuelve {"valid", "xf", "key", "reason", "aim"}.
func compute() -> Dictionary:
	var cam: Camera3D = player.camera
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * BUILD_REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {"valid": false, "aim": false, "xf": Transform3D(Basis.IDENTITY, to), "key": "",
			"reason": "Apuntá a un lugar al alcance"}
	var aim: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var id := current_id()
	# Apuntar a la escalera no cuenta como apuntar "arriba": la rampa sube hasta el piso de arriba.
	var on_stairs := false
	var body = hit.get("collider")
	if body != null and body.has_meta("piece") and body.get_meta("piece").id == "stairs":
		on_stairs = true
	match Catalog.PIECES[id]["snap"]:
		"cell":
			return _compute_cell(id, aim, normal)
		"edge":
			return _compute_edge(id, aim, on_stairs)
		_:
			return _compute_free(id, aim)


func _compute_cell(id: String, aim: Vector3, normal: Vector3) -> Dictionary:
	var p := aim
	if absf(normal.y) < 0.5:
		p += normal * 0.3   # apuntando al costado de algo: la casilla de al lado
	var cx := _cell_of(p.x)
	var cz := _cell_of(p.z)
	var c := _cell_center(cx, cz)
	if id == "floor" and _floor_at(cx, cz) != null:
		# Apuntando a un cimiento ya hecho: seguí por la casilla vecina más cercana a la mira.
		var d := Vector2(p.x - c.x, p.z - c.z)
		if absf(d.x) > absf(d.y):
			cx += 1 if d.x > 0.0 else -1
		else:
			cz += 1 if d.y > 0.0 else -1
		c = _cell_center(cx, cz)
	match id:
		"floor":
			return _check_floor(cx, cz, c, _surface_y(cx, cz, c))
		"deck":
			return _check_deck(cx, cz, c)
		"stairs":
			return _check_stairs(cx, cz, c)
	return _check_roof(cx, cz, c)


func _check_floor(cx: int, cz: int, c: Vector3, y: float) -> Dictionary:
	var xf := Transform3D(Basis.IDENTITY, Vector3(c.x, y, c.z))
	if _floor_at(cx, cz) != null:
		return _fail(xf, "Ya hay un cimiento acá")
	if _in_settlement(c):
		return _fail(xf, "Muy cerca de la aldea")
	if _cell_wet(c):
		return _fail(xf, "No se puede construir en el agua")
	var hs := _corner_heights(c)
	if hs.y - hs.x > MAX_SLOPE:
		return _fail(xf, "El terreno es muy empinado")
	if y - hs.x > MAX_GAP:
		return _fail(xf, "No hay suelo firme debajo")
	if hs.y - y > MAX_BURY:
		return _fail(xf, "El terreno es muy alto para el cimiento vecino")
	if not _free_space(Vector3(c.x, y + 1.2, c.z), Vector3(2.5, 1.4, 2.5)):
		return _fail(xf, "Hay algo en el medio")
	return _ok(xf, "f:%d:%d" % [cx, cz])


## Entrepiso: el piso de arriba, sobre un cimiento que ya tenga paredes. Si la casilla tiene escalera, el entrepiso
## se abre solo para dejarla pasar.
func _check_deck(cx: int, cz: int, c: Vector3) -> Dictionary:
	var f = _floor_at(cx, cz)
	var y: float = (f.global_position.y if f != null else _corner_heights(c).y) + Catalog.WALL_H
	var basis := Basis.IDENTITY
	var st = _stairs_at(cx, cz)
	if st != null:
		basis = st.global_transform.basis
	var xf := Transform3D(basis, Vector3(c.x, y, c.z))
	if _deck_at(cx, cz) != null:
		return _fail(xf, "Ya hay un entrepiso acá")
	if f == null:
		return _fail(xf, "Necesita un cimiento debajo")
	if _roof_at(cx, cz) != null:
		return _fail(xf, "Ahí ya hay un techo")
	if not _slab_supported("d", 0, cx, cz):
		return _fail(xf, "Necesita una pared que lo sostenga")
	return _ok(xf, "d:%d:%d" % [cx, cz])


## Escalera: va sobre UN cimiento, pegada a un costado de la casilla (R la gira). Sube hasta el piso de arriba de
## esa misma casilla: el entrepiso que se ponga encima se abre solo y deja un descanso al ras al final.
func _check_stairs(cx: int, cz: int, c: Vector3) -> Dictionary:
	var f = _floor_at(cx, cz)
	var y: float = f.global_position.y if f != null else _corner_heights(c).y
	var xf := Transform3D(Basis(Vector3.UP, rotation_steps * PI / 2.0), Vector3(c.x, y, c.z))
	if _stairs_at(cx, cz) != null:
		return _fail(xf, "Ya hay una escalera acá")
	if f == null:
		return _fail(xf, "Necesita un cimiento debajo")
	if _roof_at(cx, cz) != null:
		return _fail(xf, "Ahí ya hay un techo")
	return _ok(xf, "s:%d:%d" % [cx, cz])


## Techo: del piso de abajo si la casilla no tiene entrepiso ni paredes de arriba, y del de arriba si las tiene.
func _check_roof(cx: int, cz: int, c: Vector3) -> Dictionary:
	var level := 1 if (_deck_at(cx, cz) != null or _cell_walls(cx, cz, 1) > 0) else 0
	var f = _floor_at(cx, cz)
	var y: float = (f.global_position.y if f != null else _corner_heights(c).y) + Catalog.WALL_H * (level + 1)
	var xf := Transform3D(Basis(Vector3.UP, rotation_steps * PI / 2.0), Vector3(c.x, y, c.z))
	if _roof_at(cx, cz, level) != null:
		return _fail(xf, "Ya hay un techo acá")
	if f == null:
		return _fail(xf, "Necesita un cimiento debajo")
	if level == 0 and _stairs_at(cx, cz) != null:
		return _fail(xf, "Ahí hay una escalera: poné primero el entrepiso")
	var prefix := "r" if level == 0 else "r1"
	if not _slab_supported(prefix, level, cx, cz):
		return _fail(xf, "Necesita una pared que lo sostenga")
	return _ok(xf, "%s:%d:%d" % [prefix, cx, cz])


## Altura del cimiento de esa casilla: la del cimiento hecho, la del vecino, o la del terreno más alto debajo.
func _surface_y(cx: int, cz: int, c: Vector3) -> float:
	var f = _floor_at(cx, cz)
	if f != null:
		return f.global_position.y
	for n in DIRS:
		var nf = _floor_at(cx + n.x, cz + n.y)
		if nf != null:
			return nf.global_position.y
	return _corner_heights(c).y + 0.05


## on_stairs: la mira cae sobre la escalera, así que la altura de la mira no dice nada sobre el nivel.
func _compute_edge(id: String, aim: Vector3, on_stairs: bool = false) -> Dictionary:
	var ix := roundi(aim.x / CELL)
	var iz := roundi(aim.z / CELL)
	var dx := absf(aim.x - ix * CELL)
	var dz := absf(aim.z - iz * CELL)
	var center: Vector3
	var yaw: float
	var tail: String
	if dx < dz:
		# El muro corre a lo largo de Z, sobre la línea x = ix * 3.
		var cz := _cell_of(aim.z)
		center = Vector3(ix * CELL, 0.0, (cz + 0.5) * CELL)
		yaw = PI / 2.0
		tail = "x:%d:%d" % [ix, cz]
	else:
		var cx := _cell_of(aim.x)
		center = Vector3((cx + 0.5) * CELL, 0.0, iz * CELL)
		yaw = 0.0
		tail = "z:%d:%d" % [cx, iz]
	var base := -1e9
	var has_floor := false
	for s in _edge_sides("e:" + tail):
		var f = _floor_at(s.x, s.y)
		if f != null:
			has_floor = true
			base = maxf(base, f.global_position.y)
	# Apuntando a una pared de abajo, la nueva va encima (pared sobre pared). Si no hay nada abajo, apuntando a la
	# altura del piso de arriba la pieza va arriba (sobre el entrepiso).
	var below = _piece("e:" + tail)
	var level := 0
	if has_floor and id != "palisade":
		if below != null and below.id != "palisade" and _piece("e1:" + tail) == null:
			level = 1
		elif not on_stairs and aim.y >= base + Catalog.WALL_H - 0.15:
			level = 1
	var key := ("e:" if level == 0 else "e1:") + tail
	var along := Vector3(cos(yaw), 0.0, -sin(yaw)) * 1.5
	if level == 1:
		base += Catalog.WALL_H
	elif not has_floor:
		base = maxf(_ground(center.x, center.z), maxf(_ground(center.x + along.x, center.z + along.z),
			_ground(center.x - along.x, center.z - along.z)))
		if id == "palisade":
			base -= 0.15
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(center.x, base, center.z))
	if _piece(key) != null:
		return _fail(xf, "Ya hay una pieza en ese borde")
	if id != "palisade" and not has_floor:
		return _fail(xf, "Necesita un cimiento al lado")
	if level == 1:
		var has_deck := false
		var roof_below := false
		for s in _edge_sides(key):
			if _deck_at(s.x, s.y) != null:
				has_deck = true
			if _roof_at(s.x, s.y, 0) != null:
				roof_below = true
		var wall_below: bool = below != null and below.id != "palisade"
		if not has_deck and not wall_below:
			return _fail(xf, "Arriba necesita un entrepiso al lado o una pared abajo")
		if not has_deck and roof_below:
			return _fail(xf, "Abajo hay un techo")
	if _in_settlement(center):
		return _fail(xf, "Muy cerca de la aldea")
	if not has_floor:
		# La empalizada va sobre el suelo: que no esté en el agua ni sobre un desnivel enorme.
		for k in [-1.0, 0.0, 1.0]:
			if _wet(center.x + along.x * k, center.z + along.z * k):
				return _fail(xf, "No se puede construir en el agua")
		var h0 := _ground(center.x - along.x, center.z - along.z)
		var h1 := _ground(center.x + along.x, center.z + along.z)
		if absf(h0 - h1) > MAX_SLOPE:
			return _fail(xf, "El terreno es muy empinado")
	if not _free_space((xf * Vector3(0.0, 1.5, 0.0)), Vector3(2.7, 1.5, 0.22), yaw):
		return _fail(xf, "Hay algo en el medio")
	return _ok(xf, key)


func _compute_free(id: String, aim: Vector3) -> Dictionary:
	var yaw: float = player.rotation.y + PI + rotation_steps * PI / 2.0
	yaw = roundf(yaw / (PI / 12.0)) * (PI / 12.0)
	var xf := Transform3D(Basis(Vector3.UP, yaw), aim)
	for off in [Vector2.ZERO, Vector2(0.7, 0.0), Vector2(-0.7, 0.0), Vector2(0.0, 0.7), Vector2(0.0, -0.7)]:
		if _wet(aim.x + off.x, aim.z + off.y):
			return _fail(xf, "No se puede construir en el agua")
	if _in_settlement(aim):
		return _fail(xf, "Muy cerca de la aldea")
	if not _free_space(aim + Vector3(0.0, 0.8, 0.0), Vector3(1.2, 1.0, 1.2)):
		return _fail(xf, "Hay algo en el medio")
	return _ok(xf, "")


func _in_settlement(p: Vector3) -> bool:
	return SettlementsScript.near_structure(p.x, p.z, 1.0)


## Nada del mundo (árboles, rocas, casas) ocupa esa caja.
func _free_space(center: Vector3, size: Vector3, yaw: float = 0.0) -> bool:
	var shape := BoxShape3D.new()
	shape.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	# Las otras piezas no estorban (las paredes se encuentran en las esquinas).
	for r in player.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c = r["collider"]
		if c != null and not c.has_meta("piece"):
			return false
	return true


# --------------------------------------------------------------- fantasma

func _update_ghost() -> void:
	var id := current_id()
	if _ghost == null or _ghost_id != id:
		if _ghost:
			_ghost.queue_free()
		_ghost = Catalog.make_preview(id)
		_ghost_id = id
		root.add_child(_ghost)
	_ghost.visible = bool(_current.get("aim", true)) and not wheel_open
	_ghost.global_transform = _current["xf"]
	var mat := _ghost_mat_ok if _current["valid"] else _ghost_mat_bad
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
