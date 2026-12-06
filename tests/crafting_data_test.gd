extends SceneTree
## Prueba de los datos del sistema de crafteo: todos los .tres cargan y se refieren bien entre sí.
##   godot --headless --path . -s res://tests/crafting_data_test.gd

const Items := preload("res://scripts/crafting/items.gd")
var _fails := 0

func check(ok: bool, name: String, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	Items.reload()
	check(Items.all_items().size() >= 200, "cargan los objetos", str(Items.all_items().size()))
	check(Items.all_recipes().size() >= 150, "cargan las recetas", str(Items.all_recipes().size()))
	check(Items.all_stations().size() >= 15, "cargan las estaciones", str(Items.all_stations().size()))
	check(Items.get_stage(1) != null and Items.get_stage(5) != null, "cargan las cinco etapas")
	var errs := Items.validate()
	check(errs.is_empty(), "los datos son coherentes (referencias, íconos, cantidades)", str(errs.slice(0, 5)))
	# nombres viejos
	check(Items.resolve("Tronco") == "tronco" and Items.resolve("Estaño") == "estano" and Items.resolve("Ganzúa") == "ganzua", "los nombres viejos se traducen")
	check(Items.resolve("Llave de la casa 3") == "Llave de la casa 3" and not Items.has_item("Llave de la casa 3"), "un objeto fuera del catálogo se deja como está")
	var hacha = Items.get_item("hacha_piedra")
	check(hacha != null and hacha.tool_id == "axe" and hacha.durability == 60, "datos de una herramienta", str(hacha.stats if hacha else null))
	check(Items.get_item("Barril de pólvora") != null and Items.get_item("Barril de pólvora").tool_id == "powder", "el barril de pólvora es una herramienta equipable")
	# recetas
	var rs := Items.recipes_for("hacha_piedra")
	check(rs.size() == 1 and rs[0].materials.has("piedra") and rs[0].station == &"", "la receta del hacha de piedra", str(rs[0].materials if rs.size() > 0 else null))
	var manual := Items.recipes_at("")
	var ids := manual.map(func(r): return String(r.result))
	check(ids.has("cuerda") and ids.has("hacha_piedra") and ids.has("pico_piedra"), "recetas activas a mano", str(ids))
	check(not ids.has("espada_larga"), "las recetas de hierro todavía no están activas")
	check(Items.get_station("fragua") != null and Items.get_station("yunque").requires_near.has("fragua"), "el yunque pide la fragua")
	# todo lo que se fabrica a mano usa solo materiales que ya existen en el juego
	var ok_mats := true
	for r in manual:
		for m in r.materials:
			if not Items.get_item(String(m)).implemented:
				ok_mats = false
	check(ok_mats, "las recetas activas solo usan materiales ya implementados")
	print("RESULTADO: " + ("TODO BIEN" if _fails == 0 else "%d FALLARON" % _fails))
	quit()
