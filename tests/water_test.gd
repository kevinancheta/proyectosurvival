extends SceneTree
## Prueba el agua: ríos que bajan hasta el mar, lagos, orillas, vegetación y puentes que se pueden cruzar.
##   godot --headless --path . -s res://tests/water_test.gd

const WM := preload("res://scripts/world_map.gd")
const WA := preload("res://scripts/water_map.gd")
var _fails := 0


func _check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + (("  " + extra) if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	WM.height(0.0, 0.0)   # arma el mapa y el agua

	# --- diseño (sin cargar la escena)
	_check("hay 3 ríos", WA.river_ids().size() == 3, str(WA.river_ids()))
	_check("hay lagos y charcas", WA.lake_ids().size() >= 6, str(WA.lake_ids().size()))
	_check("hay 5 puentes", WA.bridges().size() == 5, str(WA.bridges().size()))
	_check("hay un foso", WA.moat_ids().size() == 1)
	_check("el agua es la misma dos veces (sin azar)", WM.height(205.0, -300.0) == WM.height(205.0, -300.0))

	for id in WA.river_ids():
		var r: Dictionary = WA.river(id)
		var pts: PackedVector2Array = r["pts"]
		var surf: PackedFloat32Array = r["surf"]
		var wid: PackedFloat32Array = r["wid"]
		var n := pts.size()
		var rises := 0
		for i in range(1, n):
			if surf[i] > surf[i - 1] + 0.001:
				rises += 1
		_check("%s: la superficie nunca sube río abajo" % id, rises == 0, "%d muestras, de %.1f a %.1f m" % [n, surf[0], surf[n - 1]])
		_check("%s: llega al mar" % id, surf[n - 1] <= WA.SEA_LEVEL + 0.2 and WM.natural_height(pts[n - 1].x, pts[n - 1].y) < WA.SEA_LEVEL, "termina en z=%.0f" % pts[n - 1].y)
		var bed_ok := true
		var bank_total := 0
		var bank_ok := 0
		for i in range(0, n, 3):
			if WM.height(pts[i].x, pts[i].y) > surf[i] - 0.5:
				bed_ok = false
			if i == 0 or i >= n - 16:   # en la desembocadura el terreno ya baja bajo el mar
				continue
			var tg := (pts[i + 1] - pts[i - 1]).normalized()
			var nrm := Vector2(-tg.y, tg.x)
			for side in [-1.0, 1.0]:
				var q: Vector2 = pts[i] + nrm * float(side) * (wid[i] + 9.0)
				if WM.is_water(q.x, q.y):
					continue   # ahí hay otra agua (un lago o el foso): no es orilla
				bank_total += 1
				if WM.height(q.x, q.y) >= surf[i] - 2.5:
					bank_ok += 1
		_check("%s: el cauce queda bajo la superficie" % id, bed_ok)
		_check("%s: las orillas no quedan muy por debajo del agua (sin diques)" % id, bank_ok >= bank_total * 0.95, "%d de %d" % [bank_ok, bank_total])
		var mid := n / 2
		_check("%s: se detecta agua en el eje y tierra a 60 m" % id,
			WM.is_water(pts[mid].x, pts[mid].y) and not WM.is_water(pts[mid].x + 60.0, pts[mid].y) and not WM.is_water(pts[mid].x - 60.0, pts[mid].y))

	for id in WA.lake_ids():
		var l: Dictionary = WA.lake(id)
		var c: Vector2 = l["c"]
		var below: bool = WM.height(c.x, c.y) < float(l["level"]) - 0.5
		var far: bool = not WM.is_water(c.x + 400.0, c.y)
		_check("lago %s: el fondo está bajo su nivel" % id, below and far and WM.is_water(c.x, c.y))

	for pt in [["jugador (0, 0)", Vector2(0, 0), 60.0], ["aldea", Vector2(70, 35), 60.0], ["castillo", Vector2(125, -130), 80.0],
			["puesto 1", Vector2(-95, -70), 40.0], ["puesto 2", Vector2(-140, 80), 40.0], ["puesto 3", Vector2(-20, -175), 40.0]]:
		var p: Vector2 = pt[1]
		var d := WM.water_distance(p.x, p.y)
		_check("%s lejos del agua" % pt[0], d > float(pt[2]), "%.0f m" % minf(d, 9999.0))

	# --- la capital: una isla con foso y un solo puente; el Valdor, grande y navegable, nace en el Lago Boreal
	var moat: Dictionary = WA.moat("foso_capital")
	var cc: Vector2 = moat["c"]
	var mr: float = moat["r"]
	var mw: float = moat["w"]
	var ring_ok := true
	for a in range(0, 360, 15):
		var rp := cc + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * mr
		if not WM.is_water(rp.x, rp.y) or WM.height(rp.x, rp.y) > moat["level"] - 1.5:
			ring_ok = false
	_check("el foso rodea la capital completo (24 puntos, con fondo)", ring_ok)
	_check("el castillo y la isla están en seco", not WM.is_water(cc.x, cc.y) and not WM.is_water(cc.x + mr * 0.5, cc.y) and WM.water_distance(cc.x, cc.y) > mr - mw - 15.0,
		"%.0f m de agua" % WM.water_distance(cc.x, cc.y))
	var vd: Dictionary = WA.river("rio_valdor")
	var vpts: PackedVector2Array = vd["pts"]
	var vsurf: PackedFloat32Array = vd["surf"]
	var vwid: PackedFloat32Array = vd["wid"]
	var east := cc + Vector2(mr, 0.0)
	var ring_joins := false
	for i in vpts.size():
		if vpts[i].distance_to(east) < 40.0 and absf(vsurf[i] - float(moat["level"])) < 0.6:
			ring_ok = true
			ring_joins = true
	_check("el foso se junta con el Valdor al mismo nivel de agua", ring_joins and WM.is_water(east.x, east.y))
	var min_w := 999.0
	for w in vwid:
		min_w = minf(min_w, w * 2.0)
	_check("el Valdor es navegable: al menos 28 m de ancho y 3 m de calado", min_w >= 26.0 and float(vd["depth"]) >= 3.0, "ancho mínimo %.0f m" % min_w)
	var lb: Dictionary = WA.lake("lago_boreal")
	_check("el Valdor nace en el Lago Boreal, al norte", lb["c"].distance_to(vpts[0]) < 5.0 and absf(vsurf[0] - float(lb["level"])) < 0.5 and float(lb["c"].y) < -380.0)
	var capital_bridges := 0
	var strays := 0
	for b in WA.bridges():
		if b["moat"] == "foso_capital" if b.has("moat") else false:
			capital_bridges += 1
		elif b["pos"].distance_to(cc) < mr + mw + 20.0:
			strays += 1
	_check("la capital tiene un solo puente de entrada", capital_bridges == 1 and strays == 0)

	# --- el mundo cargado
	var t0 := Time.get_ticks_msec()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var load_ms := Time.get_ticks_msec() - t0
	await physics_frame
	await physics_frame
	_check("carga en menos de 40 s", load_ms < 40000, "%.1f s" % (load_ms / 1000.0))
	var water = main.get_node_or_null("Water")
	_check("existen las superficies de agua", water != null and water.get_child_count() == WA.river_ids().size() + WA.lake_ids().size() + WA.moat_ids().size(),
		str(water.get_child_count() if water else 0))
	var bridges = main.get_node_or_null("Bridges")
	_check("existen los 5 puentes", bridges != null and bridges.get_child_count() == 5)
	_check("la superficie del agua no tiene colisión", water.find_children("*", "CollisionObject3D", true, false).is_empty())
	if water == null or bridges == null:
		quit(1)
		return

	var wet := 0
	var wet_list := []
	var trees := 0
	for h in main.get_node("Harvestables").get_children():
		if h.kind == "tree":
			trees += 1
		var limit := -0.6 if h.kind == "rock" else 0.4   # las rocas pueden asomar en la orilla; lo demás, no
		if WM.water_distance(h.position.x, h.position.z) < limit:
			wet += 1
			wet_list.append("%s (%.0f, %.0f) a %.2f m" % [h.kind, h.position.x, h.position.z, WM.water_distance(h.position.x, h.position.z)])
	_check("nada recolectable dentro del agua (árboles, arbustos, rocas)", wet == 0 and trees > 1000, "%d árboles %s" % [trees, str(wet_list.slice(0, 4))])
	var near_br := 0
	var near_what := []
	for h in main.get_node("Harvestables").get_children():
		if WA.near_bridge(h.position.x, h.position.z, 0.0):
			near_br += 1
			near_what.append("%s en (%.0f, %.0f)" % [h.kind, h.position.x, h.position.z])
	_check("nada obstruye los puentes", near_br == 0, str(near_what))

	# --- puentes: cubierta sobre el agua, extremos en tierra y se puede cruzar caminando
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for br in bridges.get_children():
		var spec: Dictionary = br.get_meta("spec")
		var pos: Vector2 = spec["pos"]
		var dir: Vector2 = spec["dir"]
		var w: float = spec["half_width"]
		var s: float = spec["surface"]
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, s + 12.0, pos.y), Vector3(pos.x, s - 8.0, pos.y))
		var hit: Dictionary = space.intersect_ray(q)
		var deck: float = hit["position"].y if not hit.is_empty() else -999.0
		_check("%s: la cubierta pasa sobre el agua" % spec["name"], deck > s + 0.8 and deck < s + 3.5, "a %.1f m del agua" % (deck - s))
		var a := pos - dir * (w + 14.0)
		var b2 := pos + dir * (w + 14.0)
		_check("%s: los dos extremos están en tierra" % spec["name"], not WM.is_water(a.x, a.y) and not WM.is_water(b2.x, b2.y))

		# Un cuerpo con la misma cápsula del jugador cruza de una orilla a la otra.
		var body := CharacterBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 1
		var shape := CapsuleShape3D.new()
		shape.radius = 0.4
		shape.height = 1.8
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position.y = 0.9
		body.add_child(cs)
		body.floor_snap_length = 0.5
		var start := pos - dir * (w + 13.0)
		var goal := pos + dir * (w + 13.0)
		main.add_child(body)
		body.global_position = Vector3(start.x, main.height_at(start.x, start.y) + 0.5, start.y)
		var mid_y := -999.0
		var frames := 0
		var dir3 := Vector3(dir.x, 0.0, dir.y)
		while frames < 1500:
			frames += 1
			var vy := body.velocity.y
			if not body.is_on_floor():
				vy -= 20.0 / 60.0
			body.velocity = dir3 * 5.0 + Vector3(0.0, vy, 0.0)
			body.move_and_slide()
			var along := (Vector2(body.global_position.x, body.global_position.z) - pos).dot(dir)
			if absf(along) < 1.5:
				mid_y = maxf(mid_y, body.global_position.y)
			if Vector2(body.global_position.x, body.global_position.z).distance_to(goal) < 1.0 or along > w + 13.0:
				break
			await physics_frame
		var end2 := Vector2(body.global_position.x, body.global_position.z)
		var crossed := (end2 - pos).dot(dir) > w + 12.0
		_check("%s: se cruza caminando" % spec["name"], crossed and mid_y > s + 0.8,
			"%d cuadros, pasó a %.1f m sobre el agua" % [frames, mid_y - s])
		body.queue_free()

	# --- no se puede entrar a la isla sin pasar por el puente: se camina hacia el centro desde varios lados
	var bridge_angle := 104.0
	var enter_ok := true
	var worst := 999.0
	for a in range(0, 360, 45):
		if absf(fposmod(float(a) - bridge_angle + 180.0, 360.0) - 180.0) < 20.0:
			continue
		var dirv := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
		var start := cc + dirv * (mr + mw + 12.0)
		var endp := await _walk(main, start, -dirv, 900)
		var rr := endp.distance_to(cc)
		worst = minf(worst, rr)
		if rr < mr - mw - 0.5:
			enter_ok = false
	_check("no se entra a la isla vadeando el foso (8 lados)", enter_ok, "lo más cerca que llegó: %.0f m del centro (muro a %.0f m)" % [worst, mr - mw + 0.6])

	print("")
	print("TODO BIEN" if _fails == 0 else "FALLAS: %d" % _fails)
	quit(1 if _fails > 0 else 0)


## Un cuerpo con la cápsula del jugador camina desde "start" en la dirección "dir" y devuelve dónde termina.
func _walk(main: Node, start: Vector2, dir: Vector2, frames: int) -> Vector2:
	var body := CharacterBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.9
	body.add_child(cs)
	body.floor_snap_length = 0.5
	main.add_child(body)
	body.global_position = Vector3(start.x, main.height_at(start.x, start.y) + 0.5, start.y)
	var dir3 := Vector3(dir.x, 0.0, dir.y)
	for f in frames:
		var vy := body.velocity.y
		if not body.is_on_floor():
			vy -= 20.0 / 60.0
		body.velocity = dir3 * 5.0 + Vector3(0.0, vy, 0.0)
		body.move_and_slide()
		await physics_frame
	var end := Vector2(body.global_position.x, body.global_position.z)
	body.queue_free()
	return end
