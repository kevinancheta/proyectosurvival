extends SceneTree
## Prueba del motor de fabricación (a mano) y de la fibra vegetal.
##   godot --headless --path . -s res://tests/crafting_test.gd

const InventoryScript := preload("res://scripts/inventory.gd")
const ServiceScript := preload("res://scripts/crafting/crafting_service.gd")
const Items := preload("res://scripts/crafting/items.gd")
var _fails := 0

func check(ok: bool, name: String, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	var inv = InventoryScript.new()
	var svc = ServiceScript.new()
	svc.inventory = inv
	root.add_child(svc)
	var fin: Array = []
	var fails: Array = []
	svc.finished.connect(func(r): fin.append(String(r.result)))
	svc.failed.connect(func(t): fails.append(t))

	var cuerda = Items.get_recipe("r_cuerda")
	var hacha = Items.get_recipe("r_hacha_piedra")
	check(cuerda != null and hacha != null, "existen las recetas")
	check(not svc.can_craft(cuerda) and svc.missing(cuerda) == {"fibra": 3}, "sin materiales: faltan 3 de fibra", str(svc.missing(cuerda)))
	check(not svc.start(cuerda) and fails == ["Faltan materiales"], "no se puede empezar sin materiales", str(fails))

	# --- cuerda: 3 fibra -> 1 cuerda
	inv.add("Fibra vegetal", 7)
	check(inv.get_count("fibra") == 7, "la fibra vegetal se guarda (nombre del juego -> id)")
	check(svc.can_craft(cuerda) and svc.times_possible(cuerda) == 2, "con 7 de fibra se pueden hacer 2 cuerdas", str(svc.times_possible(cuerda)))
	check(svc.start(cuerda) and svc.is_busy(), "empieza a fabricar")
	check(not svc.start(hacha) and fails.back() == "Ya estás fabricando algo", "no se puede fabricar dos cosas a la vez")
	svc.speed = 100.0
	svc._process(0.1)
	check(not svc.is_busy() and fin == ["cuerda"], "al terminar entrega el resultado", str(fin))
	check(inv.get_count("cuerda") == 1 and inv.get_count("fibra") == 4, "descontó 3 de fibra y dio 1 cuerda", "%d cuerda, %d fibra" % [inv.get_count("cuerda"), inv.get_count("fibra")])

	# --- hacha de piedra: 2 piedra + 2 palo + 1 cuerda
	inv.add("Piedra", 5)
	inv.add("Palo", 1)
	check(not svc.can_craft(hacha) and svc.missing(hacha) == {"palo": 1}, "falta un palo", str(svc.missing(hacha)))
	inv.add("Palo", 1)
	check(svc.start(hacha), "ahora sí")
	svc._process(0.1)
	check(inv.get_count("hacha_piedra") == 1 and inv.get_count("piedra") == 3 and inv.get_count("palo") == 0 and inv.get_count("cuerda") == 0, "fabricó el hacha y gastó los materiales")
	var h = null
	for i in inv.SLOT_COUNT:
		if inv.slot_at(i) != null and inv.slot_at(i)["id"] == "hacha_piedra":
			h = inv.slot_at(i)
	check(h != null and h["dur"] == 60.0 and h["quality"] == 1, "el hacha sale con su durabilidad y calidad común")

	# --- cancelar
	inv.add("Fibra vegetal", 3)
	svc.speed = 1.0
	check(svc.start(cuerda), "empieza de nuevo")
	svc.cancel()
	check(not svc.is_busy() and inv.get_count("fibra") == 7, "cancelar no gasta materiales", str(inv.get_count("fibra")))

	# --- los materiales se gastan mientras se fabrica: falla al final
	check(svc.start(cuerda), "empieza")
	inv.remove("fibra", inv.get_count("fibra"))
	svc.complete()
	check(not svc.is_busy() and fails.back() == "Te faltaron materiales" and inv.get_count("cuerda") == 0, "si desaparecen los materiales, no entrega nada")

	# --- recetas que todavía no están activas
	var espada = Items.get_recipe("r_espada_larga")
	check(espada != null and not espada.enabled and not svc.start(espada) and fails.back() == "Esa receta todavía no está disponible", "una receta inactiva no se puede fabricar")

	# --- mochila llena: el resultado se tira, no se pierde
	var lleno = InventoryScript.new()
	var tirados: Array = []
	lleno.overflow.connect(func(id, n, _q, _d): tirados.append([id, n]))
	var s2 = ServiceScript.new()
	s2.inventory = lleno
	root.add_child(s2)
	s2.speed = 100.0
	for i in lleno.SLOT_COUNT:
		lleno.slots[i] = {"id": "palo", "count": 40, "quality": 1, "dur": -1.0}
	lleno._changed()
	lleno.slots[29] = {"id": "fibra", "count": 3, "quality": 1, "dur": -1.0}
	lleno._changed()
	s2.start(cuerda)
	s2._process(0.1)
	check(lleno.get_count("cuerda") == 1 and lleno.get_count("fibra") == 0, "con la mochila llena, al gastar los materiales hay lugar para el resultado", str(tirados))

	print("RESULTADO: " + ("TODO BIEN" if _fails == 0 else "%d FALLARON" % _fails))
	quit()
