extends SceneTree
## Prueba de las puertas, el alquiler, la ganzúa y los golpes. Se corre con:
##   godot --headless --path . -s res://tests/door_test.gd

var _fails := 0

func check(ok: bool, name: String, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var pm = main.property_manager
	var player = main.get_node("Player")
	var inv = player.inventory

	check(pm.houses.size() == 7, "hay 7 casas registradas", str(pm.houses.size()))
	var all_open := true
	var all_free := true
	for h in pm.houses:
		all_open = all_open and h["door"].is_open and not h["door"].locked
		all_free = all_free and h["state"] == "libre"
	check(all_open and all_free, "arrancan libres y con la puerta abierta")
	check(inv.get_count("Moneda") == 120 and inv.get_count("Ganzúa") == 3, "equipo de prueba en la mochila")

	var door0 = pm.houses[0]["door"]
	var sign0 = pm.houses[0]["sign"]
	# Puerta comunal: no se rompe
	var hp_before: float = door0.hp
	door0.take_hit(Vector3.ZERO, "axe")
	check(door0.hp == hp_before and not door0.broken, "la puerta de una casa libre no se rompe")
	check(sign0.get_prompt().contains("Alquilar"), "el cartel ofrece alquilar", sign0.get_prompt())

	# Alquilar
	sign0.interact(player)
	check(pm.is_owner(0, player) and not pm.is_free(0), "alquilaste la casa 1")
	check(inv.get_count("Moneda") == 70, "pagó 50 monedas", str(inv.get_count("Moneda")))
	check(inv.get_count(pm.key_name(0)) == 1, "te dieron la llave")
	check(door0.has_lock and door0.locked and not door0.is_open, "la puerta queda cerrada con candado")
	check(door0._padlock.visible, "se ve el candado")
	check(door0.get_prompt().contains("Abrir con la llave"), "con la llave: abrir con la llave", door0.get_prompt())

	# Segunda casa: no se puede (una por persona)
	pm.houses[1]["sign"].interact(player)
	check(pm.is_free(1), "no deja alquilar una segunda casa")

	# Abrir y cerrar con llave
	player.global_position = door0.to_global(Vector3(-0.6, 0.0, 4.0))
	door0.interact(player)
	check(door0.is_open and not door0.locked, "con la llave se abre")
	door0.interact(player)
	check(not door0.is_open and door0.locked, "al cerrar, el inquilino la traba con llave")

	# Forzar con el hacha: 3000 de vida / 15 por golpe = 200 golpes (unos 110 s seguidos)
	var hits := 0
	var pk_before := get_nodes_in_group("pickups").size()
	while not door0.broken and hits < 400:
		door0.take_hit(Vector3.ZERO, "axe")
		hits += 1
	check(door0.broken and hits == 200, "el hacha rompe la puerta en 200 golpes", str(hits))
	check(not door0._pivot.visible and door0._body.collision_layer == 0, "rota: desaparece la hoja y ya no bloquea")
	await physics_frame
	check(get_nodes_in_group("pickups").size() > pk_before, "sueltan tablones")

	# Reparar necesita troncos
	sign0.interact(player)
	check(door0.broken, "sin troncos no se repara")
	inv.add("Tronco", 20)
	check(sign0.get_prompt().contains("Reparar"), "el cartel ofrece reparar")
	sign0.interact(player)
	check(not door0.broken and door0.locked and inv.get_count("Tronco") == 0, "repuesta con 20 troncos")

	# Ganzúa: otro jugador (se simula sacándole la llave y cambiando de dueño)
	pm.houses[0]["owner"] = "otro_jugador"
	inv.remove(pm.key_name(0), 1)
	check(door0.get_prompt().contains("Equipá la ganzúa"), "con la ganzúa en la mochila pero sin equipar: pide equiparla", door0.get_prompt())
	door0.interact(player)
	check(door0._picker == null, "sin equipar la ganzúa no se puede forzar")
	player.equip("lockpick")
	check(player.current_tool == "lockpick", "se equipa la ganzúa desde la mochila")
	check(door0.get_prompt().contains("Mantener: usar ganzúa"), "equipada: se ofrece forzar", door0.get_prompt())
	door0.pick_break_chance = 0.0
	door0.interact(player)
	check(door0._picker != null, "empieza a forzar la cerradura")
	var done := false
	for i in 160:
		if door0.advance_pick(0.1):
			done = true
			break
	check(done and not door0.locked and door0.is_open, "la ganzúa abre en unos 15 segundos")
	check(inv.get_count("Ganzúa") == 3, "la ganzúa no se gastó (sin mala suerte)")

	# Ganzúa que se rompe
	door0.on_rented()
	door0.pick_break_chance = 1.0
	door0.interact(player)
	for i in 30:
		door0.advance_pick(0.1)
	check(inv.get_count("Ganzúa") == 2 and door0._picker == null, "la ganzúa se rompe y se corta el intento", str(inv.get_count("Ganzúa")))

	# Vence el alquiler
	pm.houses[0]["owner"] = pm.LOCAL_PLAYER
	inv.add(pm.key_name(0))   # el inquilino tiene la llave cuando vence
	main._day_night.day += 8
	pm.check_expiry()
	check(pm.is_free(0) and door0.is_open and not door0.has_lock and not door0._padlock.visible, "al vencer, vuelve a ser puerta comunal abierta")
	check(inv.get_count(pm.key_name(0)) == 0, "al vencer, la llave sale de la mochila")

	print("RESULTADO: " + ("TODO BIEN" if _fails == 0 else "%d FALLARON" % _fails))
	quit()
