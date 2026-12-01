extends Control
## Menú circular para elegir qué construir, como el de Rust. Lo maneja el Builder:
## se abre al mantener el clic derecho con el plano, el mouse elige el sector y al soltar queda elegida la pieza.
## Solo dibuja: no sabe nada de reglas ni de materiales (el Builder le pasa la lista ya armada).

const COL_BG := Color(0.06, 0.05, 0.04, 0.82)
const COL_CURRENT := Color(0.42, 0.34, 0.16, 0.92)
const COL_HOVER := Color(0.78, 0.22, 0.16, 0.95)
const COL_LINE := Color(1.0, 1.0, 1.0, 0.18)
const COL_TEXT := Color(0.95, 0.92, 0.82)
const COL_ICON := Color(0.93, 0.88, 0.74)
const COL_BAD := Color(1.0, 0.50, 0.40)
const COL_GOLD := Color(1.0, 0.82, 0.40)

const R_OUT := 250.0
const R_IN := 100.0
const DEADZONE := 60.0           # cerca del centro no se elige nada (queda la pieza de siempre)
const GAP := 0.014               # separación entre sectores (radianes)

var items: Array = []            # [{"id", "name", "full", "cost", "afford", "needs"}]
var current := 0                 # pieza elegida hasta ahora
var hover := -1                  # sector bajo el mouse (-1 = ninguno)
var is_open := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(list: Array, cur: int) -> void:
	items = list
	current = cur
	hover = -1
	is_open = true
	visible = true
	queue_redraw()


## Cierra el menú y devuelve el sector que estaba señalado (-1 si ninguno).
func close() -> int:
	var picked := hover
	is_open = false
	visible = false
	hover = -1
	return picked


func _process(_delta: float) -> void:
	if not is_open:
		return
	var h := pick_at(get_viewport().get_mouse_position() - size * 0.5)
	if h != hover:
		hover = h
		queue_redraw()


## Qué sector corresponde a un desplazamiento desde el centro (-1 si está en la zona muerta).
func pick_at(offset: Vector2) -> int:
	if items.is_empty() or offset.length() < DEADZONE:
		return -1
	var step := TAU / items.size()
	var a := fposmod(offset.angle() + PI * 0.5 + step * 0.5, TAU)
	return int(a / step) % items.size()


# ---------------------------------------------------------------- dibujo

func _draw() -> void:
	if not is_open or items.is_empty():
		return
	var c := size * 0.5
	var n := items.size()
	var step := TAU / n
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.28))

	for i in n:
		var mid := -PI * 0.5 + i * step
		var pts := _ring_sector(c, R_IN, R_OUT, mid - step * 0.5 + GAP, mid + step * 0.5 - GAP)
		var col := COL_BG
		if i == hover:
			col = COL_HOVER
		elif i == current:
			col = COL_CURRENT
		draw_colored_polygon(pts, col)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, COL_GOLD if i == current else COL_LINE, 2.0 if i == current else 1.0, true)

		var mp := c + Vector2.from_angle(mid) * (R_IN + R_OUT) * 0.5
		var item: Dictionary = items[i]
		_draw_icon(String(item["id"]), mp + Vector2(0.0, -16.0), COL_ICON if bool(item["afford"]) else COL_BAD)
		draw_string(font, mp + Vector2(-60.0, 30.0), String(item["name"]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 14, COL_TEXT)
		draw_string(font, mp + Vector2(-60.0, 47.0), String(item["cost"]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12,
			COL_TEXT if bool(item["afford"]) else COL_BAD)

	# Centro: la pieza señalada (o la elegida) con su costo y lo que necesita.
	draw_circle(c, R_IN - 10.0, COL_BG)
	var show := hover if hover >= 0 else current
	var info: Dictionary = items[show]
	draw_string(font, c + Vector2(-90.0, -26.0), String(info["full"]), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 18, COL_GOLD)
	draw_string(font, c + Vector2(-90.0, -2.0), String(info["cost"]), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 14,
		COL_TEXT if bool(info["afford"]) else COL_BAD)
	draw_string(font, c + Vector2(-90.0, 22.0), "Necesita:", HORIZONTAL_ALIGNMENT_CENTER, 180.0, 12, COL_LINE.lightened(0.6))
	draw_string(font, c + Vector2(-90.0, 38.0), String(info["needs"]), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 11, COL_TEXT)
	draw_string(font, c + Vector2(-100.0, R_OUT + 34.0), "Mové el mouse y soltá el clic derecho para elegir", HORIZONTAL_ALIGNMENT_CENTER, 200.0, 14, COL_TEXT)


## Sector de anillo (entre dos radios y dos ángulos) como polígono.
func _ring_sector(c: Vector2, r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 14
	for k in steps + 1:
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, float(k) / steps)) * r1)
	for k in steps + 1:
		pts.append(c + Vector2.from_angle(lerpf(a1, a0, float(k) / steps)) * r0)
	return pts


## Iconos sencillos hechos con formas, uno por pieza.
func _draw_icon(id: String, p: Vector2, col: Color) -> void:
	match id:
		"floor":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 2), p + Vector2(0, -8), p + Vector2(24, 2), p + Vector2(0, 12)]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 2), p + Vector2(0, 12), p + Vector2(0, 20), p + Vector2(-24, 10)]), col.darkened(0.35))
			draw_colored_polygon(PackedVector2Array([p + Vector2(24, 2), p + Vector2(0, 12), p + Vector2(0, 20), p + Vector2(24, 10)]), col.darkened(0.2))
		"wall":
			draw_rect(Rect2(p + Vector2(-24, -16), Vector2(48, 34)), col, false, 2.0)
			draw_line(p + Vector2(-24, -5), p + Vector2(24, -5), col, 1.5)
			draw_line(p + Vector2(-24, 6), p + Vector2(24, 6), col, 1.5)
			draw_line(p + Vector2(-8, -16), p + Vector2(-8, -5), col, 1.5)
			draw_line(p + Vector2(8, -5), p + Vector2(8, 6), col, 1.5)
			draw_line(p + Vector2(-8, 6), p + Vector2(-8, 18), col, 1.5)
		"door":
			draw_rect(Rect2(p + Vector2(-14, -18), Vector2(28, 38)), col, false, 2.5)
			draw_line(p + Vector2(0, -18), p + Vector2(0, 20), col, 1.5)
			draw_circle(p + Vector2(7, 3), 2.5, col)
		"roof":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-26, 12), p + Vector2(0, -16), p + Vector2(26, 12)]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, 12), p + Vector2(0, -2), p + Vector2(14, 12)]), COL_BG)
		"palisade":
			for k in 5:
				var x := -20.0 + k * 10.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(x - 4, 18), p + Vector2(x - 4, -8), p + Vector2(x, -18), p + Vector2(x + 4, -8), p + Vector2(x + 4, 18)]), col)
		"campfire":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 8), p + Vector2(0, -20), p + Vector2(9, 8)]), col)
			draw_line(p + Vector2(-22, 16), p + Vector2(18, 8), col, 4.0)
			draw_line(p + Vector2(-18, 8), p + Vector2(22, 16), col, 4.0)
		"window":
			draw_rect(Rect2(p + Vector2(-24, -16), Vector2(48, 34)), col, false, 2.0)
			draw_rect(Rect2(p + Vector2(-9, -8), Vector2(18, 16)), col, false, 2.0)
			draw_line(p + Vector2(0, -8), p + Vector2(0, 8), col, 1.5)
			draw_line(p + Vector2(-9, 0), p + Vector2(9, 0), col, 1.5)
		"deck":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-26, 0), p + Vector2(0, -12), p + Vector2(26, 0), p + Vector2(0, 12)]), col)
			draw_line(p + Vector2(-20, 6), p + Vector2(-20, 20), col, 3.0)
			draw_line(p + Vector2(20, 6), p + Vector2(20, 20), col, 3.0)
			draw_line(p + Vector2(0, 12), p + Vector2(0, 24), col, 3.0)
		"stairs":
			for k in 4:
				draw_rect(Rect2(p + Vector2(-24 + k * 12, 14 - k * 9), Vector2(12, 6 + k * 9)), col)
		_:
			draw_circle(p, 14.0, col)
