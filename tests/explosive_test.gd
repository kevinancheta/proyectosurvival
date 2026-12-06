extends SceneTree
## Prueba del barril de pólvora y del aviso de intrusión. Se corre con:
##   godot --headless --path . -s res://tests/explosive_test.gd

var _fails := 0

func check(ok: bool, name: String, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		_fails += 1


func _barrel(main, pos: Vector3, placer):
	var e = (load("res://scripts/explosive.gd") as GDScript).new()
	main.add_child(e)
	e.global_position = pos
	e.placer = placer
	return e


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var pm = main.property_manager
	var player = main.get_node("Player")
	var inv = player.inventory
	var door = pm.houses[0]["door"]

	check(inv.get_count("Barril de pólvora") == 3, "arrancás con 3 barriles de prueba")

	# Casa libre: no sufre daño
	var e1 = _barrel(main, door.blast_point(), player)
	e1.ignite()
	e1.explode()
	check(door.hp == door.DOOR_HP and not door.broken, "la puerta de una casa libre no se daña")

	# Alquilada: daño según la cercanía
	pm.houses[0]["sign"].interact(player)
	var alerts: Array = []
	pm.intrusion.connect(func(id, kind, who): alerts.append([id, kind, who]))
	var msgs: Array = []
	pm.notice.connect(func(t): msgs.append(t))
	pm.houses[0]["owner"] = "dueño_ajeno"      # el que ataca es otro jugador
	var hp0: float = door.hp
	var e2 = _barrel(main, door.blast_point() + Vector3(0, -0.4, 0), player)
	e2.explode()
	check(is_equal_approx(door.hp, hp0 - 1800.0), "barril pegado a la puerta: 1800 de daño", str(door.hp))
	check(not door.broken, "un barril solo no alcanza")

	# Lejos: menos daño; muy lejos: nada
	var hp1: float = door.hp
	var e3 = _barrel(main, door.blast_point() + door.global_transform.basis * Vector3(0, -0.4, 3.0), player)
	e3.explode()
	check(door.hp < hp1 and door.hp > hp1 - 1800.0, "a 3 metros: daño parcial", str(hp1 - door.hp))
	var hp2: float = door.hp
	var e4 = _barrel(main, door.blast_point() + Vector3(0, 0, 0) + door.global_transform.basis * Vector3(0, -0.4, 9.0), player)
	e4.explode()
	check(door.hp == hp2, "a 9 metros: sin daño")

	# Segundo barril pegado: la puerta se rompe
	var e5 = _barrel(main, door.blast_point() + Vector3(0, -0.4, 0), player)
	e5.explode()
	check(door.broken, "dos barriles pegados rompen la puerta")

	# Aviso al dueño: el atacante es otro y el dueño es el jugador local
	pm.houses[0]["owner"] = pm.LOCAL_PLAYER
	pm.houses[0].erase("last_alert")
	alerts.clear()
	msgs.clear()
	pm.report_intrusion(0, "explosión", "ladrón")
	check(alerts.size() == 1 and alerts[0][1] == "explosión", "se emite el aviso de intrusión")
	check(msgs.size() == 1 and String(msgs[0]).contains("casa 1"), "el dueño ve el aviso", str(msgs))
	pm.report_intrusion(0, "golpes", "ladrón")
	check(alerts.size() == 1, "el aviso no se repite antes de 20 segundos")
	pm.houses[0]["last_alert"] = -1000.0
	pm.report_intrusion(0, "golpes", pm.LOCAL_PLAYER)
	check(alerts.size() == 1, "el dueño no se avisa a sí mismo")

	# Apagar la mecha
	var before: int = inv.get_count("Barril de pólvora")
	var e6 = _barrel(main, Vector3(0, 50, 0), player)
	e6.ignite()
	e6.interact(player)
	check(inv.get_count("Barril de pólvora") == before + 1, "con E se apaga la mecha y se recupera el barril")

	# Hay que equipar el barril para ponerlo
	var avisos: Array = []
	player.builder.notice.connect(func(t): avisos.append(t))
	player.equip("axe")
	var sin_equipar: bool = load("res://scripts/explosive.gd").try_place(player)
	check(sin_equipar == false and avisos.back() == "Equipá el barril de pólvora para ponerlo", "sin equipar el barril no se puede poner", str(avisos))
	player.equip("powder")
	check(player.current_tool == "powder", "el barril se equipa desde la mochila")

	# Equipado y sin apuntar a nada: no pone

	var n: int = inv.get_count("Barril de pólvora")
	var placed: bool = load("res://scripts/explosive.gd").try_place(player)
	check(placed == false or inv.get_count("Barril de pólvora") == n - 1, "try_place no rompe sin objetivo")

	# La mecha corre sola
	var e7 = _barrel(main, Vector3(0, 60, 0), player)
	e7.ignite()
	e7._process(7.0)
	await physics_frame
	check(not is_instance_valid(e7) or e7.is_queued_for_deletion(), "pasada la mecha, explota")

	print("RESULTADO: " + ("TODO BIEN" if _fails == 0 else "%d FALLARON" % _fails))
	quit()
