extends RigidBody3D
## Objeto suelto en el suelo (tronco o piedra). Se recoge acercándose.
## Para crear uno: instanciar, poner "item" y agregarlo a la escena.

const KingdomsScript := preload("res://scripts/kingdoms.gd")
const RockMaterialScript := preload("res://scripts/rock_material.gd")

const PICK_RADIUS := 1.5      # a esta distancia del jugador se recoge
const MAGNET_RADIUS := 3.0    # a esta distancia empieza a ir hacia el jugador

var item: String = "Tronco"
var amount: int = 1
var wood_color := Color(0.38, 0.25, 0.14)   # color de la madera (cada árbol suelta troncos de su color)
var log_radius := 0.16                      # grosor del tronco suelto
var _age := 0.0


func _ready() -> void:
	# Capa 2: los objetos sueltos chocan con el mundo (capa 1) pero no con el jugador.
	collision_layer = 2
	collision_mask = 1
	angular_damp = 2.0
	linear_damp = 0.3
	add_to_group("pickups")

	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	var mi := MeshInstance3D.new()
	var cs := CollisionShape3D.new()

	if item == "Tronco":
		var cyl := CylinderMesh.new()
		cyl.top_radius = log_radius
		cyl.bottom_radius = log_radius
		cyl.height = 0.9
		cyl.radial_segments = 6
		cyl.rings = 1
		mi.mesh = cyl
		mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		mat.albedo_color = wood_color
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, log_radius * 2.0, log_radius * 2.0)
		cs.shape = box
		mass = 2.0
	elif item == "Palo":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.045
		cyl.height = 0.75
		cyl.radial_segments = 5
		cyl.rings = 1
		mi.mesh = cyl
		mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		mat.albedo_color = Color(0.62, 0.48, 0.24)
		var box := BoxShape3D.new()
		box.size = Vector3(0.75, 0.12, 0.12)
		cs.shape = box
		mass = 0.3
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.22
		sph.height = 0.36
		sph.radial_segments = 6
		sph.rings = 3
		mi.mesh = sph
		mi.scale = Vector3(1.0, 0.8, 0.9)
		mat.albedo_color = KingdomsScript.ore_color(item) if KingdomsScript.ORE_COLORS.has(item) else Color(0.52, 0.51, 0.50)
		var ball := SphereShape3D.new()
		ball.radius = 0.2
		cs.shape = ball
		mass = 1.0

	mi.material_override = mat
	if RockMaterialScript.has_veins(item):
		mi.material_override = RockMaterialScript.make_for_ore(item, 4.5)   # 4.5 = 1 / radio de la esfera (0.22)
	add_child(mi)
	add_child(cs)


func _physics_process(delta: float) -> void:
	_age += delta
	if global_position.y < -50.0 or _age > 300.0:
		queue_free()
		return
	if _age < 0.8:
		return  # un momento para que salga volando antes de poder recogerlo

	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var target: Vector3 = player.global_position + Vector3(0.0, 0.9, 0.0)
	var dist := global_position.distance_to(target)
	if dist < PICK_RADIUS:
		player.collect(item, amount)
		queue_free()
	elif dist < MAGNET_RADIUS:
		sleeping = false
		linear_velocity = (target - global_position).normalized() * 6.0
