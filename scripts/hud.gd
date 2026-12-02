extends CanvasLayer
## Interfaz del juego (antes vivía dentro de main.gd): reloj, mira, texto de lo que apuntás, avisos "+1 Tronco",
## barra de herramientas con iconos, mochila rápida abajo a la izquierda y mochila con casilleros (Tab o I).
## Uso: var hud = HudScript.new(); add_child(hud); hud.setup(player, day_night)

const ItemDB := preload("res://scripts/item_db.gd")

const TOOLS := ["axe", "pickaxe", "plan", "hammer"]
const GRID_COLUMNS := 6
const GRID_MIN_SLOTS := 24      # casilleros que se dibujan aunque estén vacíos
const SLOT_SIZE := 76.0
const HOTBAR_ICON := 52.0
const CHIP_ICON := 30.0

const COL_TEXT := Color(0.95, 0.92, 0.82)
const COL_BG := Color(0.05, 0.05, 0.04, 0.55)
const COL_BORDER := Color(1.0, 1.0, 1.0, 0.12)
const COL_ACTIVE := Color(1.0, 0.82, 0.40, 1.0)

var _player
var _day_night

var _clock_label: Label
var _target_label: Label
var _build_label: Label
var _msg_box: VBoxContainer
var _chips: VBoxContainer          # mochila rápida (iconos + cantidades)
var _panel: PanelContainer         # mochila grande con casilleros
var _grid: GridContainer
var _count_label: Label
var _hotbar_styles := {}
var _open := false


func setup(player, day_night, property_manager = null) -> void:
	_player = player
	_day_night = day_night
	layer = 1
	_build_top()
	_build_center()
	_build_hotbar()
	_build_chips()
	_build_inventory_panel()

	_player.target_changed.connect(_on_target_changed)
	_player.collected.connect(_on_collected)
	_player.tool_changed.connect(_refresh_hotbar)
	_player.builder.notice.connect(_show_message)
	if property_manager != null:
		property_manager.notice.connect(_show_message)   # avisos de alquiler, llaves y puertas
	_player.builder.info_changed.connect(func(t: String): _build_label.text = t)
	_player.inventory.changed.connect(_refresh_inventory)
	_refresh_hotbar(_player.current_tool)
	_refresh_inventory()


func _process(_delta: float) -> void:
	if _clock_label != null and _day_night != null:
		_clock_label.text = "Día %d  ·  %s" % [_day_night.day, _day_night.get_clock_text()]
	# Si el mouse volvió al juego (clic fuera de la mochila), la mochila se cierra sola.
	if _open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_TAB or key.keycode == KEY_I:
			_set_open(not _open)
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE and _open:
			_set_open(false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # Esc suelta el mouse, como siempre


# ---------------------------------------------------------------- armado

func _build_top() -> void:
	_clock_label = _make_label(24)
	_clock_label.position = Vector2(16, 12)
	add_child(_clock_label)

	var help := _make_label(15)
	help.position = Vector2(16, 48)
	help.text = "WASD moverte  ·  Shift correr  ·  Espacio saltar  ·  Clic izquierdo golpear  ·  1 / 2 / 3 / 4 cambiar herramienta (3 = plano para construir, 4 = martillo para mejorar)  ·  E usar / colocar puerta o ventana  ·  F quitar o cambiar puerta o ventana  ·  G poner barril de pólvora  ·  Tab mochila  ·  Esc soltar el mouse"
	add_child(help)


func _build_center() -> void:
	# Mira en el centro de la pantalla
	var dot := ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.8)
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 0.5
	dot.anchor_bottom = 0.5
	dot.offset_left = -2.0
	dot.offset_right = 2.0
	dot.offset_top = -2.0
	dot.offset_bottom = 2.0
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dot)

	# Qué estás apuntando ("Talar árbol", "Picar roca")
	_target_label = _make_label(18)
	_target_label.anchor_left = 0.5
	_target_label.anchor_right = 0.5
	_target_label.anchor_top = 0.5
	_target_label.anchor_bottom = 0.5
	_target_label.offset_left = -300.0
	_target_label.offset_right = 300.0
	_target_label.offset_top = 16.0
	_target_label.offset_bottom = 44.0
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_target_label)

	# Qué pieza estás por construir (solo con el plano)
	_build_label = _make_label(17)
	_build_label.anchor_left = 0.5
	_build_label.anchor_right = 0.5
	_build_label.anchor_top = 1.0
	_build_label.anchor_bottom = 1.0
	_build_label.offset_left = -420.0
	_build_label.offset_right = 420.0
	_build_label.offset_top = -170.0
	_build_label.offset_bottom = -112.0
	_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_build_label)

	# Avisos tipo "+1 Tronco"
	_msg_box = VBoxContainer.new()
	_msg_box.anchor_left = 0.5
	_msg_box.anchor_right = 0.5
	_msg_box.anchor_top = 0.72
	_msg_box.anchor_bottom = 0.72
	_msg_box.offset_left = -160.0
	_msg_box.offset_right = 160.0
	_msg_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_msg_box)


## Herramientas, abajo al centro, con su icono.
func _build_hotbar() -> void:
	var bar := HBoxContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -320.0
	bar.offset_right = 320.0
	bar.offset_bottom = -16.0
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	for i in TOOLS.size():
		var tool_id: String = TOOLS[i]
		var style := _make_style(COL_BG, 6, 2)
		style.border_color = COL_BORDER
		style.content_margin_left = 10.0
		style.content_margin_right = 10.0
		style.content_margin_top = 6.0
		style.content_margin_bottom = 6.0

		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", style)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(box)

		box.add_child(_make_icon(ItemDB.tool_icon(tool_id), HOTBAR_ICON))

		var name_label := _make_label(15)
		name_label.text = "%d  %s" % [i + 1, ItemDB.tool_name(tool_id)]
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(name_label)

		bar.add_child(slot)
		_hotbar_styles[tool_id] = style


## Mochila rápida, abajo a la izquierda: un icono con su cantidad por cada tipo de objeto.
func _build_chips() -> void:
	var panel := PanelContainer.new()
	var style := _make_style(COL_BG, 6, 0)
	style.content_margin_left = 12.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 16.0
	panel.offset_bottom = -16.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	_chips = VBoxContainer.new()
	_chips.add_theme_constant_override("separation", 2)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_chips)


## Mochila grande con casilleros (se abre con Tab o I).
func _build_inventory_panel() -> void:
	_panel = PanelContainer.new()
	var style := _make_style(Color(0.06, 0.05, 0.04, 0.93), 8, 2)
	style.border_color = Color(0.85, 0.70, 0.40, 0.55)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 16.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.visible = false
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _make_label(22)
	title.text = "MOCHILA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count_label = _make_label(15)
	head.add_child(_count_label)

	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(_grid)

	var hint := _make_label(14)
	hint.text = "Pasá el mouse sobre un objeto para ver qué es  ·  Tab o I para cerrar"
	hint.modulate = Color(1.0, 1.0, 1.0, 0.7)
	box.add_child(hint)


# ------------------------------------------------------------- mochila

func _set_open(on: bool) -> void:
	_open = on
	_panel.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # para poder pasar el mouse por los objetos
		_refresh_grid()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh_inventory() -> void:
	_refresh_chips()
	if _open:
		_refresh_grid()


func _refresh_chips() -> void:
	_clear(_chips)
	var items: Dictionary = _player.inventory.items
	if items.is_empty():
		var empty := _make_label(16)
		empty.text = "Mochila vacía"
		empty.modulate = Color(1.0, 1.0, 1.0, 0.7)
		_chips.add_child(empty)
		return
	var names := items.keys()
	names.sort_custom(func(a, b): return ItemDB.order_of(a) < ItemDB.order_of(b))
	for item in names:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_make_icon(ItemDB.icon(item), CHIP_ICON))
		var count := _make_label(18)
		count.text = "×%d" % int(items[item])
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(count)
		_chips.add_child(row)


func _refresh_grid() -> void:
	_clear(_grid)
	var slots: Array = _player.inventory.slots()
	var total := maxi(GRID_MIN_SLOTS, int(ceil(float(slots.size()) / GRID_COLUMNS)) * GRID_COLUMNS)
	for i in total:
		if i < slots.size():
			_grid.add_child(_make_slot(String(slots[i]["item"]), int(slots[i]["count"])))
		else:
			_grid.add_child(_make_slot("", 0))
	_count_label.text = "%d casilleros ocupados" % slots.size()


## Un casillero: fondo, icono y cantidad. Con item = "" queda vacío.
func _make_slot(item: String, count: int) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	slot.mouse_filter = Control.MOUSE_FILTER_STOP if item != "" else Control.MOUSE_FILTER_IGNORE

	var bg := Panel.new()
	var style := _make_style(Color(0.14, 0.12, 0.10, 0.9) if item != "" else Color(0.10, 0.09, 0.08, 0.7), 5, 1)
	style.border_color = Color(1.0, 1.0, 1.0, 0.14)
	bg.add_theme_stylebox_override("panel", style)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(bg)

	if item == "":
		return slot

	var icon := _make_icon(ItemDB.icon(item), SLOT_SIZE - 16.0)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 8.0
	icon.offset_top = 6.0
	icon.offset_right = -8.0
	icon.offset_bottom = -10.0
	slot.add_child(icon)

	var num := _make_label(17)
	num.text = "×%d" % count
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.anchor_left = 1.0
	num.anchor_right = 1.0
	num.anchor_top = 1.0
	num.anchor_bottom = 1.0
	num.offset_left = -52.0
	num.offset_right = -6.0
	num.offset_top = -26.0
	num.offset_bottom = -2.0
	slot.add_child(num)

	slot.tooltip_text = "%s\n%s\n(entran %d por casillero)" % [item, ItemDB.description(item), ItemDB.stack_size(item)]
	return slot


# ------------------------------------------------------ herramientas y avisos

func _refresh_hotbar(active: String) -> void:
	for id in _hotbar_styles:
		var style: StyleBoxFlat = _hotbar_styles[id]
		style.border_color = COL_ACTIVE if id == active else COL_BORDER


func _on_target_changed(text: String) -> void:
	if text == "":
		_target_label.text = ""
		return
	# La primera línea es la acción del clic; las siguientes (por ejemplo "[E] Abrir") van tal cual.
	# Las líneas que empiezan con "@" se muestran tal cual.
	var lines := text.split("\n")
	for i in lines.size():
		if lines[i].begins_with("@"):
			lines[i] = lines[i].substr(1)
		elif i == 0 and lines[i] != "":
			lines[i] = "Clic izquierdo: " + lines[i]
	_target_label.text = "\n".join(lines).strip_edges()


func _on_collected(item: String, amount: int) -> void:
	_show_message("+%d %s" % [amount, item], ItemDB.icon(item))


func _show_message(text: String, icon: Texture2D = null) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon != null:
		row.add_child(_make_icon(icon, 30.0))
	var label := _make_label(20)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(label)
	_msg_box.add_child(row)
	var tw := row.create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(row, "modulate:a", 0.0, 0.6)
	tw.tween_callback(row.queue_free)


# ------------------------------------------------------------------ ayudas

func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", COL_TEXT)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 5)
	return label


func _make_icon(tex: Texture2D, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _make_style(color: Color, radius: int, border: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if border > 0:
		style.set_border_width_all(border)
	return style


## Saca todos los hijos de un contenedor (sin esperar al final del cuadro, para que no se acumulen).
func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
