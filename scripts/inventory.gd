extends RefCounted
## Mochila del jugador: cuenta cuántos objetos de cada tipo lleva.
## La interfaz de siempre (add, get_count, remove, items, changed) no cambió, así que la recolección,
## la construcción y los cofres siguen funcionando igual. slots() reparte lo que hay en casilleros para dibujarlo.

const ItemDB := preload("res://scripts/item_db.gd")

signal changed

var items: Dictionary = {}


func add(item: String, amount: int = 1) -> void:
	items[item] = get_count(item) + amount
	changed.emit()


func get_count(item: String) -> int:
	return int(items.get(item, 0))


## Saca objetos de la mochila. Devuelve false (y no saca nada) si no alcanzan.
func remove(item: String, amount: int = 1) -> bool:
	if get_count(item) < amount:
		return false
	items[item] = get_count(item) - amount
	if items[item] <= 0:
		items.erase(item)
	changed.emit()
	return true


## Reparte la mochila en casilleros: cada objeto ocupa tantos como haga falta según cuántos entran por casillero
## (ver ItemDB). Devuelve una lista de {"item": nombre, "count": cantidad en ese casillero}, en el orden de ItemDB.
func slots() -> Array:
	var out: Array = []
	var names := items.keys()
	names.sort_custom(_item_less)
	for item in names:
		var left := get_count(item)
		var per := maxi(ItemDB.stack_size(item), 1)
		while left > 0:
			var n := mini(left, per)
			out.append({"item": item, "count": n})
			left -= n
	return out


func _item_less(a: String, b: String) -> bool:
	var oa := ItemDB.order_of(a)
	var ob := ItemDB.order_of(b)
	if oa != ob:
		return oa < ob
	return a < b
