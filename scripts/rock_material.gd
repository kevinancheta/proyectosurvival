extends RefCounted
## Material de las rocas con vetas de mineral (shader en shaders/rock.gdshader).
## Las rocas del mundo se dibujan con un MultiMesh: instance_color() da el color que hay que poner a cada copia
## (alfa = número del mineral / 8, alfa 0 = roca común). Los trozos de mineral sueltos usan make_for_ore().

const SHADER := preload("res://shaders/rock.gdshader")

## Color de la veta de cada mineral (el mismo que se ve en los iconos de la mochila).
const VEIN_COLORS := {
	"Hierro": Color(0.69, 0.34, 0.20),
	"Plata": Color(0.84, 0.86, 0.91),
	"Cobre": Color(0.87, 0.50, 0.26),
	"Estaño": Color(0.58, 0.67, 0.78),
	"Oro": Color(0.96, 0.76, 0.20),
	"Carbón": Color(0.10, 0.10, 0.12),
	"Azufre": Color(0.93, 0.85, 0.24),
}
const DEFAULT_VEIN := Color(0.80, 0.80, 0.80)


static func has_veins(item: String) -> bool:
	return VEIN_COLORS.has(item)


static func vein_color(item: String) -> Color:
	return VEIN_COLORS.get(item, DEFAULT_VEIN)


## Número del mineral en el shader (el color de cada veta está en rock.gdshader, función vein_color).
## Se guarda como id/8 en el canal alfa de cada copia del MultiMesh: el alfa no pasa por ninguna conversión de
## color (los canales rojo, verde y azul sí, y distintas versiones de Godot lo hacen distinto).
const ORE_IDS := {"Hierro": 1, "Plata": 2, "Cobre": 3, "Estaño": 4, "Oro": 5, "Carbón": 6, "Azufre": 7}


## Color de una copia del MultiMesh de rocas: ore = "" para una roca común. "tone" ya no se usa (el gris de
## cada roca sale de su posición, dentro del shader); se deja para no cambiar quien llama a esta función.
static func instance_color(ore: String, _tone: float = 1.0) -> Color:
	if not ORE_IDS.has(ore):
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(0.0, 0.0, 0.0, float(ORE_IDS[ore]) / 8.0)


## Material para el MultiMesh de rocas.
static func make() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m


## Material para un trozo de mineral suelto. object_scale: 1 / radio de la malla (para que las vetas tengan el
## mismo tamaño relativo que en las rocas).
static func make_for_ore(item: String, object_scale: float = 1.0) -> ShaderMaterial:
	var m := make()
	var c := vein_color(item)
	m.set_shader_parameter("use_override", true)
	m.set_shader_parameter("override_color", Color(c.r, c.g, c.b, 1.0))
	m.set_shader_parameter("object_scale", object_scale)
	m.set_shader_parameter("override_seed", randf())
	return m
