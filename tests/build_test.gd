extends SceneTree
## Prueba la construcción estilo Rust: plano (coloca de paja, 100 de vida) -> martillo (mejora) -> destruir,
## más las reglas: nada en el agua, pared sobre cimiento, techo sobre cimiento con pared, derrumbe sin soporte.
##   godot --headless --path . -s res://tests/build_test.gd

var _fails := 0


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
	var b = player.builder
	var C = b.Catalog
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
	for id in ["wall", "door", "roof", "palisade"]:
		for t in 4:
			var m = C.make_model(id, t)
			if m.get_child_count() > 0 and m.find_children("*", "MeshInstance3D", true, false).size() > 0:
				made += 1
			m.free()
	_check("16 modelos (4 piezas x 4 niveles)", made == 16)

	# Puerta
	var door = b.place_at("door", Transform3D(Basis.IDENTITY, Vector3(fx, fy, fz + 1.5)), "e:z:test:1", 0)
	door.interact(player)
	_check("la puerta se abre", door.door_open)
	door.try_upgrade(player)
	player.inventory.add("Tronco", 5)
	_check("la puerta mejorada sigue abierta", door.try_upgrade(player) == "" and door.door_open)
	door.interact(player)
	_check("la puerta se cierra", not door.door_open)

	# Cofre (sin niveles)
	var chest = b.place_at("chest", Transform3D(Basis.IDENTITY, Vector3(fx + 0.5, fy, fz - 0.5)), "", 0)
	_check("el cofre no se mejora", not chest.can_upgrade())
	player.inventory.add("Piedra", 2)
	chest.interact(player)
	_check("el cofre guarda todo", player.inventory.items.is_empty() and chest.store.size() >= 1)
	chest.interact(player)
	_check("el cofre lo devuelve", player.inventory.get_count("Piedra") >= 2 and chest.store.is_empty())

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
		b.select("chest")
		var rf: Dictionary = b._compute_free("chest", wc)
		_check("ni un cofre", not rf["valid"] and "agua" in rf["reason"], rf["reason"])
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
	var roof_air: Dictionary = b._check_roof(cxs + 5, czs, b._cell_center(cxs + 5, czs), 5.0)
	_check("un techo en el aire (sin cimiento) no se puede", not roof_air["valid"] and "cimiento" in roof_air["reason"], roof_air["reason"])
	var roof_nowall: Dictionary = b._check_roof(cxs, czs, cc, 5.0)
	_check("un techo sobre cimiento sin paredes no se puede", not roof_nowall["valid"] and "pared" in roof_nowall["reason"], roof_nowall["reason"])
	var wall_key := "e:z:%d:%d" % [cxs, czs]
	var w2 = b.place_at("wall", Transform3D(Basis.IDENTITY, Vector3(cc.x, 5.0, czs * 3.0)), wall_key, 0)
	var roof_ok: Dictionary = b._check_roof(cxs, czs, cc, 5.0)
	_check("con cimiento y pared el techo sí", roof_ok["valid"])
	var r2 = b.place_at("roof", Transform3D(Basis.IDENTITY, Vector3(cc.x, 5.0 + 2.6, cc.z)), "r:%d:%d" % [cxs, czs], 0)
	# Un techo vecino se sostiene del primero (casilla de al lado con cimiento pero sin paredes propias)
	var f3 = b.place_at("floor", Transform3D(Basis.IDENTITY, Vector3(cc.x + 3.0, 5.0, cc.z)), "f:%d:%d" % [cxs + 1, czs], 0)
	var cc3: Vector3 = b._cell_center(cxs + 1, czs)
	_check("un techo vecino se apoya en el techo conectado", b._check_roof(cxs + 1, czs, cc3, 5.0)["valid"])

	# Derrumbe: si se rompe el cimiento, caen la pared y el techo
	f2.take_hit(player.global_position, "axe")
	f2._break()
	for i in 4:
		await physics_frame
	_check("sin cimiento cae la pared", not is_instance_valid(w2))
	_check("sin cimiento cae el techo", not is_instance_valid(r2))
	_check("el cimiento vecino sigue", is_instance_valid(f3))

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
