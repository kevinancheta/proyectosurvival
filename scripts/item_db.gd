extends RefCounted
## Cómo se ve cada objeto en la mochila (ícono, color) y cuántos entran en un casillero.
## Desde la etapa E1 los datos salen del catálogo (data/items/*.tres, ver scripts/crafting/items.gd); este archivo
## quedó como fachada para que el resto del juego siga llamando igual: ItemDB.info("Tronco"), ItemDB.icon("Tronco")...
## Acepta tanto los nombres de siempre ("Tronco") como los ids nuevos ("tronco", "hacha_piedra").

const Items := preload("res://scripts/crafting/items.gd")

const ICON_DIR := "res://assets/icons/"
const DEFAULT_STACK := 20
const DEFAULT_COLOR := Color(0.65, 0.65, 0.65)

## Orden de siempre para mostrar la mochila resumida (los que no estén acá van al final).
const ORDER := ["palo", "tronco", "piedra", "hierro", "plata", "cobre", "estano", "oro", "carbon", "azufre", "moneda", "ganzua"]

static var _cache: Dictionary = {}


static func info(item: String) -> Dictionary:
	var d = Items.get_item(item)
	if d != null:
		return {"icon": String(d.icon), "stack": int(d.stack), "color": d.color, "desc": String(d.description)}
	if item.begins_with("Llave de la casa"):
		return {"icon": "key", "stack": 1, "color": Color(0.80, 0.68, 0.30),
			"desc": "Abre y cierra la puerta de tu casa alquilada."}
	return {"icon": "", "stack": DEFAULT_STACK, "color": DEFAULT_COLOR, "desc": ""}


## Nombre que ve el jugador ("hacha_piedra" -> "Hacha de piedra").
static func display_name(item: String) -> String:
	return Items.display_name(item)


static func stack_size(item: String) -> int:
	return int(info(item)["stack"])


static func description(item: String) -> String:
	return String(info(item)["desc"])


## Durabilidad con la que sale un objeto nuevo (-1 = no se gasta).
static func default_durability(item: String) -> float:
	var d = Items.get_item(item)
	if d != null and d.durability > 0:
		return float(d.durability)
	return -1.0


## Herramienta que habilita al equiparlo ("axe", "pickaxe"...) o "" si no es una herramienta.
static func tool_id_of(item: String) -> String:
	var d = Items.get_item(item)
	return String(d.tool_id) if d != null else ""


static func is_equipable(item: String) -> bool:
	return tool_id_of(item) != ""


## Las herramientas y armas de uso diario van a la barra rápida; las que se gastan al usarlas (barril, ganzúa)
## van a la mochila y hay que equiparlas a propósito.
static func prefers_hotbar(item: String) -> bool:
	var t := tool_id_of(item)
	return t != "" and t != "powder" and t != "lockpick"


## Posición del objeto en la mochila resumida (para ordenar).
static func order_of(item: String) -> int:
	var i := ORDER.find(Items.resolve(item))
	return i if i >= 0 else ORDER.size()


static func icon(item: String) -> Texture2D:
	var data := info(item)
	return _load_icon(String(data["icon"]), data["color"])


static func tool_name(tool_id: String) -> String:
	return {"axe": "Hacha", "pickaxe": "Pico", "hammer": "Martillo", "powder": "Barril", "lockpick": "Ganzúa"}.get(tool_id, tool_id)


## Carga el PNG del ícono. Si el archivo falta (o Godot todavía no lo importó), dibuja un círculo de color.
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
