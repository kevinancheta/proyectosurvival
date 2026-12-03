extends CharacterBody3D
## Carreta tirada por un caballo. Tres zonas para interactuar:
## asiento -> subir a manejarla
## caja -> guardar todo / sacar todo
## varas -> enganchar un caballo domado que esté cerca
## Capa de colisión 64: el jugador y los golpes la ven.
## Las carretas de la aldea están A LA VENTA (sin caballo): al comprarla pasa a ser tuya (ver stable_manager.gd).

const CartFactory := preload("res://scripts/cart_factory.gd")

const GRAVITY := 20.0
const WALK_SPEED := 5.2
const GALLOP_SPEED := 9.5
const REVERSE_SPEED := 1.6
const ACCEL := 2.0
const BRAKE := 5.0
const TURN_RATE := 1.15
const SEAT_DROP := 0.85
const HITCH_RANGE := 14.0
const WHEEL_RADIUS := 0.545

var horse = null
var driver = null
var store: Dictionary = {}
var forward_speed: float = 0.0
var gallop: bool = false
var steer_visual: float = 0.0
var slope: float = 0.0
var exit_text: String = "Bajar de la carreta"
var for_sale: bool = true                # a la venta: hay que comprarla antes de usarla
var price: int = 80                      # monedas
var owner_id: String = ""                # dueño (cuando se compra)

var _visual: Node3D
var _wheels: Array = []
var _seat: Node3D
var _anchor: Node3D
var _wheel_angle: float = 0.0
var _sign: Label3D
var _wild_near: bool = false


class Part extends RefCounted:
	var cart
	var kind: String = ""

	func get_prompt(_tool_id: String = "axe") -> String:
		return cart.part_prompt(kind)

	func interact(player) -> void:
		cart.part_interact(kind, player)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(40.0)

	_visual = CartFactory.make()
	add_child(_visual)

	_wheels = _visual.get_meta("wheels")
	_seat = _visual.get_meta("seat")

	_anchor = Node3D.new()
	_anchor.name = "HorseAnchor"
	_anchor.position = CartFactory.HORSE_ANCHOR
	add_child(_anchor)

	# Colisiones de ruedas y caja de carga.
	for sx in [-CartFactory.TRACK + 0.04, CartFactory.TRACK - 0.04]:
		var s := SphereShape3D.new()
		s.radius = WHEEL_RADIUS
		_add_shape(s, Vector3(sx, WHEEL_RADIUS, 0.0))

	var b := BoxShape3D.new()
	b.size = Vector3(1.3, 0.4, 2.3)
	_add_shape(b, Vector3(0.0, 1.05, 0.25))

	# Zonas de interacción.
	_add_part("seat", Vector3(1.4, 0.7, 0.7), Vector3(0.0, 1.3, -0.65))
	_add_part("bed", Vector3(1.55, 0.75, 2.0), Vector3(0.0, 1.15, 0.5))
	_add_part("hitch", Vector3(1.3, 0.5, 2.0), Vector3(0.0, 1.0, -2.0))

	add_to_group("carts")

	# Sin el registro de dueños no se puede comprar: queda de uso libre.
	if _mgr() == null:
		for_sale = false

	# Cartel flotante con el precio
	_sign = Label3D.new()
	_sign.position = Vector3(0.0, 2.35, 0.2)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.pixel_size = 0.006
	_sign.font_size = 36
	_sign.outline_size = 10
	_sign.modulate = Color(0.97, 0.93, 0.8)
	_sign.outline_modulate = Color(0.1, 0.06, 0.02)
	add_child(_sign)
	refresh_sign()


func _add_shape(shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	add_child(cs)


func _add_part(kind: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 64
	body.collision_mask = 0

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)

	var part := Part.new()
	part.cart = self
	part.kind = kind

	body.set_meta("piece", part)
	add_child(body)


# ------------------------------------------------------------
# INTERACCIÓN

func part_prompt(kind: String) -> String:
	if for_sale:
		return "@[E] Comprar la carreta (%d monedas)" % price

	if not _can_use():
		return "@Carreta de otro jugador"

	match kind:
		"seat":
			if horse == null:
				return "@Falta enganchar un caballo para manejar la carreta"
			if driver != null:
				return ""
			return "@[E] Subir a la carreta"

		"bed":
			return "@[E] Guardar todo / sacar todo  (%s)" % _store_text()

		"hitch":
			if horse != null:
				return ""

			var h = _nearest_free_horse()

			if h == null:
				if _wild_near:
					return "@Ese caballo es salvaje: primero hay que domarlo"

				return "@No hay ningún caballo domado cerca para enganchar"

			return "@[E] Enganchar caballo " + h.coat_label()

	return ""


func part_interact(kind: String, player) -> void:
	var mgr = _mgr()

	if for_sale:
		if mgr != null:
			var problem: String = mgr.buy_cart(self, player)

			if problem != "" and player.builder != null:
				player.builder.notice.emit(problem)

		return

	if mgr != null and not mgr.can_use_cart(self, player):
		if player.builder != null:
			player.builder.notice.emit("Esa carreta es de otro jugador")

		return

	match kind:
		"seat":
			if horse != null and driver == null and player.mount == null:
				player.mount_horse(self)

		"bed":
			_toggle_store(player)

		"hitch":
			if horse == null:
				var h = _nearest_free_horse()
				if h != null:
					hitch_horse(h)


func _store_text() -> String:
	if store.is_empty():
		return "vacía"

	var parts := PackedStringArray()

	for item in store:
		parts.append("%s ×%d" % [item, store[item]])

	return ", ".join(parts)


## Con la mochila vacía saca todo; si tiene objetos guarda todo.

func _toggle_store(player) -> void:
	if player.inventory.items.is_empty():
		for item in store.keys():
			player.collect(item, int(store[item]))

		store.clear()
	else:
		for item in player.inventory.items.keys():
			var n: int = player.inventory.get_count(item)
			player.inventory.remove(item, n)
			store[item] = int(store.get(item, 0)) + n


## Busca el caballo libre y domado más cercano (de la aldea o tuyo). Si hay uno salvaje a tiro, lo anota en _wild_near.

func _nearest_free_horse():
	_wild_near = false

	var mgr = _mgr()
	var pl = get_tree().get_first_node_in_group("player")
	var best = null
	var best_d: float = HITCH_RANGE

	for h in get_tree().get_nodes_in_group("horses"):
		if h.rider != null or h.hitch != null:
			continue

		var d: float = h.global_position.distance_to(_anchor.global_position)

		if d >= best_d:
			continue

		if not h.tamed:
			_wild_near = true
			continue

		if mgr != null and pl != null and not mgr.can_use_horse(h, pl):
			continue

		best = h
		best_d = d

	return best


func _mgr():
	return get_tree().get_first_node_in_group("stable_manager")


func _can_use() -> bool:
	var mgr = _mgr()
	var pl = get_tree().get_first_node_in_group("player")

	return mgr == null or pl == null or mgr.can_use_cart(self, pl)


## Actualiza el cartel de precio (se oculta cuando la carreta ya tiene dueño).

func refresh_sign() -> void:
	if _sign == null:
		return

	_sign.visible = for_sale
	_sign.text = "SE VENDE\n%d monedas" % price


## Engancha un caballo.

func hitch_horse(h) -> void:
	if horse != null:
		return

	horse = h
	h.set_hitched(self)
	h.follow_cart(0.0, self)


## Desengancha el caballo.

func unhitch() -> void:
	if horse == null or driver != null:
		return

	var h = horse
	horse = null
	forward_speed = 0.0

	h.clear_hitched()


## El jugador sube a manejar.

func set_rider(player) -> void:
	driver = player


func clear_rider() -> void:
	driver = null


## Posición para bajar por el lado izquierdo.

func get_dismount_position() -> Vector3:
	return global_position + global_transform.basis * Vector3(-1.5, 0.6, 0.2)


func get_horse_anchor() -> Vector3:
	return _anchor.global_position


# ------------------------------------------------------------
# FÍSICA Y MOVIMIENTO

func _physics_process(delta: float) -> void:
	var want: float = 0.0
	var steer: float = 0.0
	var braking: bool = false

	gallop = false

	if driver != null and horse != null:
		var input := Input.get_vector(
			"move_left",
			"move_right",
			"move_forward",
			"move_back"
		)

		steer = -input.x

		# CORRECCIÓN: tipo bool explícito para Godot.
		var fast: bool = Input.is_action_pressed("sprint") and not horse.is_tired()

		if input.y < -0.1:
			want = GALLOP_SPEED if fast else WALK_SPEED
			gallop = fast
		elif input.y > 0.1:
			want = -REVERSE_SPEED

		braking = Input.is_action_pressed("jump")

	var rate: float = BRAKE

	if not braking and absf(want) > absf(forward_speed):
		rate = ACCEL

	forward_speed = move_toward(
		forward_speed,
		0.0 if braking else want,
		rate * delta
	)

	# Giro según la velocidad.
	var turn: float = steer * TURN_RATE * clampf(
		absf(forward_speed) / 2.5,
		0.0,
		1.0
	) * signf(forward_speed)

	rotation.y += turn * delta

	steer_visual = lerpf(
		steer_visual,
		steer * signf(forward_speed) if absf(forward_speed) > 0.3 else 0.0,
		clampf(5.0 * delta, 0.0, 1.0)
	)

	# Movimiento de la carreta.
	var f: Vector3 = -global_transform.basis.z

	velocity.x = f.x * forward_speed
	velocity.z = f.z * forward_speed

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	move_and_slide()

	# Si choca contra algo, frena.
	if absf(forward_speed) > 1.0 and Vector2(
		velocity.x,
		velocity.z
	).length() < absf(forward_speed) * 0.3:
		forward_speed = move_toward(
			forward_speed,
			0.0,
			8.0 * delta
		)

	# Inclinación según la pendiente.
	if is_on_floor():
		var n: Vector3 = get_floor_normal()

		var target: float = clampf(
			atan2(-(n.x * f.x + n.z * f.z), n.y),
			-0.5,
			0.5
		)

		slope = lerpf(
			slope,
			target,
			clampf(6.0 * delta, 0.0, 1.0)
		)

	_visual.rotation.x = slope

	# Rotación de las ruedas.
	_wheel_angle += forward_speed * delta / WHEEL_RADIUS

	for w in _wheels:
		w.rotation.x = -_wheel_angle

	# Mantiene al conductor sentado.
	if driver != null:
		driver.global_position = _seat.global_position - Vector3(
			0.0,
			SEAT_DROP,
			0.0
		)

	# Actualiza el caballo enganchado.
	if horse != null:
		horse.follow_cart(delta, self)
