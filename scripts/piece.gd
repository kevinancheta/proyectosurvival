extends Node3D
## Una pieza construida por un jugador, como en Rust: el plano la coloca de paja (100 de vida) y el martillo
## (clic izquierdo) la mejora a madera, piedra y metal. Con el hacha o el pico se destruye.
## Los marcos de puerta y de ventana vienen vacíos: la puerta o ventana (objeto aparte, se va a craftear) se coloca con E,
## se abre y cierra con E, y si está abierta y sin candado se quita (o se cambia por una mejor) con F.

const Catalog := preload("res://scripts/build_catalog.gd")
const PickupScript := preload("res://scripts/pickup.gd")

signal destroyed(piece)

const DAMAGE := {"axe": 15.0, "pickaxe": 8.0}

var id := "floor"
var tier := 0                  # 0 paja, 1 madera, 2 piedra, 3 metal
var key := ""                  # casilla o borde que ocupa (lo usa el Builder)
var level := 0                 # piso en el que está (0 = el de abajo): cada piso es más débil que el de abajo
var built := true
var hp := 1.0
var door_open := false         # la hoja (puerta o ventana) está abierta
var fit_tier := -1             # nivel de la puerta/ventana colocada en el marco (-1 = el marco está vacío)
var leaf_hp := 0.0             # vida de la hoja colocada: se rompe antes que el marco mientras esté cerrada
var has_lock := false          # tiene candado (todavía no hay candados en el juego; ya cuenta para poder quitar la hoja)

var variant := ""             # forma especial (el entrepiso con hueco de escalera es "hole")
var _model: Node3D
var _tween: Tween
var _door_tween: Tween


func setup(piece_id: String, piece_tier: int = 0, piece_variant: String = "") -> void:
	variant = piece_variant
	id = piece_id
	tier = piece_tier
	hp = Catalog.max_hp(id, tier, level)
	_rebuild_model()


func tier_name() -> String:
	return Catalog.TIERS[tier] if Catalog.is_tiered(id) else ""


func can_upgrade() -> bool:
	return Catalog.is_tiered(id) and tier < Catalog.TIERS.size() - 1


func upgrade_cost() -> Dictionary:
	return Catalog.cost(id, tier + 1) if can_upgrade() else {}


func _rebuild_model() -> void:
	if _tween:
		_tween.kill()
	if _door_tween:
		_door_tween.kill()
	if _model:
		remove_child(_model)
		_model.queue_free()
	_model = Catalog.make_model(id, tier, variant)
	add_child(_model)
	var slot: Node3D = _model.get_node_or_null("LeafSlot")
	if slot != null and fit_tier >= 0:
		var leaf := Catalog.make_leaf(id, fit_tier)
		slot.add_child(leaf)
		leaf.rotation.y = _open_angle() if door_open else 0.0
	for body in _model.find_children("*", "StaticBody3D", true, false):
		body.set_meta("piece", self)


func _leaf() -> Node3D:
	return _model.get_node_or_null("LeafSlot/Leaf")


func _open_angle() -> float:
	return -1.75 if id == "door" else -1.5


# --------------------------------------------------------- lo que ve el jugador

func get_prompt(tool_id: String = "axe") -> String:
	var pname: String = Catalog.PIECES[id]["name"]
	if Catalog.is_tiered(id):
		pname += " de " + tier_name().to_lower()
	var lines := PackedStringArray()
	if tool_id == "hammer":
		# El martillo solo mejora.
		if can_upgrade():
			lines.append("Mejorar %s a %s (%s)" % [pname, Catalog.TIERS[tier + 1].to_lower(), Catalog.cost_text(upgrade_cost())])
		elif Catalog.is_tiered(id):
			lines.append("@%s (nivel máximo)" % pname)
		else:
			lines.append("@%s no se mejora" % pname)
	elif tool_id == "axe" or tool_id == "pickaxe":
		if _leaf_shields():
			lines.append("Destruir %s (%d%%)%s" % [Catalog.leaf_item(id, fit_tier), int(100.0 * leaf_hp / leaf_max_hp()), _level_text()])
		else:
			lines.append("Destruir %s (%d%%)%s" % [pname, int(100.0 * hp / Catalog.max_hp(id, tier, level)), _level_text()])
	if Catalog.has_leaf_slot(id):
		var what := "puerta" if id == "door" else "ventana"
		if fit_tier < 0:
			lines.append("@Marco sin %s  ·  [E] Colocar %s (la mejor que tengas)" % [what, what])
		else:
			lines.append("@%s  ·  [E] %s" % [Catalog.leaf_item(id, fit_tier), "Cerrar" if door_open else "Abrir"])
			if has_lock:
				lines.append("@Tiene candado")
			elif door_open:
				lines.append("@[F] Quitar o cambiar por una mejor")
			else:
				lines.append("@Abrila para poder quitarla")
	return "\n".join(lines)


## La hoja colocada y cerrada protege al marco: los golpes le llegan a ella primero.
func _leaf_shields() -> bool:
	return Catalog.has_leaf_slot(id) and fit_tier >= 0 and not door_open


func leaf_max_hp() -> float:
	return Catalog.STRAW_HP * float(Catalog.TIER_HP_MULT[maxi(fit_tier, 0)]) * Catalog.level_factor(level)


## " · piso 3, resistencia 61%" para las piezas de los pisos de arriba; vacío abajo.
func _level_text() -> String:
	if level <= 0:
		return ""
	return "  ·  piso %d, resistencia %d%%" % [level, int(round(100.0 * Catalog.level_factor(level)))]


## Lo llama el jugador en cada golpe con hacha o pico.
func take_hit(_from_pos: Vector3, tool_id: String = "axe") -> void:
	if not DAMAGE.has(tool_id):
		return
	if _leaf_shields():
		leaf_hp -= float(DAMAGE[tool_id])
		if leaf_hp <= 0.001:
			# La puerta o ventana se rompió (no se recupera); el marco queda vacío.
			fit_tier = -1
			door_open = false
			has_lock = false
			_rebuild_model()
		_shake()
		return
	hp -= float(DAMAGE[tool_id])
	if hp <= 0.001:
		_break()
	else:
		_shake()


## Cambia la forma de la pieza (por ejemplo, el entrepiso que se abre cuando hay una escalera debajo).
func set_variant(v: String) -> void:
	if v == variant:
		return
	variant = v
	_rebuild_model()


## La pieza se cae porque se quedó sin soporte (cimiento o pared): suelta la mitad de los materiales.
func collapse() -> void:
	_break()


## Mejora la pieza al siguiente nivel pagando con la mochila. Devuelve "" si salió bien,
## o el motivo si no (para mostrarlo en pantalla).
func try_upgrade(player) -> String:
	if not can_upgrade():
		return "Ya está en el nivel máximo"
	var c := upgrade_cost()
	var lacking := PackedStringArray()
	for item in c:
		if player.inventory.get_count(item) < int(c[item]):
			lacking.append("%d %s" % [int(c[item]) - player.inventory.get_count(item), item])
	if not lacking.is_empty():
		return "Te faltan: " + ", ".join(lacking)
	for item in c:
		player.inventory.remove(item, int(c[item]))
	tier += 1
	hp = Catalog.max_hp(id, tier, level)
	_rebuild_model()
	_pulse()
	return ""


func _break() -> void:
	if _tween:
		_tween.kill()
	# Al romperse devuelve la mitad de lo que cuesta el nivel actual.
	var c := Catalog.cost(id, tier)
	for item in c:
		_drop(item, int(c[item]) / 2)
	if fit_tier >= 0:
		_drop(Catalog.leaf_item(id, fit_tier), 1)   # la puerta o ventana colocada no se pierde
	destroyed.emit(self)
	queue_free()


func _drop(item: String, amount: int) -> void:
	for i in amount:
		var p = PickupScript.new()
		p.item = item
		get_parent().add_child(p)
		p.global_position = global_position + Vector3(randf_range(-0.6, 0.6), 1.2 + i * 0.25, randf_range(-0.6, 0.6))
		p.apply_central_impulse(Vector3(randf_range(-1.0, 1.0), 2.0, randf_range(-1.0, 1.0)))


func _shake() -> void:
	if _tween:
		_tween.kill()
	_model.position = Vector3.ZERO
	_tween = create_tween()
	_tween.tween_property(_model, "position", Vector3(0.05, 0.0, 0.03), 0.04)
	_tween.tween_property(_model, "position", Vector3(-0.05, 0.0, -0.03), 0.06)
	_tween.tween_property(_model, "position", Vector3.ZERO, 0.05)


func _pulse() -> void:
	if _tween:
		_tween.kill()
	_model.scale = Vector3(1.04, 1.04, 1.04)
	_tween = create_tween()
	_tween.tween_property(_model, "scale", Vector3.ONE, 0.18)


# --------------------------------------------------------------- interacción

## La mejor puerta/ventana de la mochila que sea de un nivel más alto que `better_than`. -1 si no hay.
func _best_leaf(player, better_than: int = -1) -> int:
	for t in range(Catalog.TIERS.size() - 1, better_than, -1):
		if player.inventory.get_count(Catalog.leaf_item(id, t)) > 0:
			return t
	return -1


func _set_leaf(t: int) -> void:
	fit_tier = t
	leaf_hp = leaf_max_hp() if t >= 0 else 0.0
	door_open = false
	has_lock = false
	_rebuild_model()
	_pulse()


## Coloca en el marco vacío la mejor puerta/ventana que lleves. Devuelve "" si salió bien o el motivo si no.
func try_fit(player) -> String:
	if not Catalog.has_leaf_slot(id):
		return "Acá no se puede colocar nada"
	if fit_tier >= 0:
		return "Ya tiene %s" % Catalog.leaf_item(id, fit_tier)
	var t := _best_leaf(player)
	if t < 0:
		return "Necesitás %s (se va a craftear)" % ("una puerta" if id == "door" else "una ventana")
	player.inventory.remove(Catalog.leaf_item(id, t), 1)
	_set_leaf(t)
	return ""


## Quita la puerta/ventana colocada (la devuelve a la mochila) o, si llevás una mejor, la cambia por esa.
## Solo se puede con la hoja ABIERTA y sin candado. Devuelve "" si salió bien o el motivo si no.
func try_remove(player) -> String:
	if not Catalog.has_leaf_slot(id) or fit_tier < 0:
		return "No hay nada para quitar"
	if has_lock:
		return "Tiene candado: no se puede quitar"
	if not door_open:
		return "Abrila primero para poder quitarla"
	var old := fit_tier
	var better := _best_leaf(player, old)
	player.inventory.add(Catalog.leaf_item(id, old), 1)
	if better >= 0:
		player.inventory.remove(Catalog.leaf_item(id, better), 1)
	_set_leaf(better)
	return ""


## Tecla E: con el marco vacío coloca la puerta/ventana; con una colocada la abre o la cierra.
## Devuelve un aviso para mostrar en pantalla ("" si no hay).
func interact(player) -> String:
	if not Catalog.has_leaf_slot(id):
		return ""
	if fit_tier < 0:
		return try_fit(player)
	if has_lock and not door_open:
		return "Tiene candado"
	door_open = not door_open
	var leaf := _leaf()
	if leaf != null:
		if _door_tween:
			_door_tween.kill()
		_door_tween = create_tween()
		_door_tween.tween_property(leaf, "rotation:y", _open_angle() if door_open else 0.0, 0.25) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return ""


## Tecla F: quitar la puerta/ventana colocada o cambiarla por una mejor.
func alt_interact(player) -> String:
	return try_remove(player)
