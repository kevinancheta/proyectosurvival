extends RefCounted
## Tabla de objetos del juego: cómo se ve cada uno en la mochila (icono, color) y cuántos entran en un casillero.
## Las claves son los mismos nombres que ya usan la recolección y la construcción ("Tronco", "Palo", "Piedra",
## "Hierro", "Plata", etc.), así que no hace falta tocar ningún otro script. Para agregar un objeto nuevo: sumalo a ITEMS
## (y a ORDER) y poné su icono en assets/icons/.

const ICON_DIR := "res://assets/icons/"

## icon: nombre del archivo en assets/icons (sin .png). stack: cuántos entran en un casillero.
const ITEMS := {
	"Palo": {"icon": "stick", "stack": 40, "color": Color(0.62, 0.48, 0.24),
		"desc": "Se saca de arbustos y árboles finos. Sirve para las piezas de paja."},
	"Tronco": {"icon": "log", "stack": 20, "color": Color(0.44, 0.30, 0.17),
		"desc": "Madera de los árboles. Sirve para mejorar piezas a madera y para fogatas."},
	"Piedra": {"icon": "stone", "stack": 30, "color": Color(0.52, 0.51, 0.50),
		"desc": "Sale de las rocas. Sirve para mejorar piezas a piedra y para fogatas."},
	"Hierro": {"icon": "ore_iron", "stack": 20, "color": Color(0.40, 0.27, 0.24),
		"desc": "Mineral de la Nieve y, en poca cantidad, de la Corona. Sirve para mejorar piezas a metal."},
	"Plata": {"icon": "ore_silver", "stack": 20, "color": Color(0.62, 0.66, 0.72),
		"desc": "Mineral de la Nieve. Un metal valioso."},
	"Cobre": {"icon": "ore_copper", "stack": 20, "color": Color(0.55, 0.36, 0.22),
		"desc": "Mineral del Pinar."},
	"Estaño": {"icon": "ore_tin", "stack": 20, "color": Color(0.50, 0.52, 0.50),
		"desc": "Mineral del Pantano."},
	"Oro": {"icon": "ore_gold", "stack": 20, "color": Color(0.72, 0.58, 0.20),
		"desc": "Mineral de las Baldías. Muy valioso."},
	"Carbón": {"icon": "ore_coal", "stack": 30, "color": Color(0.14, 0.14, 0.15),
		"desc": "Mineral de las Baldías."},
	"Moneda": {"icon": "", "stack": 100, "color": Color(0.85, 0.72, 0.25),
		"desc": "Sirve para alquilar casas."},
	"Ganzúa": {"icon": "", "stack": 5, "color": Color(0.55, 0.55, 0.58),
		"desc": "Abre cerraduras ajenas despacio (mantén E). Se puede romper."},
	"Barril de pólvora": {"icon": "", "stack": 5, "color": Color(0.16, 0.13, 0.12),
		"desc": "Mirá una puerta ajena y apretá G: mecha de 6 segundos. Daña mucho la puerta y empuja a quien esté cerca. Con E apagás la mecha."},
	"Azufre": {"icon": "ore_sulfur", "stack": 20, "color": Color(0.72, 0.68, 0.22),
		"desc": "Mineral de las Baldías."},
	"Puerta de paja": {"icon": "", "stack": 5, "color": Color(0.66, 0.52, 0.24),
		"desc": "Se coloca en un marco de puerta (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Puerta de madera": {"icon": "", "stack": 5, "color": Color(0.52, 0.38, 0.23),
		"desc": "Se coloca en un marco de puerta (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Puerta de piedra": {"icon": "", "stack": 5, "color": Color(0.46, 0.45, 0.43),
		"desc": "Se coloca en un marco de puerta (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Puerta de metal": {"icon": "", "stack": 5, "color": Color(0.38, 0.41, 0.46),
		"desc": "Se coloca en un marco de puerta (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Ventana de paja": {"icon": "", "stack": 5, "color": Color(0.62, 0.60, 0.38),
		"desc": "Se coloca en un marco de ventana (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Ventana de madera": {"icon": "", "stack": 5, "color": Color(0.42, 0.46, 0.56),
		"desc": "Se coloca en un marco de ventana (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Ventana de piedra": {"icon": "", "stack": 5, "color": Color(0.50, 0.56, 0.64),
		"desc": "Se coloca en un marco de ventana (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
	"Ventana de metal": {"icon": "", "stack": 5, "color": Color(0.40, 0.58, 0.78),
		"desc": "Se coloca en un marco de ventana (E). Abierta y sin candado se quita o se cambia por una mejor (F)."},
}

## Orden en que aparecen en la mochila (los que no estén acá van al final, por nombre).
const ORDER := ["Palo", "Tronco", "Piedra", "Hierro", "Plata", "Cobre", "Estaño", "Oro", "Carbón", "Azufre", "Moneda", "Ganzúa", "Barril de pólvora",
	"Puerta de paja", "Puerta de madera", "Puerta de piedra", "Puerta de metal",
	"Ventana de paja", "Ventana de madera", "Ventana de piedra", "Ventana de metal"]

const TOOLS := {
	"axe": {"name": "Hacha", "icon": "axe", "color": Color(0.60, 0.62, 0.66)},
	"pickaxe": {"name": "Pico", "icon": "pickaxe", "color": Color(0.60, 0.62, 0.66)},
	"plan": {"name": "Plano", "icon": "plan", "color": Color(0.88, 0.82, 0.62)},
	"hammer": {"name": "Martillo", "icon": "hammer", "color": Color(0.60, 0.62, 0.66)},
}

const DEFAULT_STACK := 20
const DEFAULT_COLOR := Color(0.65, 0.65, 0.65)

static var _cache: Dictionary = {}


static func info(item: String) -> Dictionary:
	if ITEMS.has(item):
		return ITEMS[item]
	if item.begins_with("Llave de la casa"):
		return {"icon": "", "stack": 1, "color": Color(0.80, 0.68, 0.30),
			"desc": "Abre y cierra la puerta de tu casa alquilada."}
	return {"icon": "", "stack": DEFAULT_STACK, "color": DEFAULT_COLOR, "desc": ""}


static func stack_size(item: String) -> int:
	return int(info(item)["stack"])


static func description(item: String) -> String:
	return String(info(item)["desc"])


## Posición del objeto en la mochila (para ordenar).
static func order_of(item: String) -> int:
	var i := ORDER.find(item)
	return i if i >= 0 else ORDER.size()


static func icon(item: String) -> Texture2D:
	var data := info(item)
	return _load_icon(String(data["icon"]), data["color"])


static func tool_name(tool_id: String) -> String:
	return String(TOOLS[tool_id]["name"]) if TOOLS.has(tool_id) else tool_id


static func tool_icon(tool_id: String) -> Texture2D:
	if tool_id == "plan" and not ResourceLoader.exists(ICON_DIR + "plan.png"):
		return _plan_icon()
	if TOOLS.has(tool_id):
		return _load_icon(String(TOOLS[tool_id]["icon"]), TOOLS[tool_id]["color"])
	return _load_icon("", DEFAULT_COLOR)


## Carga el PNG del icono. Si el archivo falta (o Godot todavía no lo importó), dibuja un círculo de color.
static func _load_icon(icon_name: String, color: Color) -> Texture2D:
	var key := icon_name + "|" + color.to_html()
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	var path := ICON_DIR + icon_name + ".png"
	if icon_name != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		tex = _placeholder(color)
	_cache[key] = tex
	return tex


static func _placeholder(color: Color) -> Texture2D:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center := Vector2(size * 0.5, size * 0.5)
	for y in size:
		for x in size:
			if Vector2(x, y).distance_to(center) < 26.0:
				img.set_pixel(x, y, color)
	return ImageTexture.create_from_image(img)


## Icono del plano dibujado por código (un papel con trazos), por si todavía no hay assets/icons/plan.png.
static func _plan_icon() -> Texture2D:
	if _cache.has("plan_proc"):
		return _cache["plan_proc"]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	img.fill_rect(Rect2i(10, 4, 44, 56), Color(0.45, 0.31, 0.18))
	img.fill_rect(Rect2i(14, 8, 36, 48), Color(0.88, 0.82, 0.62))
	var ink := Color(0.20, 0.34, 0.55)
	img.fill_rect(Rect2i(19, 15, 26, 3), ink)
	img.fill_rect(Rect2i(19, 24, 26, 3), ink)
	img.fill_rect(Rect2i(19, 34, 12, 14), ink)
	img.fill_rect(Rect2i(35, 34, 10, 8), ink)
	var tex := ImageTexture.create_from_image(img)
	_cache["plan_proc"] = tex
	return tex
