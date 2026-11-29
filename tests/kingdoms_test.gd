extends SceneTree
## Prueba los seis reinos: a qué reino pertenece cada lugar, qué mineral da cada uno y que la construcción
## de metal pide hierro.   godot --headless --path . -s res://tests/kingdoms_test.gd

const WM := preload("res://scripts/world_map.gd")
const K := preload("res://scripts/kingdoms.gd")
const C := preload("res://scripts/build_catalog.gd")
var _fails := 0


func _check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + (("  " + extra) if extra != "" else ""))
	if not ok:
		_fails += 1


func _init() -> void:
	_check("hay 6 reinos", K.ids().size() == 6, str(K.ids()))
	_check("la capital es de la Corona", WM.kingdom_at(125.0, -130.0) == "corona" and K.CROWN == "corona")
	var samples := {
		"corona": [Vector2(70, 35), Vector2(0, 0), Vector2(-300, 900), Vector2(100, 880)],
		"nieve": [Vector2(-300, -930), Vector2(120, -900), Vector2(500, -950)],
		"bosque": [Vector2(-600, 50), Vector2(-960, 0), Vector2(-900, 500)],
		"pinar": [Vector2(640, 110), Vector2(960, 100)],
		"baldias": [Vector2(640, -470), Vector2(960, -300)],
		"pantano": [Vector2(560, 610), Vector2(700, 800), Vector2(960, 700)],
	}
	for id in samples:
		var ok := true
		var bad := ""
		for p in samples[id]:
			if WM.kingdom_at(p.x, p.y) != id:
				ok = false
				bad = "%s -> %s" % [p, WM.kingdom_at(p.x, p.y)]
		_check("lugares del reino %s" % id, ok, bad)

	# cada reino tiene sede dentro de su territorio, animales, y los minerales que dijimos
	for id in K.ids():
		var d: Dictionary = K.KINGDOMS[id]
		var seat: Vector2 = d["seat"]
		_check("%s: la sede está en su territorio, en tierra firme" % id,
			WM.kingdom_at(seat.x, seat.y) == id and WM.height(seat.x, seat.y) > WM.SEA_LEVEL + 2.0 and not WM.is_water(seat.x, seat.y),
			"%s h=%.1f" % [seat, WM.height(seat.x, seat.y)])
		_check("%s: tiene animales y recursos propios" % id, d["fauna"].size() >= 3 and d["materials"].size() >= 1)
		for ore in d["ores"]:
			_check("%s: el mineral %s tiene color" % [id, ore], K.ORE_COLORS.has(ore))
	var expect := {"nieve": ["Hierro", "Plata"], "pinar": ["Cobre"], "baldias": ["Carbón", "Oro", "Azufre"], "pantano": ["Estaño"], "corona": ["Hierro"], "bosque": []}
	for id in expect:
		var got: Array = K.KINGDOMS[id]["ores"].keys()
		got.sort()
		var want: Array = expect[id].duplicate()
		want.sort()
		_check("%s: minerales %s" % [id, str(want)], got == want, str(got))
	var seen := {}
	for i in 400:
		seen[K.pick_ore("nieve", i / 400.0)] = true
	_check("la Nieve da hierro y plata", seen.has("Hierro") and seen.has("Plata") and seen.size() == 2, str(seen.keys()))
	_check("el Bosque no tiene vetas", K.pick_ore("bosque", 0.5) == "" and WM.ore_chance(-600.0, 50.0) == 0.0)
	_check("el nivel Metal de la construcción pide hierro", C.TIER_ITEM[3] == "Hierro")

	# el mundo cargado: cada roca con mineral lleva uno de su reino
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var per := {}
	var wrong := 0
	var ores := 0
	for h in main.get_node("Harvestables").get_children():
		if h.kind == "rock" and h.ore_drops > 0:
			ores += 1
			var kid := WM.kingdom_at(h.position.x, h.position.z)
			per[kid] = int(per.get(kid, 0)) + 1
			if not K.KINGDOMS[kid]["ores"].has(h.ore_item):
				wrong += 1
	_check("hay rocas con mineral en el mundo", ores > 50, "%d rocas  %s" % [ores, str(per)])
	_check("cada roca con mineral es del reino donde está", wrong == 0, str(wrong))
	_check("el Bosque no tiene rocas con mineral", int(per.get("bosque", 0)) == 0)
	_check("la Nieve y las Baldías son las más ricas en mineral", int(per.get("nieve", 0)) + int(per.get("baldias", 0)) > ores * 0.5)

	print("")
	print("TODO BIEN" if _fails == 0 else "FALLAS: %d" % _fails)
	quit(1 if _fails > 0 else 0)
