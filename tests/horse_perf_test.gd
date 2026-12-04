extends SceneTree
## Prueba lo que cuida el rendimiento de los caballos: distancia máxima de dibujo, sin sombra en crin y ojos,
## y que un caballo lejano no anima las patas.   godot --headless --path . -s res://tests/horse_perf_test.gd

const HF := preload("res://scripts/horse_factory.gd")
var _fails := 0


func _check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + (("  " + extra) if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	for saddled in [false, true]:
		var label := "con silla" if saddled else "sin silla"
		var h: Node3D = HF.make(1, saddled)
		var ok_range := true
		var ok_shadow := true
		var shells := 0
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			if mi.visibility_range_end <= 0.0:
				ok_range = false
			if str(mi.name).ends_with("_pelo"):
				shells += 1
				if mi.visibility_range_end != HF.SHELL_DISTANCE:
					ok_range = false
			elif mi.visibility_range_end != HF.VIEW_RANGE:
				ok_range = false
			var n := str(mi.name)
			if n in ["mane", "tail", "forelock", "eyes"] and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				ok_shadow = false
			if n == "body" and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				ok_shadow = false
		_check("caballo %s: toda malla tiene distancia máxima de dibujo (capas de pelo a %.0f m, el resto a %.0f m)" % [label, HF.SHELL_DISTANCE, HF.VIEW_RANGE], ok_range and shells > 0)
		_check("caballo %s: crin, cola y ojos no proyectan sombra, el cuerpo sí" % label, ok_shadow)
		h.free()

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await physics_frame
	var horses: Array = []
	for c in main.get_node("Horses").get_children():
		if c is CharacterBody3D and c.get("hitch") == null:
			horses.append(c)
	_check("hay caballos libres en el mundo", horses.size() >= 6, str(horses.size()))

	var player = main.get_node("Player")
	var near_h = horses[0]
	# el caballo más lejano de ese
	var far_h = horses[0]
	var best := 0.0
	for h in horses:
		var d: float = (h.global_position - near_h.global_position).length()
		if d > best:
			best = d
			far_h = h
	_check("hay un caballo a más de 250 m del otro", best > 250.0, "%.0f m" % best)
	player.global_position = near_h.global_position + Vector3(8, 0.5, 0)
	player.velocity = Vector3.ZERO
	await physics_frame
	for h in [near_h, far_h]:
		h._p["hip_fl"].rotation.x = 0.9    # una pose que la animación corrige si corre
	for i in 25:
		await physics_frame
	var near_moved := absf(near_h._p["hip_fl"].rotation.x - 0.9) > 0.05
	var far_still := absf(far_h._p["hip_fl"].rotation.x - 0.9) < 0.0001
	_check("el caballo cercano sigue animándose", near_moved)
	_check("el caballo lejano (más allá de %.0f m) no anima" % 190.0, far_still)

	print("")
	print("TODO BIEN" if _fails == 0 else "FALLAS: %d" % _fails)
	quit(1 if _fails > 0 else 0)
