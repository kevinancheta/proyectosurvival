extends Resource
## Un objeto del juego (herramienta, arma, material, comida...). Se guarda como un archivo .tres en data/items/.
## Para agregar un objeto nuevo alcanza con crear un .tres nuevo: no hace falta tocar código.
## (Se generan desde tools/catalogo/generar.py, pero se pueden editar a mano en el editor de Godot.)

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var description := ""
@export var category := ""          # herramienta, arma_cc, arma_dist, municion, armadura, escudo, ropa, material, comida, ...
@export var tier := 1               # etapa tecnológica (1 a 5)
@export var stack := 1              # cuántos entran en un casillero (1 = no se apila)
@export var weight := 0.0           # kg por unidad
@export var value := 0              # valor base en monedas
@export var durability := 0         # usos/golpes antes de romperse (0 = no se gasta)
@export var repairable := true
@export var icon := ""              # nombre del PNG en assets/icons (sin .png)
@export var color := Color(0.65, 0.65, 0.65)   # color del círculo que se dibuja si falta el ícono
@export var model := ""             # ruta del modelo 3D en la mano o en el suelo ("" = el genérico)
@export var tool_id := ""           # qué acción habilita al equiparlo (axe, pickaxe, hammer, powder, lockpick, melee, ranged...)
@export var slot := ""              # dónde se equipa: mano, cabeza, torso, piernas, pies, manos, espalda, cintura, escudo, hombros
@export var stats: Dictionary = {}  # estadísticas propias del tipo (daño, alcance, abrigo, protección...)
@export var legacy_names := PackedStringArray()   # nombres que usaba el juego antes (por compatibilidad: "Tronco")
@export var blueprint := ""         # plano necesario para fabricarlo ("" = ninguno)
@export var implemented := false    # true cuando el juego ya sabe usar este objeto


func is_tool() -> bool:
	return tool_id != ""


func is_equipable() -> bool:
	return slot != "" or tool_id != ""
