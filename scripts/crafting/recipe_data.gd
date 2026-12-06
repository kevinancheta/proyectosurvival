extends Resource
## Una receta de fabricación (data/recipes/*.tres).

@export var id: StringName = &""
@export var result: StringName = &""        # id del objeto que se obtiene
@export var result_count := 1
@export var materials: Dictionary = {}      # id de objeto -> cantidad
@export var station: StringName = &""       # estación requerida ("" = a mano)
@export var time := 5.0                     # segundos de fabricación
@export var tier := 1                       # etapa tecnológica
@export var profession := ""                # quién gana experiencia al fabricarlo ("" = ninguna)
@export var skill_min := 0                  # nivel mínimo de la profesión
@export var unlock := "auto"                # auto = desde la etapa; plano = hace falta aprender el plano
@export var blueprint := ""                 # nombre del plano
@export var enabled := false                # true cuando esta receta ya está activa en el juego
