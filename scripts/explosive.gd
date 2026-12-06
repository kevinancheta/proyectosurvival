extends Node3D
## Barril de pólvora: hay que EQUIPARLO (desde la mochila, doble clic) y hacer clic mirando al lugar (junto a una puerta
## ajena). Tiene una mecha de 6 segundos y al
## explotar le hace mucho daño a las puertas cercanas (ver Door.take_explosion), empuja a quien esté cerca y revuelve
## los objetos sueltos. Con E se puede apagar la mecha antes del final (recuperás el barril).
## Las puertas de casas libres no sufren daño.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")

const ITEM := "Barril de pólvora"
const FUSE := 6.0
const DEFUSE_LIMIT := 1.5         # hasta cuántos segundos antes del final se puede apagar
const RADIUS := 4.5               # hasta dónde llega la explosión
const FULL_RADIUS := 1.2          # dentro de este radio, el daño a la puerta es total
const DOOR_DAMAGE := 1800.0       # la puerta tiene 3000: hacen falta dos barriles bien puestos
const KNOCKBACK := 11.0

var placer = null                 # quién lo puso
var time_left := FUSE
var _lit := false
var _exploded := false
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _t := 0.0


## Lo llama el jugador al hacer clic con el barril en la mano. Devuelve true si puso el barril.
static func try_place(player) -> bool:
	if player.mount != null:
		return false
	if player.current_tool != "powder":
		_say(player, "Equipá el barril de pólvora para ponerlo")
		return false
	if player.inventory.get_count(ITEM) < 1:
		_say(player, "No tenés barriles de pólvora")
		return false
	var hit: Dictionary = player._cast()
	if hit.is_empty():
		_say(player, "Apuntá al lugar donde querés ponerlo")
		return false
	var pos: Vector3 = hit["position"] + (hit["normal"] as Vector3) * 0.4
	# Se apoya en el piso, debajo del punto apuntado
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.6, pos + Vector3.DOWN * 3.0, 1, [player.get_rid()])
	var g: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if not g.is_empty():
		pos = g["position"]
	player.inventory.remove(ITEM, 1)
	var e = (load("res://scripts/explosive.gd") as GDScript).new()
	player.get_parent().add_child(e)
	e.global_position = pos
	e.placer = player
	e.ignite()
	_say(player, "Mecha encendida: ¡alejate!")
	return true


static func _say(player, text: String) -> void:
	if player != null and player.builder != null:
		player.builder.notice.emit(text)


func _ready() -> void:
	_build()


func _build() -> void:
	var b := MeshBuilder.new(901)
	var tar := Color(0.13, 0.11, 0.10)
	b.cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 0.3, 0.62, 9, tar, true, 0.27)
	for y in [0.14, 0.46]:
		var yy: float = y
		b.cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, yy, 0.0)), 0.315, 0.05, 9, Color(0.20, 0.19, 0.2), false)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.3)), Vector3(0.18, 0.14, 0.02), Color(0.55, 0.12, 0.08), false)   # marca roja
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.0)), Vector3(0.025, 0.13, 0.025), Color(0.35, 0.28, 0.16), false)  # mecha
	var barrel := b.build("Barril")
	add_child(barrel)
	# el cuerpo con colisión lo arma el builder; para apuntarle le agregamos la ficha de interacción
	for c in barrel.get_children():
		if c is StaticBody3D:
			c.set_meta("piece", self)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 0.8, 0.0)
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	add_child(_light)

	_sparks = CPUParticles3D.new()
	_sparks.position = Vector3(0.0, 0.74, 0.0)
	_sparks.amount = 14
	_sparks.lifetime = 0.45
	_sparks.emitting = false
	_sparks.direction = Vector3.UP
	_sparks.spread = 55.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 2.4
	_sparks.gravity = Vector3(0.0, -4.0, 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	sm.radial_segments = 4
	sm.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.75, 0.25)
	sm.material = mat
	_sparks.mesh = sm
	add_child(_sparks)


func ignite() -> void:
	_lit = true
	if _sparks != null:
		_sparks.emitting = true


func _process(delta: float) -> void:
	if not _lit or _exploded:
		return
	_t += delta
	time_left -= delta
	if _light != null:
		_light.light_energy = 1.4 + sin(_t * 31.0) * 0.6
	if time_left <= 0.0:
		explode()


func get_prompt(_tool_id: String = "axe") -> String:
	if time_left > DEFUSE_LIMIT:
		return "\n@Mecha encendida: %d s\n[E] Apagar la mecha" % int(ceil(time_left))
	return "\n@¡Va a explotar!"


func interact(player) -> void:
	if _exploded or time_left <= DEFUSE_LIMIT:
		return
	player.inventory.add(ITEM, 1)
	_say(player, "Apagaste la mecha")
	_exploded = true
	queue_free()


## Explota ya (la mecha llegó al final; los tests también la llaman).
func explode() -> void:
	if _exploded:
		return
	_exploded = true
	var origin := global_position + Vector3(0.0, 0.4, 0.0)
	var attacker := ""
	if placer != null and is_instance_valid(placer) and placer.get("builder") != null:
		var pm = get_tree().current_scene.get("property_manager") if get_tree().current_scene != null else null
		if pm != null:
			attacker = pm.player_id(placer)

	# Puertas
	for d in get_tree().get_nodes_in_group("doors"):
		var dist: float = origin.distance_to(d.blast_point())
		if dist < RADIUS:
			var f := clampf(1.0 - (dist - FULL_RADIUS) / (RADIUS - FULL_RADIUS), 0.0, 1.0)
			d.take_explosion(DOOR_DAMAGE * f, attacker)
	# Objetos sueltos
	for p in get_tree().get_nodes_in_group("pickups"):
		if p is RigidBody3D:
			var dd: float = origin.distance_to(p.global_position)
			if dd < RADIUS:
				p.apply_central_impulse((p.global_position - origin).normalized() * (6.0 * (1.0 - dd / RADIUS)) + Vector3.UP * 3.0)
	# Quien esté cerca sale empujado
	var pl = get_tree().get_first_node_in_group("player")
	if pl != null:
		var dp: float = origin.distance_to(pl.global_position + Vector3(0.0, 0.9, 0.0))
		if dp < RADIUS:
			var k := 1.0 - dp / RADIUS
			var dir: Vector3 = (pl.global_position + Vector3(0.0, 0.9, 0.0) - origin).normalized()
			pl.velocity += dir * KNOCKBACK * k + Vector3.UP * 4.0 * k

	_spawn_fx(origin)
	queue_free()


func _spawn_fx(origin: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var fx := Node3D.new()
	parent.add_child(fx)
	fx.global_position = origin

	var flash := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	flash.mesh = sph
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.7, 0.25, 0.9)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = fm
	flash.scale = Vector3.ONE * 0.3
	fx.add_child(flash)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.omni_range = 12.0
	light.light_energy = 8.0
	fx.add_child(light)

	var fire := _burst([Color(1.0, 0.95, 0.55, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.5, 0.1, 0.02, 0.0)], 70, 0.7, 6.5, 0.09, true)
	fx.add_child(fire)
	var smoke := _burst([Color(0.25, 0.23, 0.22, 0.75), Color(0.12, 0.12, 0.12, 0.55), Color(0.1, 0.1, 0.1, 0.0)], 46, 2.6, 2.4, 0.2, false)
	fx.add_child(smoke)
	fire.emitting = true
	smoke.emitting = true

	if fx.is_inside_tree():
		var tw := fx.create_tween()
		tw.set_parallel(true)
		tw.tween_property(flash, "scale", Vector3.ONE * 3.4, 0.35)
		tw.tween_property(fm, "albedo_color:a", 0.0, 0.5)
		tw.tween_property(light, "light_energy", 0.0, 0.8)
		tw.chain().tween_callback(fx.queue_free).set_delay(2.6)


## Chorro de partículas de una vez. "ramp" = colores a lo largo de su vida (del último sale la transparencia).
func _burst(ramp: Array, amount: int, life: float, speed: float, size: float, glow: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.gravity = Vector3(0.0, 1.2 if not glow else -3.0, 0.0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([ramp[0], ramp[1], ramp[2]])
	p.color_ramp = g
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = mat
	p.mesh = sm
	return p
