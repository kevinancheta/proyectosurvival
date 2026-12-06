extends Resource
## Una estación de trabajo (data/stations/*.tres): fogata, mesa de trabajo, fragua, yunque...

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var description := ""
@export var tier := 1
@export var build_cost: Dictionary = {}     # id de objeto -> cantidad, para construirla
@export var requires_near := PackedStringArray()   # otras estaciones que tienen que estar cerca (el yunque pide la fragua)
@export var enabled := false                # true cuando el juego ya permite construirla
