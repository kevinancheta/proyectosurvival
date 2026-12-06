extends RefCounted
## Registro de objetos, recetas y estaciones. Carga una sola vez los .tres de data/ y permite buscar por id
## ("hacha_piedra") o por nombre ("Hacha de piedra", "Tronco"). Todo es estático: no hay que crear ni registrar nada.
##   var d = Items.get_item("Tronco")      # ItemData (o null si no es un objeto del catálogo, como "Llave de la casa 3")
##   Items.resolve("Tronco")               # "tronco"

const DIR_ITEMS := "res://data/items/"
const DIR_RECIPES := "res://data/recipes/"
const DIR_STATIONS := "res://data/stations/"
const DIR_TECH := "res://data/tech/"

static var _loaded := false
static var _items: Dictionary = {}       # id -> ItemData
static var _names: Dictionary = {}       # nombre (visible o viejo) -> id
static var _recipes: Dictionary = {}     # id de receta -> RecipeData
static var _by_result: Dictionary = {}   # id de objeto -> [recetas que lo fabrican]
static var _stations: Dictionary = {}    # id -> StationData
static var _stages: Dictionary = {}      # número -> TechStage


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	for r in _load_dir(DIR_ITEMS):
		_items[String(r.id)] = r
		_names[String(r.display_name)] = String(r.id)
		for legacy in r.legacy_names:
			_names[String(legacy)] = String(r.id)
	for r in _load_dir(DIR_RECIPES):
		_recipes[String(r.id)] = r
		var res := String(r.result)
		if not _by_result.has(res):
			_by_result[res] = []
		_by_result[res].append(r)
	for r in _load_dir(DIR_STATIONS):
		_stations[String(r.id)] = r
	for r in _load_dir(DIR_TECH):
		_stages[int(r.stage)] = r


## Vuelve a leer todo (para pruebas o cuando se regeneran los datos).
static func reload() -> void:
	_loaded = false
	_items.clear()
	_names.clear()
	_recipes.clear()
	_by_result.clear()
	_stations.clear()
	_stages.clear()
	load_all()


static func _load_dir(dir: String) -> Array:
	var out: Array = []
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for f in files:
		# En un juego exportado los .tres aparecen como ".tres.remap"
		var name := f.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var res = load(dir + name)
		if res != null:
			out.append(res)
	return out


## Traduce un nombre o id al id del catálogo. Si no es del catálogo (por ejemplo "Llave de la casa 3"), lo devuelve igual.
static func resolve(name_or_id: String) -> String:
	load_all()
	if _items.has(name_or_id):
		return name_or_id
	if _names.has(name_or_id):
		return String(_names[name_or_id])
	return name_or_id


static func has_item(name_or_id: String) -> bool:
	load_all()
	return _items.has(resolve(name_or_id))


static func get_item(name_or_id: String):
	load_all()
	return _items.get(resolve(name_or_id))


static func display_name(name_or_id: String) -> String:
	var d = get_item(name_or_id)
	return String(d.display_name) if d != null else name_or_id


static func all_items() -> Array:
	load_all()
	return _items.values()


static func get_recipe(recipe_id: String):
	load_all()
	return _recipes.get(recipe_id)


static func all_recipes() -> Array:
	load_all()
	return _recipes.values()


## Recetas que fabrican un objeto.
static func recipes_for(result_id: String) -> Array:
	load_all()
	return _by_result.get(resolve(result_id), [])


## Recetas activas que se hacen en una estación ("" = a mano), ordenadas por etapa y nombre.
static func recipes_at(station: String, only_enabled: bool = true) -> Array:
	load_all()
	var out: Array = []
	for r in _recipes.values():
		if String(r.station) != station:
			continue
		if only_enabled and not r.enabled:
			continue
		out.append(r)
	out.sort_custom(func(a, b):
		if a.tier != b.tier:
			return a.tier < b.tier
		return display_name(String(a.result)) < display_name(String(b.result)))
	return out


static func get_station(station_id: String):
	load_all()
	return _stations.get(station_id)


static func all_stations() -> Array:
	load_all()
	return _stations.values()


static func get_stage(n: int):
	load_all()
	return _stages.get(n)


## Revisa que los datos estén bien: devuelve una lista de problemas (vacía = todo bien).
static func validate() -> Array:
	load_all()
	var errors: Array = []
	for id in _items:
		var d = _items[id]
		if String(d.id) != id:
			errors.append("el objeto %s tiene un id distinto" % id)
		if d.stack < 1:
			errors.append("%s: stack menor que 1" % id)
		if d.icon != "" and not ResourceLoader.exists("res://assets/icons/%s.png" % d.icon):
			errors.append("%s: falta el ícono %s" % [id, d.icon])
	for rid in _recipes:
		var r = _recipes[rid]
		if not _items.has(String(r.result)):
			errors.append("la receta %s fabrica un objeto que no existe: %s" % [rid, r.result])
		for m in r.materials:
			if not _items.has(String(m)):
				errors.append("la receta %s usa un material que no existe: %s" % [rid, m])
			if int(r.materials[m]) < 1:
				errors.append("la receta %s tiene una cantidad inválida de %s" % [rid, m])
		if String(r.station) != "" and not _stations.has(String(r.station)):
			errors.append("la receta %s usa una estación que no existe: %s" % [rid, r.station])
	for sid in _stations:
		for m in _stations[sid].build_cost:
			if not _items.has(String(m)):
				errors.append("la estación %s usa un material que no existe: %s" % [sid, m])
	return errors
