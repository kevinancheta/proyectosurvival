extends CharacterBody3D
## Jugador en primera persona. Se arma todo por código, no necesita escena propia.
## Controles: WASD o flechas = moverte, Shift = correr, Espacio = saltar,
## E = usar / colocar / abrir, F = quitar o cambiar una puerta o ventana, clic izquierdo = golpear, 1 / 2 / 3 / 4 / rueda del mouse = hacha, pico, plano (construir) o martillo (mejorar),
## Esc = soltar el mouse. Con el plano: clic derecho mantenido = menú circular, R = girar la pieza.

signal target_changed(text: String)          # lo que estás apuntando ("" si nada)
signal collected(item: String, amount: int)  # cuando recogés algo
signal tool_changed(tool_id: String)         # cuando cambiás de herramienta

const InventoryScript := preload("res://scripts/inventory.gd")
const ToolFactory := preload("res://scripts/tool_factory.gd")
const BuilderScript := preload("res://scripts/builder.gd")
const ExplosiveScript := preload("res://scripts/explosive.gd")

@export var walk_speed: float = 5.0
@export var sprint_speed: float = 8.5
@export var jump_velocity: float = 6.5
@export var mouse_sensitivity: float = 0.0025

const GRAVITY := 20.0
const REACH := 3.4              # alcance de los golpes, en metros
const SWING_COOLDOWN := 0.55    # segundos entre golpes
const SWING_HIT_DELAY := 0.16   # cuándo, dentro del golpe, pega de verdad
const STEP_H_STAIRS := 1.0     # lo mismo, pero contra el costado de una escalera
const STEP_LEAD := 0.4         # cuánto avanza el cuerpo al subir un escalón
const STEP_H := 0.6           # escalón más alto que se sube caminando
const TOOL_IDS := ["axe", "pickaxe", "plan", "hammer"]   # 3 = plano (construir), 4 = martillo (mejorar)
const TOOL_POS := Vector3(0.38, -0.58, -0.62)   # dónde se ve la herramienta (relativo a la cámara)
const TOOL_REST := Vector3(-0.2, 0.35, 0.15)    # cómo la lleva en reposo (x = inclinación, y = giro hacia la mira, z = ladeo)

var inventory = InventoryScript.new()
var current_tool := "axe"
var head: Node3D
var camera: Camera3D
var tool_pivot: Node3D
var builder                       # modo construcción (se crea con setup_building)

var mount = null                  # caballo que estás montando (null = a pie)
var _col: CollisionShape3D
var _tools := {}
var _pitch := 0.0
var _spawn_position := Vector3.ZERO
var _swing_cd := 0.0
var _swing_tween: Tween
var _equip_tween: Tween
var _target_text := ""


func _ready() -> void:
	_setup_inputs()
	# Capa 4: el jugador choca con el mundo (capa 1), pero no con los objetos sueltos (capa 2).
	collision_layer = 4
	collision_mask = 1 | 32 | 64   # el mundo (1), los caballos (32) y las carretas (64)
	add_to_group("player")

	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	_col = col

	head = Node3D.new()
	head.position.y = 1.65
	add_child(head)

	camera = Camera3D.new()
	camera.fov = 75.0
	camera.far = 2600.0
	head.add_child(camera)
	camera.current = true

	_build_tools()

	floor_snap_length = 0.5
	_spawn_position = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if builder != null and builder.wheel_open:
		# Con el menú circular abierto la cámara queda quieta: el mouse solo elige.
		var ev_click := event as InputEventMouseButton
		if ev_click != null and ev_click.pressed and ev_click.button_index == MOUSE_BUTTON_LEFT:
			builder.close_wheel(true)
			_swing_cd = 0.4
		elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			builder.close_wheel(false)
			_swing_cd = 0.4
		elif ev_click != null and not ev_click.pressed and ev_click.button_index == MOUSE_BUTTON_RIGHT:
			builder.close_wheel(true)
			_swing_cd = 0.4
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, -1.5, 1.5)
		head.rotation.x = _pitch
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			elif key.keycode == KEY_1:
				equip("axe")
			elif key.keycode == KEY_2:
				equip("pickaxe")
			elif key.keycode == KEY_3:
				equip("plan")
			elif key.keycode == KEY_4:
				equip("hammer")
			elif key.keycode == KEY_R and current_tool == "plan":
				builder.rotate_piece()
			elif key.keycode == KEY_E:
				interact()
			elif key.keycode == KEY_F:
				interact_alt()
			elif key.keycode == KEY_G:
				ExplosiveScript.try_place(self)
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				if click.button_index == MOUSE_BUTTON_LEFT:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
					_swing_cd = 0.4  # que el clic que vuelve al juego no cuente como golpe
			elif click.button_index == MOUSE_BUTTON_LEFT and _swing_cd <= 0.0 and mount == null:
				# El plano y el martillo actúan con un clic (no se repiten al mantener apretado).
				if current_tool == "plan":
					_plan_click()
				elif current_tool == "hammer":
					_hammer_click()
			elif click.button_index == MOUSE_BUTTON_RIGHT and current_tool == "plan" and mount == null:
				builder.open_wheel()   # menú circular: se elige soltando el clic derecho
			elif click.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_tool(-1)
			elif click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_tool(1)



func _physics_process(delta: float) -> void:
	if mount != null:
		# Montado: el caballo mueve al jinete (ver horse.gd). Acá solo corre el tiempo entre golpes.
		_swing_cd = maxf(0.0, _swing_cd - delta)
		return

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var response := clampf((12.0 if is_on_floor() else 3.0) * delta, 0.0, 1.0)

	velocity.x = lerpf(velocity.x, direction.x * speed, response)
	velocity.z = lerpf(velocity.z, direction.z * speed, response)
	var stepped := _step_up(direction * speed, delta)
	move_and_slide()
	if stepped > 0.0:
		move_and_collide(Vector3.DOWN * stepped)   # baja de nuevo al piso del escalón

	# Red de seguridad por si algo sale mal y te caés del mapa.
	if global_position.y < -60.0:
		global_position = _spawn_position
		velocity = Vector3.ZERO

	_swing_cd = maxf(0.0, _swing_cd - delta)
	_update_target()
	if _swing_cd <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if current_tool == "axe" or current_tool == "pickaxe":
			_start_swing()


## Sube solo los escalones bajos (el borde de una escalera, un umbral, un cimiento poco más alto que el suelo) sin
## tener que saltar. Los muros altos y las paredes siguen frenándote. Los costados de una escalera se suben hasta 1 m,
## porque con las paredes pegadas el cuerpo no llega al pie de la rampa. Devuelve la altura que levantó (0 si no).
func _step_up(wish: Vector3, delta: float) -> float:
	if not is_on_floor() or wish.length() < 0.5:
		return 0.0
	var motion := wish.normalized() * maxf(wish.length() * delta, 0.12)
	var col := KinematicCollision3D.new()
	if not test_move(global_transform, motion, col):
		return 0.0                            # nada lo frena
	if col.get_normal().y > 0.6:
		return 0.0                            # es una pendiente o un borde bajito: move_and_slide lo resuelve
	var h := STEP_H
	var obstacle = col.get_collider()
	if obstacle != null and obstacle.has_meta("piece") and obstacle.get_meta("piece").id == "stairs":
		h = STEP_H_STAIRS
	var up := Vector3.UP * h
	if test_move(global_transform, up):
		return 0.0                            # hay un techo encima
	var raised := global_transform.translated(up)
	if test_move(raised, motion):
		return 0.0                            # a esa altura sigue trabado: es una pared
	# El cuerpo tiene que quedar con el centro ya sobre el escalón (si no, resbala de vuelta por el canto).
	var lead := wish.normalized() * STEP_LEAD
	if test_move(raised, lead):
		lead = motion
	if not test_move(raised.translated(lead), Vector3.DOWN * (h + 0.05)):
		return 0.0                            # del otro lado no hay piso donde apoyarse
	global_position += up + lead
	return h


## Lo llaman los objetos sueltos cuando los recogés.
func collect(item: String, amount: int = 1) -> void:
	inventory.add(item, amount)
	collected.emit(item, amount)


# ----------------------------------------------------------- herramientas

func equip(tool_id: String) -> void:
	if mount != null:
		return
	if tool_id == current_tool or not _tools.has(tool_id):
		return
	current_tool = tool_id
	_show_current_tool()
	if _swing_tween:
		_swing_tween.kill()
	if _equip_tween:
		_equip_tween.kill()
	# La herramienta sube desde abajo de la pantalla.
	tool_pivot.rotation = TOOL_REST
	tool_pivot.position = TOOL_POS + Vector3(0.0, -0.3, 0.0)
	_equip_tween = create_tween()
	_equip_tween.tween_property(tool_pivot, "position", TOOL_POS, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swing_cd = 0.25
	if builder:
		builder.set_active(current_tool == "plan")
	_target_text = "?"  # fuerza a actualizar el texto, que depende de la herramienta
	tool_changed.emit(current_tool)


func _cycle_tool(step: int) -> void:
	var i := TOOL_IDS.find(current_tool)
	equip(TOOL_IDS[(i + step + TOOL_IDS.size()) % TOOL_IDS.size()])


## Activa la construcción. "world" es el nodo principal; "container" es donde cuelgan las piezas.
func setup_building(world: Node3D, container: Node3D) -> void:
	builder = BuilderScript.new()
	builder.name = "Builder"
	add_child(builder)
	builder.setup(self, world, container)
	builder.set_active(current_tool == "plan")


func _show_current_tool() -> void:
	for id in _tools:
		_tools[id].visible = (id == current_tool)


func _build_tools() -> void:
	tool_pivot = Node3D.new()
	tool_pivot.position = TOOL_POS
	tool_pivot.rotation = TOOL_REST
	camera.add_child(tool_pivot)
	for id in TOOL_IDS:
		var t = ToolFactory.make(id)
		tool_pivot.add_child(t)
		_tools[id] = t
	_show_current_tool()


# ---------------------------------------------------------------- golpes

## Lanza un rayo desde la cámara hacia adelante y devuelve lo que toca (vacío si nada).
func _cast() -> Dictionary:
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 16 | 32 | 64, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_target() -> void:
	var text := ""
	var hit := _cast()
	if not hit.is_empty():
		var c = _target_of(hit["collider"])
		if c != null and c.has_method("get_prompt"):
			text = c.get_prompt(current_tool)
	if text != _target_text:
		_target_text = text
		target_changed.emit(text)


## Las piezas construidas tienen su propio cuerpo de colisión: se resuelven a la pieza.
func _target_of(c):
	if c != null and c.has_meta("piece"):
		return c.get_meta("piece")
	return c


## Tecla E: colocar o abrir/cerrar una puerta o ventana, usar lo que apuntás.
func interact() -> void:
	if mount != null:
		dismount()
		return
	var hit := _cast()
	if hit.is_empty():
		return
	var c = _target_of(hit["collider"])
	if c != null and c.has_method("interact"):
		var msg = c.interact(self)
		_target_text = "?"   # que se actualice el texto de lo que apuntás
		if msg is String and msg != "" and builder != null:
			builder.notice.emit(msg)


## Tecla F: quitar la puerta o ventana colocada en un marco (abierta y sin candado) o cambiarla por una mejor.
func interact_alt() -> void:
	if mount != null:
		return
	var hit := _cast()
	if hit.is_empty():
		return
	var c = _target_of(hit["collider"])
	if c != null and c.has_method("alt_interact"):
		var msg = c.alt_interact(self)
		_target_text = "?"
		if msg is String and msg != "" and builder != null:
			builder.notice.emit(msg)


func _start_swing() -> void:
	_swing_cd = SWING_COOLDOWN
	if _swing_tween:
		_swing_tween.kill()
	_swing_tween = create_tween()
	_swing_tween.tween_property(tool_pivot, "rotation:x", -1.3, SWING_HIT_DELAY) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swing_tween.tween_property(tool_pivot, "rotation:x", TOOL_REST.x, 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(SWING_HIT_DELAY).timeout.connect(_apply_hit)


## Plano, clic izquierdo: coloca la pieza elegida (siempre de paja).
func _plan_click() -> void:
	if builder.try_place():
		_start_tap_visual()
	else:
		_swing_cd = 0.3


## Martillo, clic izquierdo: mejora la pieza que apuntás al siguiente nivel (es lo único que hace).
func _hammer_click() -> void:
	var hit := _cast()
	if hit.is_empty():
		return
	var target = _target_of(hit["collider"])
	if target == null or not target.has_method("try_upgrade"):
		return
	var problem: String = target.try_upgrade(self)
	if problem == "":
		_start_swing_visual()
		_target_text = "?"   # que se actualice el texto con el nuevo nivel
	else:
		builder.notice.emit(problem)
		_swing_cd = 0.4


## Un toquecito de la herramienta (para el plano al colocar).
func _start_tap_visual() -> void:
	_swing_cd = 0.3
	if _swing_tween:
		_swing_tween.kill()
	_swing_tween = create_tween()
	_swing_tween.tween_property(tool_pivot, "rotation:x", TOOL_REST.x - 0.35, 0.08)
	_swing_tween.tween_property(tool_pivot, "rotation:x", TOOL_REST.x, 0.15)


func _start_swing_visual() -> void:
	_swing_cd = SWING_COOLDOWN
	if _swing_tween:
		_swing_tween.kill()
	_swing_tween = create_tween()
	_swing_tween.tween_property(tool_pivot, "rotation:x", -1.3, SWING_HIT_DELAY)
	_swing_tween.tween_property(tool_pivot, "rotation:x", TOOL_REST.x, 0.3)


func _apply_hit() -> void:
	var hit := _cast()
	if hit.is_empty():
		return
	var c = _target_of(hit["collider"])
	if c != null and c.has_method("take_hit"):
		c.take_hit(global_position, current_tool)


# --------------------------------------------------------------- caballos

## Sube al caballo (lo llama el propio caballo cuando apretás E mirándolo).
func mount_horse(horse) -> void:
	if mount != null or horse == null:
		return
	mount = horse
	velocity = Vector3.ZERO
	_col.set_deferred("disabled", true)
	tool_pivot.visible = false
	if builder:
		builder.set_active(false)
	horse.set_rider(self)
	var exit_label = horse.get("exit_text")       # la carreta dice "Bajar de la carreta"
	_target_text = "@[E] " + (String(exit_label) if exit_label != null else "Desmontar")
	target_changed.emit(_target_text)


## Baja del caballo y queda parado a su costado.
func dismount() -> void:
	if mount == null:
		return
	var horse = mount
	mount = null
	horse.clear_rider()
	global_position = horse.get_dismount_position()
	velocity = Vector3.ZERO
	_col.set_deferred("disabled", false)
	tool_pivot.visible = true
	if builder:
		builder.set_active(current_tool == "plan")
	_swing_cd = 0.4
	_target_text = "?"      # fuerza a actualizar el texto de lo que apuntás


# ---------------------------------------------------------------- teclas

func _setup_inputs() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_SPACE])
	_add_action("sprint", [KEY_SHIFT])


func _add_action(action: StringName, keycodes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for code in keycodes:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		InputMap.action_add_event(action, ev)
