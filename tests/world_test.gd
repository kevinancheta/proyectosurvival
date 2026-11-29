extends SceneTree
## Prueba el mapa del mundo: regiones, relieve, costa, terreno en chunks y reparto de recursos.
##   godot --headless --path . -s res://tests/world_test.gd

const WM := preload("res://scripts/world_map.gd")
var _fails := 0


func _check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	# --- el diseño del mapa (sin cargar la escena)
	_check("el mundo mide 2 x 2 km", WM.WORLD_SIZE == 2000.0)
	_check("misma altura dos veces (sin azar)", WM.height(123.0, -456.0) == WM.height(123.0, -456.0))
	_check("capital en las Llanuras Reales", WM.region_at(125.0, -130.0) == "llanuras_reales")
	_check("aldea en las Llanuras Reales", WM.region_at(70.0, 35.0) == "llanuras_reales")
	_check("oeste: gran bosque", WM.region_at(-600.0, 50.0) == "bosque_oeste")
	_check("este: pinar", WM.region_at(640.0, 110.0) == "bosque_este")
	_check("sureste: marisma", WM.region_at(560.0, 610.0) == "marisma")
	_check("noreste: tierras baldías", WM.region_at(640.0, -470.0) == "baldias")
	_check("norte: cordillera", WM.region_at(-300.0, -930.0) == "cordillera_norte")
	_check("sur: costa", WM.region_at(-300.0, 900.0) == "costa_sur")
	_check("bordes: sierras", WM.region_at(-960.0, 0.0) == "montanas_borde")

	var peak := -1e9
	for i in 40:
		peak = maxf(peak, WM.height(-900.0 + i * 45.0, -930.0))
	_check("la cordillera supera la línea de nieve", peak > WM.SNOW_LINE + 20.0, "cumbre %.0f m" % peak)
	_check("la costa baja bajo el nivel del mar", WM.height(-300.0, 960.0) < WM.SEA_LEVEL - 5.0)
	_check("hay paso de montaña para el camino real", WM.height(120.0, -880.0) < WM.height(-300.0, -880.0) - 20.0,
		"%.0f m contra %.0f m" % [WM.height(120.0, -880.0), WM.height(-300.0, -880.0)])
	var wet := 0
	for j in 40:
		for i in 40:
			var x := -850.0 + i * 42.0
			var z := -600.0 + j * 30.0
			if z < WM.coast_start(x) - 60.0 and WM.height(x, z) < WM.SEA_LEVEL and not WM.is_water(x, z):
				wet += 1
	_check("tierra adentro nunca queda bajo el agua (salvo ríos y lagos)", wet == 0, str(wet))

	# --- el mundo cargado
	var t0 := Time.get_ticks_msec()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame   # la escena se arma en este primer frame
	var load_ms := Time.get_ticks_msec() - t0
	await physics_frame
	_check("carga en menos de 40 s", load_ms < 40000, "%.1f s" % (load_ms / 1000.0))
	var terrain = main.get_node("Terrain")
	_check("terreno en 400 chunks de 100 m", terrain.get_child_count() == 400, str(terrain.get_child_count()))
	_check("existe el mar", main.get_node_or_null("Sea") != null)
	_check("existen los bordes del mundo", main.get_node_or_null("BorderNorth") != null and main.get_node_or_null("BorderEast") != null)

	var player = main.get_node("Player")
	var ph: float = main.height_at(player.global_position.x, player.global_position.z)
	_check("el jugador aparece en tierra firme", ph > WM.SEA_LEVEL + 2.0 and absf(player.global_position.y - ph) < 4.0, "h=%.1f" % ph)

	# La altura calculada coincide con la superficie real (la malla que se pisa)
	var space = main.get_world_3d().direct_space_state
	var worst := 0.0
	var tested := 0
	for k in 60:
		var x := -880.0 + fmod(k * 197.3, 1760.0)
		var z := -880.0 + fmod(k * 311.7, 1700.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -100.0, z), 1)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			continue
		tested += 1
		worst = maxf(worst, absf(hit["position"].y - main.height_at(x, z)))
	_check("height_at coincide con la malla", tested > 40 and worst < 0.05, "peor error %.3f m en %d puntos" % [worst, tested])

	# Vegetación y rocas por región
	var trees := {}
	var rocks := 0
	var ore := 0
	var drowned := 0
	var high := 0
	for h in get_nodes_in_group("harvestables"):
		var p: Vector3 = h.global_position
		if h.kind == "tree":
			var id := WM.region_at(p.x, p.z)
			trees[id] = int(trees.get(id, 0)) + 1
			if p.y < WM.SEA_LEVEL + 0.5:
				drowned += 1
			if p.y > 130.0:
				high += 1
		elif h.kind == "rock":
			rocks += 1
			if h.ore_drops > 0:
				ore += 1
	var total := 0
	for id in trees:
		total += int(trees[id])
	_check("hay miles de árboles", total > 1500, str(trees))
	_check("el bosque oeste tiene más árboles que las llanuras", int(trees.get("bosque_oeste", 0)) > 3 * int(trees.get("llanuras_reales", 0)))
	_check("casi no hay árboles en las baldías", int(trees.get("baldias", 0)) < int(trees.get("bosque_este", 0)) / 4)
	_check("ningún árbol bajo el agua ni sobre la nieve", drowned == 0 and high == 0)
	_check("hay rocas con mineral", rocks > 300 and ore > 60, "%d rocas, %d con mineral" % [rocks, ore])

	print("\n" + ("TODO BIEN" if _fails == 0 else "FALLARON %d" % _fails))
	quit(1 if _fails > 0 else 0)
