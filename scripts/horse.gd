extends CharacterBody3D
## Caballo. Suelto, pasta y camina por su zona. Se monta apuntándole y apretando E (el jugador llama a interact()).
## Montado lo manejás con las teclas de siempre: WASD, Shift para galopar (se cansa) y Espacio para saltar.
## El caballo gira hacia donde apuntás con las teclas (la cámara del jinete es libre) y marcha atrás con S.
## Capa de colisión 32: los golpes y el jugador lo ven, pero los árboles, el agua y demás lo ignoran.

const HorseFactory := preload("res://scripts/horse_factory.gd")
const WorldMapScript := preload("res://scripts/world_map.gd")

const GRAVITY := 20.0
const WALK_SPEED := 1.6        # paseo del caballo suelto (m/s)
const RIDE_SPEED := 6.5        # montado, al paso ligero
const GALLOP_SPEED := 12.0     # montado, a galope (Shift)
const BACK_SPEED := 1.8        # marcha atrás
const TURN_RATE := 3.2         # giro máximo montado (rad/s)
const ACCEL := 6.0
const JUMP_SPEED := 7.4        # salta obstáculos de poco más de un metro
const STAMINA_DRAIN := 0.14    # el galope dura unos 7 segundos
const STAMINA_RECOVER := 0.22
const SADDLE_DROP := 0.86      # el origen del jugador queda esto debajo de la silla (va sentado)
const TAME_TIME := 6.0         # segundos que lleva domar un caballo salvaje (mantener E, quieto, apuntándole)
const TAME_RANGE := 3.6        # a qué distancia hay que estar para domarlo
const SPOOK_DISTANCE := 9.0    # un caballo salvaje se asusta si te acercás corriendo a menos de esto
const SPOOK_SPEED := 6.2       # (caminando a 5 m/s no se asusta; corriendo a 8,5 sí)
const FLEE_SPEED := 8.0        # huye al galope unos segundos

@export var coat: int = 0               # pelaje (índice en HorseFactory.COATS)
@export var saddled: bool = false       # con silla de montar
var home := Vector3.ZERO                # el caballo suelto se queda cerca de acá
var roam_radius := 18.0

var rider = null                        # el jugador que lo monta (null = suelto)
var hitch = null                        # carreta a la que está enganchado (null = libre)
var tamed := true                       # false = salvaje: hay que domarlo (mantené E, quieto) antes de montarlo o engancharlo
var owner_id: String = ""               # dueño ("" = de la aldea: lo puede usar cualquiera)
var stamina := 1.0

var _visual: Node3D
var _p := {}                            # pivotes para animar (ver HorseFactory)
var _speed := 0.0                       # velocidad hacia adelante (negativa = marcha atrás)
var _gallop := false
var _tired := false
var _phase := 0.0
var _time := 0.0
var _slope := 0.0
var _state := "idle"                    # idle | walk (solo suelto)
var _timer := 0.0
var _target := Vector3.ZERO
var _graze := false
var _stuck := 0.0
var _water_t := 0.0
var _tame := 0.0                        # avance de la doma (0 a 1)
var _spooked := 0.0                     # tiempo que le queda de huida
var _flee_from := Vector3.ZERO


func _ready() -> void:
	collision_layer = 32
	collision_mask = 1 | 32              # el mundo y otros caballos
	floor_snap_length = 0.7
	floor_max_angle = deg_to_rad(52.0)

	_visual = HorseFactory.make(coat, saddled)
	add_child(_visual)
	_p = _visual.get_meta("pivots")

	# Colisión: una esfera en cada punta (tocan el suelo) y una caja para el lomo.
	for z in [-0.78, 0.8]:
		var s := SphereShape3D.new()
		s.radius = 0.42
		_add_shape(s, Vector3(0.0, 0.42, z))
	var b := BoxShape3D.new()
	b.size = Vector3(0.76, 0.78, 1.5)
	_add_shape(b, Vector3(0.0, 1.2, 0.05))

	add_to_group("horses")
	if home == Vector3.ZERO:
		home = global_position
	_timer = randf_range(1.0, 5.0)
	_graze = randf() < 0.5
	_phase = randf() * TAU
	_time = randf() * 10.0


func _add_shape(shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	add_child(cs)


# ------------------------------------------------------------ interacción

## Texto que sale al apuntarlo ("@" = se muestra tal cual, sin "Clic izquierdo:").
func get_prompt(_tool_id: String) -> String:
	if rider != null:
		return ""
	if not tamed:
		if _spooked > 0.0:
			return "@Caballo salvaje asustado"
		if _tame > 0.0:
			return "@Domando…  %d%%   (seguí manteniendo E, sin moverte)" % int(_tame * 100.0)
		return "@Caballo salvaje · mantené E para domarlo (acercate caminando, sin correr)"
	if not _can_use():
		return "@Caballo de otro jugador"
	if hitch != null:
		return "@[E] Desenganchar caballo"
	return "@[E] Montar caballo " + HorseFactory.coat_name(coat)


## Lo llama el jugador al apretar E mirándolo.
func interact(player) -> void:
	if not tamed:
		return                                       # la doma se hace manteniendo E (ver _update_taming)
	var mgr = _mgr()
	if mgr != null and not mgr.can_use_horse(self, player):
		if player.builder != null:
			player.builder.notice.emit("Ese caballo es de otro jugador")
		return
	if hitch != null:
		hitch.unhitch()
		return
	if rider == null and player.has_method("mount_horse"):
		player.mount_horse(self)


func set_rider(player) -> void:
	rider = player
	_state = "idle"
	_graze = false


func clear_rider() -> void:
	rider = null
	_gallop = false
	home = global_position       # se queda por acá
	_state = "idle"
	_timer = 6.0


## Dónde queda el jugador al bajarse: al costado izquierdo.
func get_dismount_position() -> Vector3:
	return global_position + global_transform.basis * Vector3(-1.5, 0.35, 0.1)


# ------------------------------------------------------------------ física

func _physics_process(delta: float) -> void:
	if hitch != null:
		return                                       # lo mueve la carreta (ver cart.gd)
	_time += delta
	if not tamed:
		_update_taming(delta)
	var facing := -global_transform.basis.z
	facing.y = 0.0
	facing = facing.normalized()

	var want := 0.0
	if rider != null:
		want = _ride_control(delta, facing)
	else:
		want = _ai_control(delta, facing)

	_speed = lerpf(_speed, want, clampf(ACCEL * delta, 0.0, 1.0))
	if absf(_speed) < 0.02 and want == 0.0:
		_speed = 0.0

	var f := -global_transform.basis.z
	velocity.x = f.x * _speed
	velocity.z = f.z * _speed
	if is_on_floor():
		if rider != null and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# ¿Se trabó contra algo? (para elegir otro rumbo cuando va suelto)
	if want > 0.5 and Vector2(velocity.x, velocity.z).length() < 0.3:
		_stuck += delta
	else:
		_stuck = 0.0

	# Inclinación según la pendiente (nariz arriba al subir)
	if is_on_floor():
		var n := get_floor_normal()
		var ff := -global_transform.basis.z
		_slope = clampf(atan2(-(n.x * ff.x + n.z * ff.z), n.y), -0.6, 0.6)

	_animate(delta)

	if rider != null:
		var saddle: Node3D = _p["saddle"]
		rider.global_position = saddle.global_position - Vector3(0.0, SADDLE_DROP, 0.0)


## Montado: devuelve la velocidad hacia adelante que se quiere y gira el caballo hacia donde apunta el jugador.
func _ride_control(delta: float, facing: Vector3) -> float:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want := 0.0
	var wants_gallop := Input.is_action_pressed("sprint") and not _tired
	_gallop = false
	if input.length() > 0.1:
		var yaw := Basis(Vector3.UP, rider.rotation.y)
		var dir: Vector3 = yaw * Vector3(input.x, 0.0, input.y)
		dir.y = 0.0
		if input.y > 0.5 and absf(input.x) < 0.5:
			want = -BACK_SPEED                       # marcha atrás, sin girar
		else:
			var diff := facing.signed_angle_to(dir.normalized(), Vector3.UP)
			rotation.y += clampf(diff, -TURN_RATE * delta, TURN_RATE * delta)
			var align := clampf(1.0 - absf(diff) / PI, 0.0, 1.0)
			want = (GALLOP_SPEED if wants_gallop else RIDE_SPEED) * maxf(align, 0.3)
			_gallop = wants_gallop

	# Resistencia: el galope la gasta y al quedar en cero hay que esperar a que se recupere.
	if _gallop and _speed > RIDE_SPEED + 1.0:
		stamina = maxf(stamina - STAMINA_DRAIN * delta, 0.0)
		if stamina <= 0.0 and not _tired:
			_tired = true
			_say("El caballo está agotado")
	else:
		stamina = minf(stamina + STAMINA_RECOVER * delta, 1.0)
		if _tired and stamina > 0.35:
			_tired = false
	return want


## Suelto: descansa, pasta y de a ratos camina hasta un punto cercano a su zona.
func _ai_control(delta: float, facing: Vector3) -> float:
	_gallop = false
	_timer -= delta
	if _spooked > 0.0:
		return _flee_control(delta, facing)
	if _tame > 0.0:
		return 0.0                                    # lo están domando: se queda quieto
	if _state == "idle":
		if _timer <= 0.0:
			_pick_target()
		return 0.0

	# Camina hacia el destino
	var to := _target - global_position
	to.y = 0.0
	if to.length() < 1.5 or _timer <= 0.0 or _stuck > 1.0:
		_enter_idle()
		return 0.0
	var diff := facing.signed_angle_to(to.normalized(), Vector3.UP)
	rotation.y += clampf(diff, -1.6 * delta, 1.6 * delta)
	if absf(diff) > 0.9:
		return 0.0                                   # primero se da vuelta
	_water_t -= delta
	if _water_t <= 0.0:
		_water_t = 0.3
		var ahead := global_position + facing * 3.0
		if WorldMapScript.water_distance(ahead.x, ahead.z) < 1.5:
			_enter_idle()
			return 0.0
	return WALK_SPEED


func _pick_target() -> void:
	for i in 8:
		var a := randf() * TAU
		var d := randf_range(4.0, roam_radius)
		var t := home + Vector3(cos(a) * d, 0.0, sin(a) * d)
		if WorldMapScript.water_distance(t.x, t.z) > 4.0:
			_target = t
			_state = "walk"
			_timer = 18.0
			_stuck = 0.0
			_graze = false
			return
	_enter_idle()


func _enter_idle() -> void:
	_state = "idle"
	_timer = randf_range(4.0, 10.0)
	_graze = randf() < 0.6


## Aviso en pantalla (usa el mismo canal que los mensajes de construcción).
func _say(text: String) -> void:
	var who = rider
	if who == null and hitch != null:
		who = hitch.driver
	if who != null and who.builder != null:
		who.builder.notice.emit(text)


# --------------------------------------------------------------- animación

func _animate(delta: float) -> void:
	var sp := absf(_speed)
	var moving := clampf(sp, 0.0, 1.0)
	_phase += delta * _speed * (1.2 if _gallop else 1.5)

	# Patas: al paso las diagonales van juntas; al galope van de a pares.
	var amp := clampf(0.22 + sp * 0.045, 0.0, 0.62)
	if _gallop:
		amp = 0.78
	amp *= moving
	var names := ["fl", "fr", "hl", "hr"]
	var offs := [0.0, PI, PI, 0.0]
	if _gallop:
		offs = [0.0, 0.35, 2.4, 2.7]
	for i in 4:
		var nm: String = names[i]
		var ph: float = _phase + float(offs[i])
		var k := 1.0 if i < 2 else 0.85
		var hip: Node3D = _p["hip_" + nm]
		var knee: Node3D = _p["knee_" + nm]
		hip.rotation.x = sin(ph) * amp * k
		knee.rotation.x = -maxf(0.0, cos(ph)) * 0.9 * moving

	# Cuerpo: sube y baja al andar y se inclina con la pendiente.
	var bob := absf(sin(_phase)) * (0.09 if _gallop else 0.035) * moving
	_visual.position.y = bob
	var pitch := _slope
	if _gallop:
		pitch += sin(_phase + 0.5) * 0.05
	_visual.rotation.x = lerpf(_visual.rotation.x, pitch, clampf(8.0 * delta, 0.0, 1.0))

	# Cuello y cabeza: pasta con la cabeza abajo; al galope la estira.
	var neck_t := sin(_time * 0.7) * 0.03
	var head_t := 0.0
	if _graze and rider == null and sp < 0.1:
		neck_t = -1.75
		head_t = -0.2 + sin(_time * 5.0) * 0.03
	elif _gallop:
		neck_t = -0.3
		head_t = 0.1
	else:
		neck_t += sin(_phase * 0.5) * 0.05 * moving
	var neck: Node3D = _p["neck"]
	var head: Node3D = _p["head"]
	neck.rotation.x = lerpf(neck.rotation.x, neck_t, clampf(3.0 * delta, 0.0, 1.0))
	head.rotation.x = lerpf(head.rotation.x, head_t, clampf(3.0 * delta, 0.0, 1.0))

	# Cola
	var tail: Node3D = _p["tail"]
	tail.rotation.x = (-0.25 if _gallop else 0.0) + sin(_time * 1.7) * 0.06
	tail.rotation.z = sin(_time * 1.1 + 1.0) * 0.12


# ---------------------------------------------------------------- carreta

func coat_label() -> String:
	return HorseFactory.coat_name(coat)


func is_tired() -> bool:
	return _tired


## La carreta lo engancha: deja de caminar solo, no choca con nada y sigue a la carreta.
func set_hitched(cart) -> void:
	hitch = cart
	rider = null
	collision_mask = 0
	velocity = Vector3.ZERO
	_state = "idle"
	_graze = false
	_gallop = false


## Lo sueltan: vuelve a ser un caballo suelto y se queda por donde está.
func clear_hitched() -> void:
	hitch = null
	collision_mask = 1 | 32
	velocity = Vector3.ZERO
	_speed = 0.0
	_gallop = false
	home = global_position
	_state = "idle"
	_timer = 6.0


## Lo llama la carreta en cada cuadro: se pone en su lugar y camina, trota o galopa a su ritmo.
func follow_cart(delta: float, cart) -> void:
	_time += delta
	var a: Vector3 = cart.get_horse_anchor()
	global_position = Vector3(a.x, _ground_height(a), a.z)
	rotation.y = cart.rotation.y + cart.steer_visual * 0.3      # se inclina un poco hacia la curva
	_speed = cart.forward_speed
	_gallop = cart.gallop
	_slope = cart.slope

	# Resistencia: tirar al galope también lo cansa.
	if _gallop and absf(_speed) > 6.0:
		stamina = maxf(stamina - STAMINA_DRAIN * delta, 0.0)
		if stamina <= 0.0 and not _tired:
			_tired = true
			_say("El caballo está agotado")
	else:
		stamina = minf(stamina + STAMINA_RECOVER * delta, 1.0)
		if _tired and stamina > 0.35:
			_tired = false
	_animate(delta)


## Altura del suelo debajo de un punto (un rayo hacia abajo que arranca apenas arriba del punto).
func _ground_height(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.8, 0.0), p + Vector3(0.0, -4.0, 0.0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return p.y
	return hit["position"].y


# ------------------------------------------------------------------- doma

func _mgr():
	return get_tree().get_first_node_in_group("stable_manager")


## ¿El jugador puede usar este caballo? (domado y suyo, o de la aldea)
func _can_use() -> bool:
	var mgr = _mgr()
	var pl = get_tree().get_first_node_in_group("player")
	return mgr == null or pl == null or mgr.can_use_horse(self, pl)


## Caballo salvaje: se asusta si te acercás corriendo (o montado) y se deja domar si le apuntás, mantenés E y
## te quedás casi quieto cerca de él (TAME_TIME segundos). Si te movés rápido, el progreso baja.
func _update_taming(delta: float) -> void:
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	var dist: float = pl.global_position.distance_to(global_position)
	var pspeed: float = Vector2(pl.velocity.x, pl.velocity.z).length()
	var riding: bool = pl.mount != null

	if _spooked <= 0.0 and ((riding and dist < 12.0) or (not riding and dist < SPOOK_DISTANCE and pspeed > SPOOK_SPEED)):
		_spooked = 4.0
		_flee_from = pl.global_position
		_tame = 0.0
		return

	var aimed := false
	if not riding and _spooked <= 0.0 and dist < TAME_RANGE and pspeed < 3.5 and Input.is_key_pressed(KEY_E):
		var hit: Dictionary = pl._cast()
		aimed = not hit.is_empty() and hit["collider"] == self
	if aimed:
		_tame = minf(_tame + delta / TAME_TIME, 1.0)
		if _tame >= 1.0:
			_finish_taming(pl)
	else:
		_tame = maxf(_tame - delta * 0.6, 0.0)


func _finish_taming(pl) -> void:
	_tame = 0.0
	var mgr = _mgr()
	if mgr != null:
		mgr.tame(self, pl)
	else:
		tamed = true
	if not saddled:
		HorseFactory.add_saddle(_visual)         # recién domado, se le pone la montura
		saddled = true


## Huye al galope, lejos de donde estaba el jugador, hasta que se le pasa el susto.
func _flee_control(delta: float, facing: Vector3) -> float:
	_spooked -= delta
	_gallop = true
	var away := global_position - _flee_from
	away.y = 0.0
	if away.length() < 0.1:
		away = facing
	var diff := facing.signed_angle_to(away.normalized(), Vector3.UP)
	rotation.y += clampf(diff, -3.0 * delta, 3.0 * delta)
	_water_t -= delta
	var stop := _spooked <= 0.0 or _stuck > 1.0
	if _water_t <= 0.0:
		_water_t = 0.3
		var ahead := global_position + facing * 4.0
		if WorldMapScript.water_distance(ahead.x, ahead.z) < 1.5:
			stop = true
	if stop:
		_spooked = 0.0
		_gallop = false
		home = global_position
		_enter_idle()
		return 0.0
	if absf(diff) > 1.2:
		return 0.0
	return FLEE_SPEED
