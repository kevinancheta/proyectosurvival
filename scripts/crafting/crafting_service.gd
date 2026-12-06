extends Node
## Motor de fabricación. Verifica los materiales, cuenta el tiempo de la receta, y al terminar descuenta los
## materiales y entrega el resultado. Cuelga de la interfaz (o del jugador); trabaja sobre una mochila (inventory.gd).
## Nunca dibuja nada: avisa con señales (progress, finished, failed) y la interfaz hace el resto.

const Items := preload("res://scripts/crafting/items.gd")
const ItemDB := preload("res://scripts/item_db.gd")

signal progress(fraction: float)
signal finished(recipe)
signal failed(text: String)

var inventory                 # la mochila del jugador
var speed := 1.0              # 2.0 = el doble de rápido (las pruebas lo usan para no esperar)
var current = null            # receta en curso (RecipeData) o null
var _t := 0.0


## Qué materiales faltan para la receta: {id: cuánto falta}. Vacío = se puede hacer.
func missing(recipe) -> Dictionary:
	var out := {}
	for m in recipe.materials:
		var need := int(recipe.materials[m])
		var have: int = inventory.get_count(String(m))
		if have < need:
			out[String(m)] = need - have
	return out


func can_craft(recipe) -> bool:
	return recipe != null and recipe.enabled and missing(recipe).is_empty()


func is_busy() -> bool:
	return current != null


## Empieza a fabricar. Devuelve false (y avisa con failed) si no se puede.
func start(recipe) -> bool:
	if current != null:
		failed.emit("Ya estás fabricando algo")
		return false
	if recipe == null or not recipe.enabled:
		failed.emit("Esa receta todavía no está disponible")
		return false
	if not missing(recipe).is_empty():
		failed.emit("Faltan materiales")
		return false
	current = recipe
	_t = 0.0
	set_process(true)
	progress.emit(0.0)
	return true


func cancel() -> void:
	if current == null:
		return
	current = null
	_t = 0.0
	set_process(false)
	progress.emit(0.0)


func _process(delta: float) -> void:
	if current == null:
		set_process(false)
		return
	_t += delta * speed
	var total := maxf(float(current.time), 0.01)
	progress.emit(minf(_t / total, 1.0))
	if _t >= total:
		complete()


## Termina ya la fabricación en curso: descuenta los materiales y entrega el resultado.
func complete() -> bool:
	var r = current
	current = null
	_t = 0.0
	set_process(false)
	if r == null:
		return false
	if not missing(r).is_empty():       # mientras tanto se gastaron o tiraron los materiales
		failed.emit("Te faltaron materiales")
		progress.emit(0.0)
		return false
	for m in r.materials:
		inventory.remove(String(m), int(r.materials[m]))
	inventory.add(String(r.result), int(r.result_count))   # si no entra, la mochila lo tira al suelo
	progress.emit(0.0)
	finished.emit(r)
	return true


## Cuántas veces se puede fabricar con lo que hay en la mochila.
func times_possible(recipe) -> int:
	var n := 999999
	for m in recipe.materials:
		n = mini(n, int(inventory.get_count(String(m)) / int(recipe.materials[m])))
	return 0 if n == 999999 else n
