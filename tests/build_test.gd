extends SceneTree
## Prueba la construcción estilo Rust: plano (coloca de paja, 100 de vida) -> martillo (mejora) -> destruir,
## más las reglas: nada en el agua, pared sobre cimiento, techo sobre cimiento con pared, derrumbe sin soporte.
##   godot --headless --path . -s res://tests/build_test.gd

var _fails := 0


## Sube una escalera en L caminando (entra desde el interior de la casilla, con las 4 paredes puestas) y pasa al piso
## de arriba. `by` es la altura del piso desde el que sube. Devuelve lo que midió.
func _climb_stairs(player, ac: Vector3, by: float, C) -> Dictionary:
	var res := {"entered": false, "landing": false}
	var strip_z: float = ac.z + C.STAIR_Z
	player.global_position = Vector3(ac.x - 0.9, by + 0.1, ac.z + 0.3)
	player.rotation = Vector3.ZERO                  # mira hacia -Z: de frente al costado de la escalera
	player.velocity = Vector3.ZERO
	await physics_frame
	await physics_frame
	Input.action_press("move_forward")
	for i in 120:
		await physics_frame
		if player.global_position.z < strip_z + 0.3 and player.global_position.y > by + 0.25:
			res["entered"] = true
			break
	Input.action_release("move_forward")
	res["entered_pos"] = player.global_position
	player.rotation = Vector3(0.0, -PI / 2.0, 0.0)  # primer tramo: hacia +X hasta el descansillo
	Input.action_press("move_forward")
	for i in 300:
		await physics_frame
		if player.global_position.x > ac.x + 0.75:
			res["landing"] = true
			break
	Input.action_release("move_forward")
	res["landing_pos"] = player.global_position
	player.rotation = Vector3(0.0, PI, 0.0)         # segundo tramo: gira y sube hacia +Z
	Input.action_press("move_forward")
	var top_y := -1e9
	for i in 300:
		await physics_frame
		top_y = maxf(top_y, player.global_position.y)
		if player.global_position.y > by + C.WALL_H - 0.15:
			break
	Input.action_release("move_forward")
	for i in 20:
		await physics_frame
	res["top_y"] = top_y
	player.rotation = Vector3(0.0, PI / 2.0, 0.0)   # del descanso final al resto del entrepiso, hacia -X
	Input.action_press("move_forward")
	for i in 12:
		await physics_frame
	Input.action_release("move_forward")
	for i in 20:
		await physics_frame
	res["final"] = player.global_position
	res["on_floor"] = player.is_on_floor()
	return res


## Saca de la mochila todas las puertas y ventanas (los tests parten sin ninguna).
func _clear_leaves(player) -> void:
	var C = load("res://scripts/build_catalog.gd")
	for kind in ["door", "window"]:
		for t in 4:
			var nm: String = C.leaf_item(kind, t)
			player.inventory.remove(nm, player.inventory.get_count(nm))


func _check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var player = main.get_node("Player")
	# El juego puede arrancar con palos y troncos de prueba: la prueba parte sin esos materiales.
	for mat in ["Palo", "Tronco"]:
		player.inventory.remove(mat, player.inventory.get_count(mat))
	var b = player.builder
	var C = b.Catalog
	var WH: float = C.WALL_H
	_check("el jugador tiene constructor", b != null)
	_check("costos de paja del piso: 8 palos", C.cost("floor", 0) == {"Palo": 8})
	_check("costos del piso: madera, piedra, metal",
		C.cost("floor", 1) == {"Tronco": 7} and C.cost("floor", 2) == {"Piedra": 10} and C.cost("floor", 3) == {"Hierro": 6})

	player.global_position = Vector3(0.0, main.height_at(0.0, 0.0) + 0.5, 0.0)
	player.rotation = Vector3.ZERO
	player.head.rotation.x = -0.6
	player.equip("hammer")
	_check("con el martillo el plano está apagado y no coloca", not b.active and not b.try_place())
	player.equip("plan")
	await physics_frame
	await physics_frame
	_check("con el plano el constructor está activo", b.active)
	b.select("floor")
	_check("el cimiento apuntando al suelo es válido", b.compute()["valid"])

	# Sin palos no se puede colocar
	var notices := []
	b.notice.connect(func(t): notices.append(t))
	_check("sin palos no coloca", not b.try_place())
	_check("avisa qué falta", notices.size() == 1 and "8 Palo" in notices[0], str(notices))
	notices.clear()

	player.inventory.add("Palo", 10)
	_check("con palos coloca el piso", b.try_place())
	_check("se pagaron 8 palos", player.inventory.get_count("Palo") == 2)
	var floor_piece = b.pieces.values()[0]
	_check("nace de paja", floor_piece.tier == 0 and floor_piece.tier_name() == "Paja")
	_check("la paja tiene 100 de vida", floor_piece.hp == 100.0, "hp=%.0f" % floor_piece.hp)
	_check("no se puede poner otro en la misma casilla", not b.try_place())
	var fc: Vector3 = floor_piece.global_position
	var dup: Dictionary = b._check_floor(b._cell_of(fc.x), b._cell_of(fc.z), b._cell_center(b._cell_of(fc.x), b._cell_of(fc.z)), fc.y)
	_check("avisa por qué no (ya hay un cimiento)", not dup["valid"] and "Ya hay" in dup["reason"], dup["reason"])
	notices.clear()
	_check("el plano no muestra nada sobre una pieza", floor_piece.get_prompt("plan") == "")
	_check("el martillo solo ofrece mejorar", floor_piece.get_prompt("hammer").begins_with("Mejorar"), floor_piece.get_prompt("hammer"))

	# Mejoras con el martillo
	_check("sin troncos no mejora", floor_piece.try_upgrade(player) != "" and floor_piece.tier == 0)
	player.inventory.add("Tronco", 7)
	_check("mejora a madera", floor_piece.try_upgrade(player) == "" and floor_piece.tier == 1)
	_check("se pagaron 7 troncos", player.inventory.get_count("Tronco") == 0)
	player.inventory.add("Piedra", 10)
	_check("mejora a piedra", floor_piece.try_upgrade(player) == "" and floor_piece.tier == 2)
	player.inventory.add("Hierro", 6)
	_check("mejora a metal", floor_piece.try_upgrade(player) == "" and floor_piece.tier == 3)
	_check("en metal ya no mejora", floor_piece.try_upgrade(player) != "" and not floor_piece.can_upgrade())
	_check("vida por nivel: madera 250, piedra 600, metal 1000", floor_piece.hp == 1000.0, "hp=%.0f" % floor_piece.hp)
	_check("el martillo dice nivel máximo", "nivel máximo" in floor_piece.get_prompt("hammer"))

	# Aguanta el peso del jugador
	player.global_position = floor_piece.global_position + Vector3(0.0, 1.5, 0.0)
	player.velocity = Vector3.ZERO
	for i in 40:
		await physics_frame
	_check("el jugador se para sobre el piso", player.global_position.y > floor_piece.global_position.y - 0.05)

	# Todos los materiales se dibujan sin error
	var fx: float = floor_piece.global_position.x
	var fy: float = floor_piece.global_position.y
	var fz: float = floor_piece.global_position.z
	var made := 0
	for id in ["wall", "door", "window", "roof", "palisade", "deck", "stairs"]:
		for t in 4:
			var m = C.make_model(id, t)
			if m.get_child_count() > 0 and m.find_children("*", "MeshInstance3D", true, false).size() > 0:
				made += 1
			m.free()
	_check("28 modelos (7 piezas x 4 niveles)", made == 28, str(made))

	# Puertas y ventanas: el marco viene vacío y la hoja es un objeto aparte que se coloca, se abre y se quita
	_check("paredes de 3,2 m y hueco de puerta de 1,4 x 2,5 m", C.WALL_H >= 3.2 and C.DOOR_HALF_W * 2.0 >= 1.4 and C.DOOR_TOP >= 2.5)
	_clear_leaves(player)
	var door = b.place_at("door", Transform3D(Basis.IDENTITY, Vector3(fx, fy, fz + 1.5)), "e:z:test:1", 0)
	_check("el marco de puerta nace vacío (sin hoja)", door.fit_tier == -1 and door._leaf() == null)
	_check("el marco tiene el enganche de la hoja", door._model.get_node_or_null("LeafSlot") != null)
	var msg: String = door.interact(player)
	_check("sin puerta en la mochila avisa que falta", "puerta" in msg and door.fit_tier == -1, msg)
	player.inventory.add("Puerta de paja", 1)
	player.inventory.add("Puerta de madera", 1)
	msg = door.interact(player)
	_check("E coloca la mejor puerta que llevás (madera)", msg == "" and door.fit_tier == 1 and door._leaf() != null)
	_check("la puerta colocada sale de la mochila", player.inventory.get_count("Puerta de madera") == 0 and player.inventory.get_count("Puerta de paja") == 1)
	_check("nace cerrada", not door.door_open)
	msg = door.alt_interact(player)
	_check("cerrada no se puede quitar", "Abrila" in msg and door.fit_tier == 1, msg)
	door.interact(player)
	_check("la puerta se abre", door.door_open)
	door.has_lock = true
	msg = door.alt_interact(player)
	_check("con candado no se puede quitar", "candado" in msg and door.fit_tier == 1, msg)
	door.has_lock = false
	player.inventory.add("Puerta de metal", 1)
	msg = door.alt_interact(player)
	_check("abierta y sin candado se cambia por una mejor (metal)", msg == "" and door.fit_tier == 3, msg)
	_check("la vieja vuelve a la mochila", player.inventory.get_count("Puerta de madera") == 1 and player.inventory.get_count("Puerta de metal") == 0)
	door.interact(player)
	_check("la nueva nace cerrada y se vuelve a abrir", door.door_open)
	_clear_leaves(player)
	msg = door.alt_interact(player)
	_check("sin una mejor solo la quita y queda el marco vacío", msg == "" and door.fit_tier == -1 and player.inventory.get_count("Puerta de metal") == 1)
	_check("la ventana colocada en el marco vacío no se puede quitar", door.alt_interact(player) != "")
	# La hoja cerrada protege al marco: se rompe primero
	player.inventory.add("Puerta de metal", 1)
	door.interact(player)
	var frame_hp: float = door.hp
	door.take_hit(player.global_position, "axe")
	_check("con la puerta cerrada los golpes van a la puerta", door.hp == frame_hp and door.leaf_hp < door.leaf_max_hp(), "hp=%.0f leaf=%.0f" % [door.hp, door.leaf_hp])
	door.leaf_hp = 10.0
	door.take_hit(player.global_position, "axe")
	_check("al romperse la puerta el marco queda vacío y entero", door.fit_tier == -1 and door.hp == frame_hp)
	# Mejorar el marco no pierde la hoja ni su estado
	_clear_leaves(player)
	player.inventory.add("Puerta de madera", 1)
	door.interact(player)
	door.interact(player)
	player.inventory.add("Tronco", 7)
	_check("se mejora el marco con la puerta abierta puesta", door.try_upgrade(player) == "" and door.tier == 1 and door.fit_tier == 1 and door.door_open)
	# Si se rompe el marco, la puerta colocada se recupera
	var pk_before := 0
	for pk in get_nodes_in_group("pickups"):
		if pk.item == "Puerta de madera":
			pk_before += 1
	door._break()
	await physics_frame
	var pk_after := 0
	for pk in get_nodes_in_group("pickups"):
		if pk.item == "Puerta de madera":
			pk_after += 1
	_check("al romperse el marco suelta la puerta colocada", pk_after == pk_before + 1, "%d -> %d" % [pk_before, pk_after])

	# Ventana: lo mismo con su propio objeto
	_clear_leaves(player)
	var win = b.place_at("window", Transform3D(Basis.IDENTITY, Vector3(fx + 4.0, fy, fz + 1.5)), "e:z:test:3", 0)
	_check("el marco de ventana nace vacío", win.fit_tier == -1 and win._leaf() == null)
	_check("no acepta una puerta", "ventana" in win.interact(player))
	player.inventory.add("Puerta de metal", 1)
	_check("ni con una puerta en la mochila", win.interact(player) != "" and win.fit_tier == -1)
	player.inventory.add("Ventana de piedra", 1)
	_check("coloca la ventana", win.interact(player) == "" and win.fit_tier == 2)
	win.interact(player)
	_check("se abre la ventana", win.door_open)
	player.inventory.add("Ventana de metal", 1)
	_check("abierta se cambia por una mejor", win.alt_interact(player) == "" and win.fit_tier == 3 and player.inventory.get_count("Ventana de piedra") == 1)
	win._break()
	_clear_leaves(player)
	await physics_frame
	for pk in get_nodes_in_group("pickups"):
		pk.queue_free()   # lo que soltaron los marcos rotos: que no se junte con las pruebas que siguen
	await physics_frame

	# Fogata (sin niveles)
	var camp = b.place_at("campfire", Transform3D(Basis.IDENTITY, Vector3(fx + 0.5, fy, fz - 0.5)), "", 0)
	_check("la fogata no se mejora", not camp.can_upgrade())
	_check("el cofre ya no está en el catálogo", not b.Catalog.PIECES.has("chest") and not b.Catalog.ORDER.has("chest"))

	# Destruir con hacha: el cimiento de metal aguanta; una pared de paja (100) cae al 7º hachazo (15 cada uno)
	var straw = b.place_at("wall", Transform3D(Basis.IDENTITY, Vector3(fx + 6.0, fy, fz)), "e:z:test:2", 0)
	var before := get_nodes_in_group("pickups").size()
	for i in 6:
		straw.take_hit(player.global_position, "axe")
	_check("la paja aguanta 6 hachazos", is_instance_valid(straw))
	straw.take_hit(player.global_position, "axe")
	await physics_frame
	await physics_frame
	_check("la paja cae al 7º hachazo", not is_instance_valid(straw))
	_check("soltó palos", get_nodes_in_group("pickups").size() == before + 4)
	for i in 5:
		floor_piece.take_hit(player.global_position, "axe")
	_check("el piso de metal sigue en pie tras 5 hachazos", not floor_piece.is_queued_for_deletion())


	# ---- Reglas del plano: agua, cimientos, paredes y techos
	var WM = load("res://scripts/world_map.gd")
	var WaterMap = load("res://scripts/water_map.gd")
	var lake_ids: Array = WaterMap.lake_ids()
	if not lake_ids.is_empty():
		var lc: Vector2 = WaterMap.lake(lake_ids[0])["c"]
		var wc := Vector3(lc.x, 0.0, lc.y)
		_check("el centro de un lago cuenta como agua", b._cell_wet(wc))
		var r: Dictionary = b._check_floor(b._cell_of(wc.x), b._cell_of(wc.z), b._cell_center(b._cell_of(wc.x), b._cell_of(wc.z)), 0.0)
		_check("no se puede poner un cimiento en un lago", not r["valid"])
		b.select("palisade")
		var re: Dictionary = b._compute_edge("palisade", wc)
		_check("ni una empalizada", not re["valid"] and "agua" in re["reason"], re["reason"])
		b.select("campfire")
		var rf: Dictionary = b._compute_free("campfire", wc)
		_check("ni una fogata", not rf["valid"] and "agua" in rf["reason"], rf["reason"])
	var sea_z := -1.0
	var zz := 300.0
	while zz < 1000.0:
		if main.height_at(0.0, zz) < WM.SEA_LEVEL:
			sea_z = zz
			break
		zz += 10.0
	_check("el mar cuenta como agua", sea_z > 0.0 and b._wet(0.0, sea_z), "z=%.0f" % sea_z)

	b.select("wall")
	var far := Vector3(fx + 90.0, fy, fz + 90.0)
	var rw: Dictionary = b._compute_edge("wall", far)
	_check("una pared sin cimiento no se puede", not rw["valid"] and "cimiento" in rw["reason"], rw["reason"])
	b.select("door")
	_check("una puerta sin cimiento tampoco", not b._compute_edge("door", far)["valid"])

	# Un cimiento de prueba lejos del jugador (para poder probar el soporte)
	var cxs := 70
	var czs := 70
	var cc: Vector3 = b._cell_center(cxs, czs)
	var base := Transform3D(Basis.IDENTITY, Vector3(cc.x, 5.0, cc.z))
	var f2 = b.place_at("floor", base, "f:%d:%d" % [cxs, czs], 0)
	var roof_air: Dictionary = b._check_roof(cxs + 5, czs, b._cell_center(cxs + 5, czs))
	_check("un techo en el aire (sin cimiento) no se puede", not roof_air["valid"] and "cimiento" in roof_air["reason"], roof_air["reason"])
	var roof_nowall: Dictionary = b._check_roof(cxs, czs, cc)
	_check("un techo sobre cimiento sin paredes no se puede", not roof_nowall["valid"] and "pared" in roof_nowall["reason"], roof_nowall["reason"])
	var wall_key := "e:z:%d:%d" % [cxs, czs]
	var w2 = b.place_at("wall", Transform3D(Basis.IDENTITY, Vector3(cc.x, 5.0, czs * 3.0)), wall_key, 0)
	var roof_ok: Dictionary = b._check_roof(cxs, czs, cc)
	_check("con cimiento y pared el techo sí", roof_ok["valid"])
	var r2 = b.place_at("roof", Transform3D(Basis.IDENTITY, Vector3(cc.x, 5.0 + WH, cc.z)), "r:%d:%d" % [cxs, czs], 0)
	# Un techo vecino se sostiene del primero (casilla de al lado con cimiento pero sin paredes propias)
	var f3 = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3(cc.x + 3.0, 5.0, cc.z)), "f:%d:%d" % [cxs + 1, czs], 0)
	var cc3: Vector3 = b._cell_center(cxs + 1, czs)
	_check("un techo vecino se apoya en el techo conectado", b._check_roof(cxs + 1, czs, cc3)["valid"])

	# Derrumbe: si se rompe el cimiento, caen la pared y el techo
	f2.take_hit(player.global_position, "axe")
	f2._break()
	for i in 4:
		await physics_frame
	_check("sin cimiento cae la pared", not is_instance_valid(w2))
	_check("sin cimiento cae el techo", not is_instance_valid(r2))
	_check("el cimiento vecino sigue", is_instance_valid(f3))


	# ---- Pared con ventana
	var C2 = b.Catalog
	_check("la ventana está en el menú y el cofre no", C2.ORDER.has("window") and C2.ORDER.has("stairs") and C2.ORDER.has("deck"))
	var wm = C2.make_model("window", 0)
	_check("el marco de ventana tiene el enganche para la ventana que se coloque", wm.get_node_or_null("LeafSlot") != null)
	var wbodies: Array = wm.find_children("*", "StaticBody3D", true, false)
	_check("la ventana tiene colisión alrededor del hueco", wbodies.size() > 0)
	wm.free()
	b.select("window")
	_check("una ventana sin cimiento no se puede", not b._compute_edge("window", far)["valid"])

	# ---- Dos pisos con UN solo cimiento: paredes alrededor, escalera adentro y entrepiso arriba
	var ax := 6
	var az := -8
	var ac: Vector3 = b._cell_center(ax, az)
	var gy := maxf(main.height_at(ac.x, ac.z), main.height_at(ac.x + 3.0, ac.z)) + 0.05
	var fa = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3(ac.x, gy, ac.z)), "f:%d:%d" % [ax, az], 0)
	var st_nofloor: Dictionary = b._check_stairs(ax - 4, az, b._cell_center(ax - 4, az))
	_check("una escalera sin cimiento no se puede", not st_nofloor["valid"] and "cimiento" in st_nofloor["reason"], st_nofloor["reason"])
	var st_one: Dictionary = b._check_stairs(ax, az, ac)
	_check("la escalera va sobre UN solo cimiento (sin vecinos)", st_one["valid"] and st_one["key"] == "s:%d:%d" % [ax, az], st_one["reason"])
	var deck_nowall: Dictionary = b._check_deck(ax, az, ac)
	_check("un entrepiso sin paredes abajo no se puede", not deck_nowall["valid"] and "pared" in deck_nowall["reason"], deck_nowall["reason"])
	var deck_air: Dictionary = b._check_deck(ax + 9, az, b._cell_center(ax + 9, az))
	_check("un entrepiso sin cimiento no se puede", not deck_air["valid"] and "cimiento" in deck_air["reason"], deck_air["reason"])

	# Las 4 paredes del piso de abajo (llegan hasta el entrepiso, también del lado por donde se sale de la escalera)
	var west = b.place_at("wall", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(ax * 3.0, gy, ac.z)), "e:x:%d:%d" % [ax, az], 0)
	var east = b.place_at("wall", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3((ax + 1) * 3.0, gy, ac.z)), "e:x:%d:%d" % [ax + 1, az], 0)
	var north = b.place_at("wall", Transform3D(Basis.IDENTITY, Vector3(ac.x, gy, az * 3.0)), "e:z:%d:%d" % [ax, az], 0)
	var south = b.place_at("door", Transform3D(Basis.IDENTITY, Vector3(ac.x, gy, (az + 1) * 3.0)), "e:z:%d:%d" % [ax, az + 1], 0)
	var deck_ok: Dictionary = b._check_deck(ax, az, ac)
	_check("con paredes abajo el entrepiso sí, a un piso de altura", deck_ok["valid"] and abs(deck_ok["xf"].origin.y - (gy + WH)) < 0.01)

	# Primero la escalera y después el entrepiso: nace con el hueco
	var stairs = b.place_at("stairs", st_one["xf"], st_one["key"], 0)
	_check("la escalera nace de paja", stairs.tier == 0 and stairs.hp == 100.0)
	var dup_st: Dictionary = b._check_stairs(ax, az, ac)
	_check("no hay dos escaleras en la casilla", not dup_st["valid"] and "Ya hay" in dup_st["reason"], dup_st["reason"])
	var deck_over: Dictionary = b._check_deck(ax, az, ac)
	_check("el entrepiso sobre la escalera es válido", deck_over["valid"], deck_over["reason"])
	var deck = b.place_at("deck", deck_over["xf"], deck_over["key"], 0)
	_check("el entrepiso del piso 1 nace de paja con 85 de vida (cada piso es más débil) y con hueco", deck.tier == 0 and absf(deck.hp - 85.0) < 0.01 and deck.variant == "hole", "hp=%.1f" % deck.hp)
	var st_up: Dictionary = b._check_stairs(ax, az, ac, 1)
	_check("no se puede seguir una escalera con otra en la misma casilla", not st_up["valid"] and "Abajo" in st_up["reason"], st_up["reason"])
	var roof_nodeck_blocked: Dictionary = b._check_roof(ax, az, ac)
	_check("sobre el entrepiso el techo es el del piso de arriba y pide pared arriba", not roof_nodeck_blocked["valid"] and "pared" in roof_nodeck_blocked["reason"], roof_nodeck_blocked["reason"])

	# Subir caminando, SIN saltar y con las 4 paredes puestas: se entra desde el interior de la casilla
	# (acá solo se puede ir pegado a la pared: el cuerpo del jugador tiene 0,4 m de radio)
	var r0: Dictionary = await _climb_stairs(player, ac, gy, b.Catalog)
	_check("se entra a la escalera desde el costado sin saltar", r0["entered"], "pos=%s" % str(r0["entered_pos"]))
	_check("el primer tramo llega al descansillo, a mitad de altura", r0["landing"] and absf(r0["landing_pos"].y - (gy + b.Catalog.STAIR_RISE1)) < 0.35,
		"pos=%s (descansillo en %.2f)" % [str(r0["landing_pos"]), gy + b.Catalog.STAIR_RISE1])
	_check("el segundo tramo llega al piso de arriba", r0["top_y"] > gy + WH - 0.2, "y=%.2f (piso de arriba en %.2f)" % [r0["top_y"], gy + WH])
	_check("pasa al entrepiso sin saltar y queda parado arriba", r0["on_floor"] and absf(r0["final"].y - (gy + WH)) < 0.25 and r0["final"].x < ac.x + 0.2,
		"pos=%s (piso de arriba en %.2f)" % [str(r0["final"]), gy + WH])

	# Orden inverso: entrepiso entero primero y escalera después -> el entrepiso se abre; sin escalera se cierra
	deck._break()
	stairs._break()
	for i in 6:
		await physics_frame
	var deck2 = b.place_at("deck", Transform3D(Basis.IDENTITY, Vector3(ac.x, gy + WH, ac.z)), "d:%d:%d" % [ax, az], 0)
	_check("sin escalera el entrepiso es entero", deck2.variant == "")
	var stairs2 = b.place_at("stairs", st_one["xf"], st_one["key"], 0)
	_check("al poner la escalera el entrepiso se abre", deck2.variant == "hole")
	stairs2._break()
	for i in 4:
		await physics_frame
	_check("al romper la escalera el entrepiso se cierra", is_instance_valid(deck2) and deck2.variant == "")
	stairs = b.place_at("stairs", st_one["xf"], st_one["key"], 0)

	# Paredes, ventanas y techo del piso de arriba
	b.select("window")
	var up_aim := Vector3(ac.x, gy + WH, ac.z + 1.5)   # el borde sur, a la altura del piso de arriba
	var up_win: Dictionary = b._compute_edge("window", up_aim)
	_check("arriba la ventana va sobre el entrepiso (clave e1)", up_win["valid"] and "e1:" in up_win["key"], str(up_win))
	var low_win: Dictionary = b._compute_edge("window", Vector3(ac.x, gy + 0.5, ac.z - 1.5))
	_check("apuntando a una pared de abajo, el marco de ventana también va encima (clave e1)", low_win["valid"] and low_win["key"].begins_with("e1:"), str(low_win))
	var upw = b.place_at("window", up_win["xf"], up_win["key"], 0)
	_check("la ventana de arriba queda a un piso de altura", abs(up_win["xf"].origin.y - (gy + WH)) < 0.01)
	var up_floorless: Dictionary = b._compute_edge("wall", Vector3(ac.x + 60.0, gy + 5.0, ac.z))
	_check("arriba sin entrepiso no se puede", not up_floorless["valid"])
	var roof_up: Dictionary = b._check_roof(ax, az, ac)
	_check("con pared arriba el techo de arriba sí (también sobre la escalera)", roof_up["valid"] and roof_up["key"].begins_with("r1:") and abs(roof_up["xf"].origin.y - (gy + WH * 2.0)) < 0.01, str(roof_up))
	var roofu = b.place_at("roof", roof_up["xf"], roof_up["key"], 0)

	# Derrumbe en cadena: sin el cimiento caen paredes, escalera, entrepiso, ventana y techo de arriba
	fa._break()
	for i in 8:
		await physics_frame
	_check("sin cimiento caen las paredes de abajo", not is_instance_valid(west) and not is_instance_valid(north) and not is_instance_valid(south))
	_check("sin cimiento cae la escalera", not is_instance_valid(stairs))
	_check("sin paredes cae el entrepiso", not is_instance_valid(deck2))
	_check("sin el entrepiso cae la ventana de arriba", not is_instance_valid(upw))
	_check("sin el entrepiso cae el techo de arriba", not is_instance_valid(roofu))
	player.global_position = Vector3(0.0, main.height_at(0.0, 0.0) + 0.5, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	b.select("floor")

	# ---- Pasar por la puerta caminando (marco vacío, puerta cerrada, puerta abierta)
	var wx := -8
	var wz := -8
	var wy := maxf(main.height_at((wx + 0.5) * 3.0, wz * 3.0), main.height_at((wx + 0.5) * 3.0, (wz + 2) * 3.0)) + 0.05
	var wa = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3((wx + 0.5) * 3.0, wy, (wz + 0.5) * 3.0)), "f:%d:%d" % [wx, wz], 0)
	var wb2 = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3((wx + 0.5) * 3.0, wy, (wz + 1.5) * 3.0)), "f:%d:%d" % [wx, wz + 1], 0)
	var edge_z: float = (wz + 1) * 3.0
	var gate = b.place_at("door", Transform3D(Basis.IDENTITY, Vector3((wx + 0.5) * 3.0, wy, edge_z)), "e:z:%d:%d" % [wx, wz + 1], 0)
	var through: Array = []
	for phase in 3:
		_clear_leaves(player)
		if phase == 1:
			player.inventory.add("Puerta de madera", 1)
			gate.interact(player)                    # cerrada
		elif phase == 2:
			gate.interact(player)                    # abierta
			for i in 25:
				await physics_frame                  # que termine de girar (si no, empuja al jugador)
		player.global_position = Vector3((wx + 0.5) * 3.0, wy + 0.2, edge_z + 1.2)
		player.rotation = Vector3.ZERO               # mira hacia -Z, hacia la puerta
		player.velocity = Vector3.ZERO
		await physics_frame
		await physics_frame
		Input.action_press("move_forward")
		for i in 90:
			await physics_frame
		Input.action_release("move_forward")
		through.append(player.global_position.z < edge_z - 0.5)
	_check("por un marco vacío se pasa caminando", through[0])
	_check("una puerta cerrada frena", not through[1])
	_check("una puerta abierta deja pasar", through[2])
	player.global_position = Vector3(0.0, main.height_at(0.0, 0.0) + 0.5, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	_clear_leaves(player)

	# ---- Pared sobre pared (sin entrepiso) y apuntar a la escalera
	var tx := 10
	var tz := 8
	var tc: Vector3 = b._cell_center(tx, tz)
	var ty := maxf(main.height_at(tc.x, tc.z), main.height_at(tc.x + 3.0, tc.z)) + 0.05
	var tf = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3(tc.x, ty, tc.z)), "f:%d:%d" % [tx, tz], 0)
	var low = b.place_at("wall", Transform3D(Basis.IDENTITY, Vector3(tc.x, ty, tz * 3.0)), "e:z:%d:%d" % [tx, tz], 0)
	var aim_low := Vector3(tc.x, ty + 1.0, tz * 3.0)
	var stack: Dictionary = b._compute_edge("wall", aim_low)
	_check("apuntando a una pared de abajo, la nueva va encima aunque no haya entrepiso",
		stack["valid"] and stack["key"] == "e1:z:%d:%d" % [tx, tz] and absf(stack["xf"].origin.y - (ty + WH)) < 0.01, str(stack))
	var up_wall = b.place_at("wall", stack["xf"], stack["key"], 0)
	var stack2: Dictionary = b._compute_edge("wall", aim_low)
	_check("se puede seguir apilando: la tercera va en el piso 2", stack2["valid"] and stack2["key"] == "e2:z:%d:%d" % [tx, tz] and absf(stack2["xf"].origin.y - (ty + WH * 2.0)) < 0.01, str(stack2))
	_check("una pieza de arriba muestra su piso y su resistencia", "piso 1" in up_wall.get_prompt("axe") and "85%" in up_wall.get_prompt("axe"), up_wall.get_prompt("axe"))
	var free_low: Dictionary = b._compute_edge("wall", Vector3(tc.x, ty + 0.5, (tz + 1) * 3.0))
	_check("en un borde libre, apuntando abajo, la pared va abajo (clave e)", free_low["valid"] and free_low["key"].begins_with("e:") and absf(free_low["xf"].origin.y - ty) < 0.01, str(free_low))
	b.select("window")
	var none_below: Dictionary = b._compute_edge("window", Vector3(tc.x, ty + WH, (tz + 1) * 3.0))
	_check("arriba sin entrepiso ni pared abajo no se puede", not none_below["valid"] and "pared abajo" in none_below["reason"], none_below["reason"])
	b.select("wall")
	# Con una escalera en la casilla, apuntar a la rampa (arriba de todo) no cambia el nivel: la pared va abajo
	var tstairs = b.place_at("stairs", Transform3D(Basis.IDENTITY, Vector3(tc.x, ty, tc.z)), "s:%d:%d" % [tx, tz], 0)
	var aim_ramp := Vector3(tc.x, ty + WH - 0.05, (tz + 1) * 3.0)
	var near_stairs: Dictionary = b._compute_edge("wall", aim_ramp, 0)
	_check("apuntando a la escalera la pared va abajo y se puede poner", near_stairs["valid"] and near_stairs["key"].begins_with("e:") and absf(near_stairs["xf"].origin.y - ty) < 0.01, str(near_stairs))
	_check("(sin la escalera esa mira sería de arriba y no dejaría)", not b._compute_edge("wall", aim_ramp, -1)["valid"])
	# El techo de arriba va sobre las paredes apiladas, sin entrepiso
	var roof_tower: Dictionary = b._check_roof(tx, tz, tc)
	_check("el techo de arriba va sobre las paredes apiladas", roof_tower["valid"] and roof_tower["key"] == "r1:%d:%d" % [tx, tz] and absf(roof_tower["xf"].origin.y - (ty + WH * 2.0)) < 0.01, str(roof_tower))
	var tower_roof = b.place_at("roof", roof_tower["xf"], roof_tower["key"], 0)
	# Derrumbe: sin la pared de abajo cae la de arriba, y sin ella el techo
	low._break()
	for i in 8:
		await physics_frame
	_check("sin la pared de abajo cae la que estaba encima", not is_instance_valid(up_wall))
	_check("y sin paredes de arriba cae el techo de arriba", not is_instance_valid(tower_roof))
	_check("el cimiento y la escalera siguen", is_instance_valid(tf) and is_instance_valid(tstairs))
	var sm = C.make_model("stairs", 0)
	_check("la escalera tiene 3 colisiones lisas (2 rampas y el descansillo)", sm.find_children("*", "CollisionShape3D", true, false).size() == 3)
	sm.free()
	await physics_frame
	for pk in get_nodes_in_group("pickups"):
		pk.queue_free()
	await physics_frame

	# ---- Pisos ilimitados y resistencia por piso
	_check("la resistencia baja con cada piso: 100%, 85%, 72%...", C.level_factor(0) == 1.0 and absf(C.level_factor(1) - 0.85) < 0.001
		and absf(C.level_factor(2) - 0.7225) < 0.001 and C.level_factor(3) < C.level_factor(2))
	_check("nunca baja del 10%", C.level_factor(200) == C.LEVEL_MIN and C.max_hp("wall", 0, 200) == 10.0)
	_check("la paja tiene 100 de vida abajo y menos arriba", C.max_hp("wall", 0, 0) == 100.0 and C.max_hp("wall", 0, 3) < C.max_hp("wall", 0, 1))
	var ux := -14
	var uz := 8
	var uc: Vector3 = b._cell_center(ux, uz)
	var uy := maxf(main.height_at(uc.x, uc.z), main.height_at(uc.x + 3.0, uc.z)) + 0.05
	var base_f = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3(uc.x, uy, uc.z)), "f:%d:%d" % [ux, uz], 0)
	var tower: Array = [base_f]
	var wall_hp: Array = []
	var deck_hp: Array = []
	var tower_ok := true
	var floors_n := 12
	var aim_n := Vector3(uc.x, uy + 1.0, uz * 3.0)   # el borde norte
	b.select("wall")
	for L in floors_n:
		b.select("wall")
		var w: Dictionary = b._compute_edge("wall", aim_n)
		var want_w := ("e:" if L == 0 else "e%d:" % L) + "z:%d:%d" % [ux, uz]
		if not (w["valid"] and w["key"] == want_w and absf(w["xf"].origin.y - (uy + L * WH)) < 0.01 and w["level"] == L):
			tower_ok = false
			print("TORRE: pared del piso %d: %s" % [L, str(w)])
			break
		var wp = b.place_at("wall", w["xf"], w["key"], 0)
		tower.append(wp)
		wall_hp.append(wp.hp)
		var d: Dictionary = b._check_deck(ux, uz, uc)
		var want_d := ("d:" if L == 0 else "d%d:" % (L + 1)) + "%d:%d" % [ux, uz]
		if not (d["valid"] and d["key"] == want_d and absf(d["xf"].origin.y - (uy + (L + 1) * WH)) < 0.01 and d["level"] == L + 1):
			tower_ok = false
			print("TORRE: entrepiso %d: %s" % [L + 1, str(d)])
			break
		var dp = b.place_at("deck", d["xf"], d["key"], 0)
		tower.append(dp)
		deck_hp.append(dp.hp)
	_check("se pueden hacer %d pisos seguidos, sin tope (paredes y entrepisos)" % floors_n, tower_ok and tower.size() == 1 + floors_n * 2)
	var decreasing := tower_ok
	for i in range(1, wall_hp.size()):
		if not (wall_hp[i] < wall_hp[i - 1]):
			decreasing = false
	_check("cada piso resiste menos que el de abajo", decreasing and absf(wall_hp[0] - 100.0) < 0.01 and absf(wall_hp[3] - 100.0 * pow(0.85, 3)) < 0.01
		and absf(deck_hp[0] - 85.0) < 0.01, str(wall_hp))
	b._current = b._compute_edge("wall", aim_n)
	_check("el plano avisa el piso y la resistencia", "Piso %d" % floors_n in b._info_text() and "resistencia" in b._info_text(), b._info_text())
	var roof_top0: Dictionary = b._check_roof(ux, uz, uc)
	_check("el techo del último piso pide paredes de ese piso", not roof_top0["valid"] and "pared" in roof_top0["reason"], roof_top0["reason"])
	var last_w: Dictionary = b._compute_edge("wall", aim_n)
	tower.append(b.place_at("wall", last_w["xf"], last_w["key"], 0))
	var roof_top: Dictionary = b._check_roof(ux, uz, uc)
	_check("con paredes en el último piso el techo va arriba de todo", roof_top["valid"] and roof_top["key"] == "r%d:%d:%d" % [floors_n, ux, uz]
		and absf(roof_top["xf"].origin.y - (uy + (floors_n + 1) * WH)) < 0.01, str(roof_top))
	tower.append(b.place_at("roof", roof_top["xf"], roof_top["key"], 0))
	# Sin el cimiento cae toda la torre, piso por piso
	base_f._break()
	for i in 80:
		await physics_frame
	var standing := 0
	for pc in tower:
		if is_instance_valid(pc):
			standing += 1
	_check("sin el cimiento se derrumba toda la torre", standing == 0, "quedan %d de %d" % [standing, tower.size()])
	await physics_frame
	for pk in get_nodes_in_group("pickups"):
		pk.queue_free()

	# ---- Escalera que sube del piso 1 al 2, caminando
	var kx := -6
	var kz := 8
	var kc: Vector3 = b._cell_center(kx, kz)
	var ky := maxf(main.height_at(kc.x, kc.z), main.height_at(kc.x + 3.0, kc.z)) + 0.05
	b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3(kc.x, ky, kc.z)), "f:%d:%d" % [kx, kz], 0)
	b.place_at("wall", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(kx * 3.0, ky, kc.z)), "e:x:%d:%d" % [kx, kz], 0)
	var k_deck: Dictionary = b._check_deck(kx, kz, kc)
	_check("el primer entrepiso de la casilla es el del piso 1", k_deck["valid"] and k_deck["key"] == "d:%d:%d" % [kx, kz])
	b.place_at("deck", k_deck["xf"], k_deck["key"], 0)
	_check("según la altura de la mira, la escalera sale del piso 0 o del 1",
		b._stairs_level(kx, kz, ky + 0.1) == 0 and b._stairs_level(kx, kz, ky + WH) == 1 and b._stairs_level(kx, kz, ky + WH * 5.0) == 1)
	var k_wall_up := [
		["e1:x:%d:%d" % [kx, kz], Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(kx * 3.0, ky + WH, kc.z))],
		["e1:x:%d:%d" % [kx + 1, kz], Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3((kx + 1) * 3.0, ky + WH, kc.z))],
		["e1:z:%d:%d" % [kx, kz], Transform3D(Basis.IDENTITY, Vector3(kc.x, ky + WH, kz * 3.0))],
		["e1:z:%d:%d" % [kx, kz + 1], Transform3D(Basis.IDENTITY, Vector3(kc.x, ky + WH, (kz + 1) * 3.0))],
	]
	for wu in k_wall_up:
		b.place_at("wall", wu[1], wu[0], 0)
	var k_st: Dictionary = b._check_stairs(kx, kz, kc, 1)
	_check("hay escalera desde el piso 1 (sobre el entrepiso)", k_st["valid"] and k_st["key"] == "s1:%d:%d" % [kx, kz] and absf(k_st["xf"].origin.y - (ky + WH)) < 0.01, str(k_st))
	_check("y no desde un piso sin entrepiso", not b._check_stairs(kx, kz, kc, 2)["valid"] and "entrepiso" in b._check_stairs(kx, kz, kc, 2)["reason"])
	var k_stairs = b.place_at("stairs", k_st["xf"], k_st["key"], 0)
	_check("la escalera del piso 1 es más débil (85 de vida)", absf(k_stairs.hp - 85.0) < 0.01, "hp=%.1f" % k_stairs.hp)
	var k_deck2: Dictionary = b._check_deck(kx, kz, kc)
	_check("el entrepiso siguiente es el del piso 2 y se abre para la escalera", k_deck2["valid"] and k_deck2["key"] == "d2:%d:%d" % [kx, kz])
	var k_d2 = b.place_at("deck", k_deck2["xf"], k_deck2["key"], 0)
	_check("el del piso 2 nace con hueco y con 72 de vida", k_d2.variant == "hole" and absf(k_d2.hp - 72.25) < 0.01, "hp=%.2f" % k_d2.hp)
	var r1: Dictionary = await _climb_stairs(player, kc, ky + WH, b.Catalog)
	_check("se entra a la escalera del piso 1 sin saltar", r1["entered"], "pos=%s" % str(r1["entered_pos"]))
	_check("se sube hasta el piso 2", r1["top_y"] > ky + WH * 2.0 - 0.2, "y=%.2f (piso 2 en %.2f)" % [r1["top_y"], ky + WH * 2.0])
	_check("y se pasa al entrepiso del piso 2 sin saltar", r1["on_floor"] and absf(r1["final"].y - (ky + WH * 2.0)) < 0.25, "pos=%s" % str(r1["final"]))
	player.global_position = Vector3(0.0, main.height_at(0.0, 0.0) + 0.5, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	await physics_frame

	# Menú circular
	b.select("floor")
	b.open_wheel()
	_check("el menú circular se abre con el plano", b.wheel_open and b.wheel.is_open)
	_check("arriba del círculo está la primera pieza", b.wheel.pick_at(Vector2(0.0, -150.0)) == 0)
	_check("en el centro no se elige nada", b.wheel.pick_at(Vector2.ZERO) == -1)
	var back: int = b.wheel.pick_at(Vector2(0.0, 150.0))
	_check("abajo del círculo está la pieza de enfrente", back > 0 and back < b.Catalog.ORDER.size(), str(back))
	b.wheel.hover = b.Catalog.ORDER.find("roof")
	b.close_wheel(true)
	_check("soltar elige la pieza señalada", not b.wheel_open and b.current_id() == "roof")
	b.open_wheel()
	var n_items: int = b.wheel.items.size()
	var seen := {}
	for k in n_items:
		var ang := -PI / 2.0 + k * TAU / n_items
		seen[b.wheel.pick_at(Vector2.from_angle(ang) * 150.0)] = true
	_check("cada sector del círculo se puede elegir (%d)" % n_items, seen.size() == n_items and n_items == b.Catalog.ORDER.size())
	b.wheel.hover = -1
	b.close_wheel(false)
	b.open_wheel()
	b.wheel.hover = 0
	b.close_wheel(false)
	_check("cerrar sin elegir (Esc) no cambia la pieza", b.current_id() == "roof")
	player.equip("axe")
	_check("sin el plano no hay menú", not b.active and not b.wheel_open)
	player.equip("plan")
	b.select("floor")

	# Recursos nuevos: arbustos, árboles finos y rocas con mineral
	var counts := {"bush": 0, "sapling": 0, "ore": 0, "tree_sticks": 0}
	var sample := {}
	for h in get_nodes_in_group("harvestables"):
		if h.kind == "bush":
			counts["bush"] += 1
			sample["bush"] = h
		elif h.kind == "tree" and h.item_drop == "Palo":
			counts["sapling"] += 1
			sample["sapling"] = h
		elif h.kind == "tree" and h.stick_drops > 0:
			counts["tree_sticks"] += 1
		elif h.kind == "rock" and h.ore_drops > 0:
			counts["ore"] += 1
			sample["ore"] = h
	_check("hay arbustos, árboles finos y rocas con mineral", counts["bush"] > 100 and counts["sapling"] > 20 and counts["ore"] > 10, str(counts))
	_check("los árboles normales dan palos", counts["tree_sticks"] > 100)
	var bush = sample["bush"]
	var n0 := get_nodes_in_group("pickups").size()
	bush.take_hit(player.global_position, "axe")
	await physics_frame
	_check("un arbusto suelta 2 palos de un golpe", get_nodes_in_group("pickups").size() == n0 + 2)
	var ore = sample["ore"]
	var ore_name: String = ore.ore_item
	var n1 := get_nodes_in_group("pickups").size()
	for i in 12:
		if is_instance_valid(ore):
			ore.take_hit(player.global_position, "pickaxe")
	await physics_frame
	var items := {}
	for pk in get_nodes_in_group("pickups"):
		items[pk.item] = int(items.get(pk.item, 0)) + 1
	_check("la roca con mineral suelta su mineral (%s)" % ore_name, items.get(ore_name, 0) == 2, str(items))

	print("TODO OK" if _fails == 0 else "HAY %d FALLAS" % _fails)
	quit(_fails)
