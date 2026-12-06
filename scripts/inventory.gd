extends RefCounted
## Mochila del jugador con casilleros reales.
##   · 30 casilleros: los 6 primeros son la barra rápida (teclas 1 a 6); los otros 24, la mochila.
##   · Cada casillero guarda un objeto, cuántos hay, su calidad y su desgaste: {"id", "count", "quality", "dur"}.
##   · Acciones: mover (con fusión o intercambio), dividir, tirar, equipar.
## La interfaz de siempre no cambió (add, get_count, remove, items, changed), así que la recolección, la construcción,
## los cofres y las casas siguen funcionando igual. Los objetos se guardan por id ("tronco"); los nombres viejos
## ("Tronco") se traducen solos. Si no entra algo, avisa con la señal overflow para que el jugador lo tire al suelo.

const ItemDB := preload("res://scripts/item_db.gd")
const Items := preload("res://scripts/crafting/items.gd")

signal changed
signal selected_changed(index: int)
signal overflow(id: String, count: int, quality: int, durability: float)
signal item_broken(id: String)

const SLOT_COUNT := 30
const HOTBAR_COUNT := 6
const DEFAULT_QUALITY := 1       # 0 rudimentaria, 1 común, 2 buena, 3 superior, 4 excepcional

var slots: Array = []            # SLOT_COUNT entradas: null (vacío) o {"id", "count", "quality", "dur"}
var items: Dictionary = {}       # totales por id: {"tronco": 12, ...}
var selected := 0                # casillero activo de la barra rápida


func _init() -> void:
	slots.resize(SLOT_COUNT)
	slots.fill(null)


# ------------------------------------------------------------------ interfaz de siempre

## Agrega objetos. Devuelve cuántos NO entraron (0 si entró todo; lo que no entra sale por la señal overflow).
func add(item: String, amount: int = 1, quality: int = DEFAULT_QUALITY, durability: float = -2.0) -> int:
	if amount <= 0:
		return 0
	var id := Items.resolve(item)
	var stack := maxi(ItemDB.stack_size(id), 1)
	var dur := ItemDB.default_durability(id) if durability < -1.5 else durability
	if stack > 1:
		dur = -1.0
	var left := amount
	if stack > 1:
		for i in SLOT_COUNT:
			var s = slots[i]
			if s != null and s["id"] == id and int(s["quality"]) == quality and int(s["count"]) < stack:
				var n := mini(left, stack - int(s["count"]))
				s["count"] = int(s["count"]) + n
				left -= n
				if left <= 0:
					break
	var prefer_hotbar := ItemDB.prefers_hotbar(id)
	while left > 0:
		var e := _first_empty(prefer_hotbar)
		if e < 0:
			break
		var n := mini(left, stack)
		slots[e] = {"id": id, "count": n, "quality": quality, "dur": dur}
		left -= n
	_changed()
	if left > 0:
		overflow.emit(id, left, quality, dur)
	return left


func get_count(item: String) -> int:
	return int(items.get(Items.resolve(item), 0))


## Saca objetos de la mochila (primero de la mochila, después de la barra rápida).
## Devuelve false (y no saca nada) si no alcanzan.
func remove(item: String, amount: int = 1) -> bool:
	var id := Items.resolve(item)
	if get_count(id) < amount:
		return false
	var left := amount
	var order: Array = range(SLOT_COUNT - 1, HOTBAR_COUNT - 1, -1) + range(HOTBAR_COUNT - 1, -1, -1)
	for i in order:
		var s = slots[i]
		if s == null or s["id"] != id:
			continue
		var n := mini(left, int(s["count"]))
		s["count"] = int(s["count"]) - n
		if int(s["count"]) <= 0:
			slots[i] = null
		left -= n
		if left <= 0:
			break
	_changed()
	return true


## Lista simple de lo que hay, para quien solo necesita saber qué lleva: [{"item": id, "count": n}].
func slots_list() -> Array:
	var out: Array = []
	for s in slots:
		if s != null:
			out.append({"item": s["id"], "count": s["count"]})
	return out


# ------------------------------------------------------------------ acciones sobre casilleros

func slot_at(i: int):
	return slots[i] if i >= 0 and i < SLOT_COUNT else null


func is_empty_slot(i: int) -> bool:
	return slot_at(i) == null


## Mueve el contenido de un casillero a otro. Vacío: lo deja ahí. Mismo objeto apilable: se suman hasta el máximo.
## Otro objeto: se intercambian.
func move(from: int, to: int) -> bool:
	if from == to or from < 0 or to < 0 or from >= SLOT_COUNT or to >= SLOT_COUNT:
		return false
	var a = slots[from]
	if a == null:
		return false
	var b = slots[to]
	if b == null:
		slots[to] = a
		slots[from] = null
	elif _same(a, b):
		var stack := maxi(ItemDB.stack_size(a["id"]), 1)
		var n := mini(int(a["count"]), stack - int(b["count"]))
		if n <= 0:
			slots[to] = a
			slots[from] = b       # el destino está lleno: se intercambian
		else:
			b["count"] = int(b["count"]) + n
			a["count"] = int(a["count"]) - n
			if int(a["count"]) <= 0:
				slots[from] = null
	else:
		slots[to] = a
		slots[from] = b
	_changed()
	return true


## Divide un casillero: saca "amount" y lo pone en un casillero vacío. Devuelve el casillero nuevo, o -1 si no se pudo
## (no es apilable, no alcanza la cantidad o no hay lugar).
func split(i: int, amount: int) -> int:
	var s = slot_at(i)
	if s == null or amount < 1 or amount >= int(s["count"]):
		return -1
	var e := _first_empty(i < HOTBAR_COUNT)
	if e < 0:
		return -1
	s["count"] = int(s["count"]) - amount
	slots[e] = {"id": s["id"], "count": amount, "quality": s["quality"], "dur": s["dur"]}
	_changed()
	return e


## Saca "amount" de un casillero (todo si amount < 0) y lo devuelve; quien llama lo tira al mundo.
## Devuelve {} si no hay nada.
func take(i: int, amount: int = -1) -> Dictionary:
	var s = slot_at(i)
	if s == null:
		return {}
	var n: int = int(s["count"]) if amount < 0 else mini(amount, int(s["count"]))
	var out := {"id": s["id"], "count": n, "quality": s["quality"], "dur": s["dur"]}
	s["count"] = int(s["count"]) - n
	if int(s["count"]) <= 0:
		slots[i] = null
	_changed()
	return out


## Elige el casillero activo de la barra rápida.
func select(i: int) -> void:
	if i < 0 or i >= HOTBAR_COUNT:
		return
	selected = i
	selected_changed.emit(i)


func selected_item() -> Dictionary:
	var s = slots[selected]
	return s if s != null else {}


## Equipar: en la barra rápida, la elige; en la mochila, la cambia de lugar con el casillero activo y la elige.
## Solo se equipan herramientas y armas (lo que tiene tool_id). Devuelve true si quedó equipado.
func equip(i: int) -> bool:
	var s = slot_at(i)
	if s == null or not ItemDB.is_equipable(s["id"]):
		return false
	if i >= HOTBAR_COUNT:
		move(i, selected)
	else:
		select(i)
	return true


## Gasta durabilidad del objeto equipado. Si llega a 0, se rompe y desaparece. Devuelve true si se rompió.
func wear_selected(amount: float = 1.0) -> bool:
	var s = slots[selected]
	if s == null or float(s["dur"]) < 0.0:
		return false
	s["dur"] = float(s["dur"]) - amount
	if float(s["dur"]) <= 0.0:
		var id: String = s["id"]
		slots[selected] = null
		_changed()
		item_broken.emit(id)
		return true
	changed.emit()
	return false


# ------------------------------------------------------------------ internos

func _first_empty(prefer_hotbar: bool = false) -> int:
	var order: Array = range(0, SLOT_COUNT) if prefer_hotbar else range(HOTBAR_COUNT, SLOT_COUNT) + range(0, HOTBAR_COUNT)
	for i in order:
		if slots[i] == null:
			return i
	return -1


static func _same(a: Dictionary, b: Dictionary) -> bool:
	return a["id"] == b["id"] and int(a["quality"]) == int(b["quality"]) and is_equal_approx(float(a["dur"]), float(b["dur"])) \
		and ItemDB.stack_size(a["id"]) > 1


func _changed() -> void:
	items.clear()
	for s in slots:
		if s != null:
			items[s["id"]] = int(items.get(s["id"], 0)) + int(s["count"])
	changed.emit()
