extends Node3D
## Cartel de alquiler al lado de la puerta de cada casa. Mirándolo: E alquila, renueva o repone la puerta.

const MeshBuilder := preload("res://scripts/mesh_builder.gd")

var house_id := 0
var manager                      # PropertyManager
var _label: Label3D


func setup() -> void:
	var b := MeshBuilder.new(house_id * 13 + 5)
	var wood := Color(0.42, 0.31, 0.2)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), Vector3(0.1, 1.4, 0.1), wood.darkened(0.15), false, MeshBuilder.K_WOOD, 1)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.22, 0.07)), Vector3(0.95, 0.62, 0.05), wood.lightened(0.05), false, MeshBuilder.K_PLANKS, 0)
	for nx in [-0.4, 0.4]:
		var x: float = nx
		b.box(Transform3D(Basis.IDENTITY, Vector3(x, 1.46, 0.1)), Vector3(0.04, 0.04, 0.02), Color(0.14, 0.14, 0.16), false, MeshBuilder.K_IRON)
	add_child(b.build("Cartel"))

	_label = Label3D.new()
	_label.position = Vector3(0.0, 1.22, 0.1)
	_label.pixel_size = 0.0042
	_label.font_size = 30
	_label.outline_size = 8
	_label.modulate = Color(0.97, 0.93, 0.8)
	_label.outline_modulate = Color(0.1, 0.06, 0.02)
	_label.width = 260.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)

	# Cuerpo solo para apuntarle (capa 16: el jugador lo atraviesa pero el rayo lo ve)
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.set_meta("piece", self)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.7, 0.3)
	cs.shape = box
	cs.position = Vector3(0.0, 1.22, 0.08)
	body.add_child(cs)
	add_child(body)

	if manager != null:
		manager.changed.connect(func(id: int): if id == house_id: refresh())
	refresh()


func refresh() -> void:
	if manager == null or _label == null:
		return
	if manager.is_free(house_id):
		_label.text = "SE ALQUILA\n%d monedas\npor %d días" % [manager.PRICE, manager.DAYS]
	else:
		_label.text = "ALQUILADA\nvence en\n%d días" % manager.days_left(house_id)


func get_prompt(_tool_id: String = "axe") -> String:
	var pl = get_tree().get_first_node_in_group("player")
	if manager.is_free(house_id):
		return "\n[E] Alquilar esta casa (%d monedas, %d días)" % [manager.PRICE, manager.DAYS]
	if pl != null and manager.is_owner(house_id, pl):
		var door = manager.houses[house_id]["door"]
		if door.broken:
			return "\n[E] Reparar la puerta (%d %s)" % [manager.REPAIR_COST, manager.REPAIR_ITEM]
		return "\n[E] Renovar el alquiler (%d monedas) · vence en %d días" % [manager.PRICE, manager.days_left(house_id)]
	return "\n@Alquilada · vence en %d días" % manager.days_left(house_id)


func interact(player) -> void:
	var problem := ""
	if manager.is_free(house_id) or not manager.is_owner(house_id, player):
		problem = manager.rent(house_id, player)
	else:
		var door = manager.houses[house_id]["door"]
		if door.broken:
			problem = manager.repair(house_id, player)
		else:
			problem = manager.rent(house_id, player)
	if problem != "" and player.builder != null:
		player.builder.notice.emit(problem)
