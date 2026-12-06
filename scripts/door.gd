extends Node3D
## Puerta de una casa de la aldea: gira sobre su bisagra, tiene un candado antiguo, vida y estado.
## Se maneja con el protocolo del jugador: get_prompt / interact (tecla E) / take_hit (golpes).
## - Casa libre: puerta comunal. Se abre y se cierra, pero no se puede romper ni trabar.
## - Casa alquilada: lleva candado. El inquilino la cierra con llave; los demás pueden forzarla con el hacha
##   (la rompen) o abrirla con ganzúa (mantener E, tarda y la ganzúa se puede romper).

const MeshBuilder := preload("res://scripts/mesh_builder.gd")
const PickupScript := preload("res://scripts/pickup.gd")

const OPEN_ANGLE := 1.75
const DOOR_HP := 3000.0               # una puerta reforzada: con el hacha lleva casi 2 minutos de golpes
const AXE_DAMAGE := 15.0               # el hacha casi no la arañe: está hecha para talar, no para tirar puertas
const PICKAXE_DAMAGE := 5.0
const PICK_TIME := 15.0                # segundos con la ganzúa
const WOOD_COLOR := Color(0.40, 0.29, 0.18)
const IRON_COLOR := Color(0.16, 0.16, 0.18)

var house_id := 0
var manager                            # PropertyManager
var door_w := 1.2
var door_h := 2.3
var hp := DOOR_HP
var is_open := true
var locked := false
var broken := false
var has_lock := false
var pick_break_chance := 0.06          # probabilidad por segundo de que se rompa la ganzúa

var _pivot: Node3D
var _padlock: Node3D
var _body: StaticBody3D
var _tween: Tween
var _picker = null
var _pick_t := 0.0
var _break_t := 0.0


## Arma la puerta. Este nodo va en la bisagra (a la derecha del hueco); la hoja cuelga hacia la izquierda.
func setup(w: float, h: float) -> void:
	door_w = w
	door_h = h
	add_to_group("doors")
	var leaf_w := w - 0.12
	var leaf_h := h - 0.12
	var cx := -(w - 0.1) * 0.5

	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)

	var b := MeshBuilder.new(house_id * 31 + 7)
	b.box(Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.0)), Vector3(leaf_w, leaf_h, 0.06), WOOD_COLOR.lightened(0.02), false, MeshBuilder.K_PLANKS, 1)
	for sy in [-0.62, 0.62]:
		var y: float = sy
		b.box(Transform3D(Basis.IDENTITY, Vector3(cx, y, 0.04)), Vector3(leaf_w - 0.02, 0.09, 0.03), IRON_COLOR, false, MeshBuilder.K_IRON)
		b.box(Transform3D(Basis.IDENTITY, Vector3(cx + leaf_w * 0.5 - 0.02, y, 0.05)), Vector3(0.1, 0.14, 0.04), IRON_COLOR, false, MeshBuilder.K_IRON)
	b.log_x(Transform3D(Basis.IDENTITY, Vector3(cx - leaf_w * 0.5 + 0.2, -0.05, 0.085)), 0.09, 0.022, IRON_COLOR, 6, true, MeshBuilder.K_IRON)   # tirador
	_pivot.add_child(b.build("Hoja"))

	# Candado antiguo (de resorte, con forma de barril) colgando de un cerrojo en el borde libre
	_padlock = _build_padlock(Vector3(cx - leaf_w * 0.5 + 0.17, -0.12, 0.075))
	_pivot.add_child(_padlock)
	_padlock.visible = false

	# Cuerpo con colisión: sigue a la hoja
	_body = StaticBody3D.new()
	_body.name = "Cuerpo"
	_body.set_meta("piece", self)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(leaf_w, leaf_h, 0.1)
	cs.shape = box
	cs.position = Vector3(cx, 0.0, 0.0)
	_body.add_child(cs)
	_pivot.add_child(_body)

	_pivot.rotation.y = OPEN_ANGLE if is_open else 0.0


func _build_padlock(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var b := MeshBuilder.new(house_id * 17 + 3)
	var iron := IRON_COLOR.lightened(0.05)
	# Cerrojo (hembra) clavado a la hoja
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, -0.01)), Vector3(0.2, 0.07, 0.02), iron, false, MeshBuilder.K_IRON)
	# Cuerpo en forma de barril, con dos aros
	b.log_x(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.02)), 0.15, 0.052, iron, 8, true, MeshBuilder.K_IRON)
	for ax in [-0.062, 0.062]:
		var x: float = ax
		b.log_x(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.02)), 0.014, 0.06, iron.darkened(0.15), 8, true, MeshBuilder.K_IRON)
	# Grillete en U que pasa por el cerrojo
	for gx in [-0.045, 0.045]:
		var x2: float = gx
		b.box(Transform3D(Basis.IDENTITY, Vector3(x2, 0.07, 0.02)), Vector3(0.014, 0.09, 0.014), iron, false, MeshBuilder.K_IRON)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.02)), Vector3(0.104, 0.016, 0.016), iron, false, MeshBuilder.K_IRON)
	# Ojo de la llave
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.005, 0.076)), Vector3(0.016, 0.03, 0.01), Color(0.02, 0.02, 0.02), false)
	root.add_child(b.build("Candado"))
	root.scale = Vector3.ONE * 1.6   # un candado antiguo es grande: que se vea de lejos
	return root


# ------------------------------------------------------------------ protocolo del jugador

func _player():
	return get_tree().get_first_node_in_group("player")


func _free() -> bool:
	return manager == null or manager.is_free(house_id)


func get_prompt(_tool_id: String = "axe") -> String:
	if _free():
		return "\n[E] %s la puerta" % ("Cerrar" if is_open else "Abrir")
	if broken:
		return "\n@La puerta está destruida"
	var pl = _player()
	var key: bool = pl != null and manager.has_key(house_id, pl)
	var state := ""
	if hp < DOOR_HP:
		state = "\n@Estado de la puerta: %d%%" % int(ceil(hp / DOOR_HP * 100.0))
	if is_open:
		return "Romper la puerta\n[E] %s%s" % ["Cerrar con llave" if key else "Cerrar", state]
	if not locked:
		return "Romper la puerta\n[E] Abrir" + state
	if key:
		return "Romper la puerta\n[E] Abrir con la llave" + state
	if _picker != null:
		return "Romper la puerta\n@Forzando la cerradura… %d%%" % int(_pick_t / PICK_TIME * 100.0)
	if pl != null and pl.inventory.get_count("Ganzúa") > 0:
		if pl.current_tool != "lockpick":
			return "Romper la puerta\n@Equipá la ganzúa para abrir la cerradura" + state
		return "Romper la puerta\n[E] Mantener: usar ganzúa" + state
	return "Romper la puerta\n@Cerrada con candado" + state


func interact(player) -> void:
	if broken:
		return
	if _free():
		if is_open:
			_close(player)
		else:
			_open()
		return
	var key: bool = manager.has_key(house_id, player)
	if is_open:
		_close(player)
		if not is_open and key:
			locked = true
			_notice(player, "Cerraste con llave")
	elif not locked:
		_open()
	elif key:
		locked = false
		_open()
	elif player.inventory.get_count("Ganzúa") > 0 and player.current_tool == "lockpick":
		start_pick(player)
	elif player.inventory.get_count("Ganzúa") > 0:
		_notice(player, "Equipá la ganzúa para abrir la cerradura")
	else:
		_notice(player, "Está cerrada con candado")


## Golpes con el hacha o el pico (muy poco daño: ver las constantes). Las casas libres no se rompen.
func take_hit(_from: Vector3, tool_id: String = "axe") -> void:
	var pl = _player()
	if broken:
		return
	if _free():
		if pl != null:
			_notice(pl, "Es la puerta comunal: no se puede romper")
		return
	var dmg := AXE_DAMAGE if tool_id == "axe" else (PICKAXE_DAMAGE if tool_id == "pickaxe" else 0.0)
	if dmg <= 0.0:
		return
	if pl != null:
		manager.report_intrusion(house_id, "golpes", manager.player_id(pl))
	hp -= dmg
	_wobble()
	if hp <= 0.0:
		_break()


## Dónde está el centro de la hoja (para medir qué tan cerca explotó algo).
func blast_point() -> Vector3:
	return to_global(Vector3(-door_w * 0.5, 0.0, 0.0))


## Daño de una explosión (ver explosive.gd). Las casas libres no sufren daño.
func take_explosion(damage: float, attacker_id: String = "") -> void:
	if broken or _free() or damage <= 0.0:
		return
	manager.report_intrusion(house_id, "explosión", attacker_id)
	hp -= damage
	_wobble()
	if hp <= 0.0:
		_break()


# ------------------------------------------------------------------ estados

func _open() -> void:
	is_open = true
	_swing(OPEN_ANGLE)


## Cierra la puerta, salvo que haya alguien parado en el paso.
func _close(player) -> void:
	var p: Vector3 = to_local(player.global_position)
	if p.x > -door_w - 0.3 and p.x < 0.5 and absf(p.z) < 0.8:
		_notice(player, "Hay alguien en el paso")
		return
	is_open = false
	_swing(0.0)


func _swing(angle: float) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		_pivot.rotation.y = angle
		return
	_tween = create_tween()
	_tween.tween_property(_pivot, "rotation:y", angle, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _wobble() -> void:
	if not is_inside_tree():
		return
	var base := 0.0 if not is_open else OPEN_ANGLE
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_pivot, "rotation:y", base + 0.045, 0.05)
	_tween.tween_property(_pivot, "rotation:y", base - 0.03, 0.06)
	_tween.tween_property(_pivot, "rotation:y", base, 0.06)


func _break() -> void:
	broken = true
	locked = false
	cancel_pick()
	_pivot.visible = false
	_body.collision_layer = 0
	_body.collision_mask = 0
	# Tablones sueltos
	if is_inside_tree():
		for i in 3:
			var p = PickupScript.new()
			p.item = "Tronco"
			p.wood_color = WOOD_COLOR.lightened(0.08)
			p.log_radius = 0.09
			get_parent().add_child(p)
			p.global_position = global_position + global_transform.basis * Vector3(-door_w * 0.5 + i * 0.25, 0.8 + i * 0.2, 0.5)
			p.apply_central_impulse(global_transform.basis * Vector3(randf_range(-1.0, 1.0), 1.5, randf_range(0.5, 2.0)))
		var pl = _player()
		if pl != null:
			_notice(pl, "¡La puerta se rompió!")


## El inquilino la repone (ver PropertyManager.repair): queda entera, cerrada y con llave.
func repair() -> void:
	broken = false
	hp = DOOR_HP
	_pivot.visible = true
	_body.collision_layer = 1
	_body.collision_mask = 1
	is_open = false
	locked = true
	_pivot.rotation.y = 0.0


## Alquilaron la casa: se cuelga el candado y la puerta queda cerrada con llave.
func on_rented() -> void:
	has_lock = true
	_padlock.visible = true
	hp = DOOR_HP
	broken = false
	_pivot.visible = true
	_body.collision_layer = 1
	_body.collision_mask = 1
	is_open = false
	locked = true
	_swing(0.0)


## Venció el alquiler: vuelve a ser la puerta comunal, abierta y sin candado.
func on_released() -> void:
	has_lock = false
	_padlock.visible = false
	cancel_pick()
	hp = DOOR_HP
	broken = false
	_pivot.visible = true
	_body.collision_layer = 1
	_body.collision_mask = 1
	locked = false
	is_open = true
	_swing(OPEN_ANGLE)


# ------------------------------------------------------------------ ganzúa

func start_pick(player) -> void:
	_picker = player
	_pick_t = 0.0
	_break_t = 0.0
	manager.report_intrusion(house_id, "ganzúa", manager.player_id(player))
	set_process(true)
	_notice(player, "Mantené E para forzar la cerradura")


func cancel_pick() -> void:
	_picker = null
	_pick_t = 0.0
	set_process(false)


## Avanza la ganzúa "delta" segundos. Devuelve true cuando la cerradura cede. (Lo llama _process; los tests también.)
func advance_pick(delta: float) -> bool:
	if _picker == null:
		return false
	_pick_t += delta
	_break_t += delta
	while _break_t >= 1.0:
		_break_t -= 1.0
		if randf() < pick_break_chance:
			_picker.inventory.remove("Ganzúa", 1)
			_notice(_picker, "Se rompió la ganzúa")
			cancel_pick()
			return false
	if _pick_t >= PICK_TIME:
		var pl = _picker
		cancel_pick()
		locked = false
		_notice(pl, "Cerradura forzada")
		_open()
		return true
	return false


func _process(delta: float) -> void:
	if _picker == null:
		set_process(false)
		return
	# Hay que seguir mirando la puerta y manteniendo E
	var hit: Dictionary = _picker._cast()
	var still := false
	if not hit.is_empty():
		still = _picker._target_of(hit["collider"]) == self
	if not still or not Input.is_key_pressed(KEY_E) or _picker.current_tool != "lockpick":
		cancel_pick()
		return
	advance_pick(delta)


func _notice(player, text: String) -> void:
	if player != null and player.builder != null:
		player.builder.notice.emit(text)
