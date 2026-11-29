extends SceneTree
## Dibuja una vista aérea del mapa (regiones + relieve) en /tmp/mapa.png y muestra estadísticas.
##   godot --headless --path . -s res://tools/preview_map.gd
const WM := preload("res://scripts/world_map.gd")
func _init() -> void:
	var n := 500
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var step: float = WM.WORLD_SIZE / n
	var half: float = WM.WORLD_SIZE / 2.0
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	var t0 := Time.get_ticks_msec()
	for j in n:
		for i in n:
			hs[j * n + i] = WM.height(-half + i * step, -half + j * step)
	print("alturas: ", Time.get_ticks_msec() - t0, " ms para ", n * n, " puntos")
	var mn := 1e9; var mx := -1e9
	for v in hs:
		mn = minf(mn, v); mx = maxf(mx, v)
	print("altura min/max: ", mn, " / ", mx)
	var wet := 0
	var inland := 0
	for j in n:
		for i in n:
			var x2 := -half + i * step
			var z2 := -half + j * step
			if absf(x2) < 900.0 and z2 < WM.coast_start(x2) - 60.0 and z2 > -700.0:
				inland += 1
				if hs[j * n + i] < WM.SEA_LEVEL:
					wet += 1
	print("puntos tierra adentro bajo el nivel del mar: ", wet, " de ", inland)
	for j in n:
		for i in n:
			var x := -half + i * step
			var z := -half + j * step
			var h := hs[j * n + i]
			var base: Color
			if h < WM.SEA_LEVEL:
				base = Color(0.15, 0.30, 0.55).lerp(Color(0.05, 0.12, 0.30), clampf((-h - 2.0) / 14.0, 0.0, 1.0))
			elif h > WM.SNOW_LINE:
				base = Color(0.95, 0.96, 1.0)
			else:
				var id := WM.region_at(x, z)
				match id:
					"cordillera_norte", "montanas_borde": base = Color(0.5, 0.48, 0.45)
					"costa_sur": base = Color(0.78, 0.72, 0.52)
					_: base = WM.REGIONS[id]["color"].lightened(0.1)
			# relieve (sombreado por pendiente hacia el noroeste)
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hu := hs[maxi(j - 1, 0) * n + i]
			var shade := clampf(0.5 + ((h - hl) + (h - hu)) * -0.11, 0.25, 1.15)
			img.set_pixel(i, j, base * shade)
	img.save_png("/tmp/mapa.png")
	for pt in [Vector2(0, 0), Vector2(70, 35), Vector2(125, -130), Vector2(-600, 50), Vector2(640, 110), Vector2(560, 610), Vector2(640, -470), Vector2(120, -900), Vector2(-300, 900), Vector2(700, 800), Vector2(-960, 0)]:
		print(pt, " -> ", WM.region_at(pt.x, pt.y), "  h=", snappedf(WM.height(pt.x, pt.y), 0.1))
	quit()
