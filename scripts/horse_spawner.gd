extends Node
## Reparte los caballos del mundo: manadas sueltas en las Llanuras Reales y dos caballos ensillados en un palenque
## de la aldea. También genera dos carretas al oeste del palenque.
## Uso (en main.gd): var horses = HorseSpawnerScript.new(); add_child(horses); horses.setup(self)

const HorseScript := preload("res://scripts/horse.gd")
const HorseFactory := preload("res://scripts/horse_factory.gd")
const SettlementsScript := preload("res://scripts/settlements.gd")
const WorldMapScript := preload("res://scripts/world_map.gd")
const CartScript := preload("res://scripts/cart.gd")
const StableManagerScript := preload("res://scripts/stable_manager.gd")

const HERDS := 6
const HERD_MIN := 2
const HERD_MAX := 4

const RAIL_OFFSET := Vector2(-24.0, -2.0)

# Posiciones de las dos carretas, relativas al centro de la aldea.
const CART_OFFSETS := [
	Vector2(-30.0, 9.0),
	Vector2(-22.0, 8.0)
]

var _world: Node3D
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D) -> void:
	_world = world
	name = "Horses"
	_rng.seed = WorldMapScript.SEED + 77

	# Registro de dueños, compras y doma (ver stable_manager.gd)
	var stable = StableManagerScript.new()
	stable.name = "Establo"
	add_child(stable)

	_spawn()


func _spawn() -> void:
	# Esperar a que el mundo tenga sus colisiones.
	await get_tree().physics_frame
	await get_tree().physics_frame

	_spawn_village()
	_spawn_herds()
	_spawn_carts()


## Palenque con dos caballos ensillados.

func _spawn_village() -> void:
	print("HORSES: creando palenque")

	var c := SettlementsScript.VILLAGE + RAIL_OFFSET
	var rail := HorseFactory.make_hitch_rail()
	rail.position = Vector3(c.x, _world.height_at(c.x, c.y), c.y)
	add_child(rail)

	print("HORSES: palenque creado en ", rail.position)

	for i in 2:
		var x := c.x - 0.9 + 1.8 * i
		var z := c.y + 1.4
		_add_horse(
			Vector3(x, _world.height_at(x, z) + 0.15, z),
			true,
			Vector3(c.x, 0.0, z),
			3.0
		)

	print("HORSES: caballos de prueba agregados")


## Genera las dos carretas al oeste de la aldea.
## Las dos están a la venta y sin caballo (ver cart.gd y stable_manager.gd).

func _spawn_carts() -> void:
	print("CARTS: creando carretas")

	for i in CART_OFFSETS.size():
		var c: Vector2 = SettlementsScript.VILLAGE + CART_OFFSETS[i]

		var cart = CartScript.new()
		cart.position = Vector3(
			c.x,
			_world.height_at(c.x, c.y) + 0.2,
			c.y
		)
		cart.rotation.y = PI * 0.5

		add_child(cart)

	print("CARTS: dos carretas agregadas")


## Genera las manadas de caballos salvajes.

func _spawn_herds() -> void:
	var herds := 0
	var attempts := 0

	while herds < HERDS and attempts < 400:
		attempts += 1

		var cx := _rng.randf_range(-330.0, 430.0)
		var cz := _rng.randf_range(-250.0, 260.0)

		if not _good_spot(cx, cz, 14.0):
			continue

		var n := _rng.randi_range(HERD_MIN, HERD_MAX)
		var placed := 0

		for i in n * 4:
			if placed >= n:
				break

			var a := _rng.randf() * TAU
			var d := _rng.randf_range(2.0, 12.0)

			var x := cx + cos(a) * d
			var z := cz + sin(a) * d

			if not _good_spot(x, z, 4.0):
				continue

			_add_horse(
				Vector3(x, _world.height_at(x, z) + 0.15, z),
				false,
				Vector3(cx, 0.0, cz),
				16.0
			)

			placed += 1

		if placed > 0:
			herds += 1


## Crea un caballo y lo agrega al mundo.

func _add_horse(pos: Vector3, saddled: bool, home: Vector3, roam: float) -> void:
	var h = HorseScript.new()
	h.coat = _rng.randi() % HorseFactory.COATS.size()
	h.saddled = saddled
	h.tamed = saddled      # los del palenque (ensillados) ya están domados y son de la aldea; los de las manadas son salvajes
	h.home = home
	h.roam_radius = roam
	h.position = pos
	h.rotation.y = _rng.randf() * TAU
	add_child(h)


## Comprueba si una posición es adecuada para un caballo.

func _good_spot(x: float, z: float, margin: float) -> bool:
	if WorldMapScript.region_at(x, z) != "llanuras_reales":
		return false

	if SettlementsScript.blocked(x, z, margin) or SettlementsScript.near_structure(x, z, margin):
		return false

	if WorldMapScript.water_distance(x, z) < 8.0:
		return false

	if _world.normal_at(x, z).y < 0.93:
		return false

	return _is_free(x, z)


## Comprueba que no haya árboles, rocas u otros objetos sólidos.

func _is_free(x: float, z: float) -> bool:
	var space := _world.get_world_3d().direct_space_state

	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.1

	q.shape = s
	q.transform = Transform3D(
		Basis(),
		Vector3(x, _world.height_at(x, z) + 1.9, z)
	)

	q.collision_mask = 1

	return space.intersect_shape(q, 1).is_empty()
