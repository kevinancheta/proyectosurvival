extends CanvasLayer
## Interfaz del juego (antes vivía dentro de main.gd): reloj, mira, texto de lo que apuntás, avisos "+1 Tronco",
## barra de herramientas con iconos, mochila rápida abajo a la izquierda y mochila con casilleros (Tab o I).
## Uso: var hud = HudScript.new(); add_child(hud); hud.setup(player, day_night)

const ItemDB := preload("res://scripts/item_db.gd")
const Items := preload("res://scripts/crafting/items.gd")
const SlotScript := preload("res://scripts/inventory_slot.gd")
const CraftingServiceScript := preload("res://scripts/crafting/crafting_service.gd")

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
var _hotbar_slots: Array = []      # los 6 casilleros de la barra rápida (dibujo, sin mouse)
var _slot_nodes: Array = []        # los 30 casilleros interactivos de la mochila grande
var _menu: PopupMenu               # menú del clic derecho
var _menu_slot := -1
var _split_panel: PanelContainer   # selector de cantidad para dividir
var _split_slider: HSlider
var _split_label: Label
var _split_slot := -1
var _crafting                      # servicio de fabricación
var _recipe_list: ItemList
var _recipe_info: RichTextLabel
var _craft_btn: Button
var _craft_bar: ProgressBar
var _recipes_shown: Array = []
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
	_player.inventory.selected_changed.connect(func(_i): _refresh_hotbar())
	_player.builder.notice.connect(_show_message)
	if property_manager != null:
		property_manager.notice.connect(_show_message)   # avisos de alquiler, llaves y puertas
	_player.builder.info_changed.connect(func(t: String): _build_label.text = t)
	_player.inventory.changed.connect(_refresh_inventory)
	_crafting = CraftingServiceScript.new()
	_crafting.inventory = _player.inventory
	add_child(_crafting)
	_crafting.progress.connect(func(f: float): _craft_bar.value = f * 100.0)
	_crafting.finished.connect(func(r): _show_message("Fabricaste: %s" % Items.display_name(String(r.result)), ItemDB.icon(String(r.result))); _refresh_recipes())
	_crafting.failed.connect(func(t: String): _show_message(t))
	_refresh_hotbar()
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
	help.text = "WASD moverte  ·  Shift correr  ·  Espacio saltar  ·  Clic izquierdo golpear  ·  1 a 6 elegir de la barra  ·  Q tirar  ·  E usar  ·  Tab mochila (arrastrar, clic derecho, doble clic)  ·  Esc soltar el mouse"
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

	# Qué pieza estás por construir (solo con el martillo)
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


func _build_hotbar() -> void:
	var bar := HBoxContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -300.0
	bar.offset_right = 300.0
	bar.offset_bottom = -16.0
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	for i in 6:
		var style := _make_style(COL_BG, 6, 2)
		style.border_color = COL_BORDER
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(84.0, 84.0)
		slot.add_theme_stylebox_override("panel", style)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(holder)

		var icon := _make_icon(null, HOTBAR_ICON)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 8.0
		icon.offset_top = 6.0
		icon.offset_right = -8.0
		icon.offset_bottom = -14.0
		holder.add_child(icon)
		var num := _make_label(14)
		num.text = str(i + 1)
		num.position = Vector2(4.0, 0.0)
		num.modulate = Color(1.0, 0.9, 0.6, 0.9)
		holder.add_child(num)
		var count := _make_label(16)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.anchor_left = 1.0
		count.anchor_right = 1.0
		count.anchor_top = 1.0
		count.anchor_bottom = 1.0
		count.offset_left = -48.0
		count.offset_right = -4.0
		count.offset_top = -26.0
		count.offset_bottom = -2.0
		holder.add_child(count)
		var wear := ColorRect.new()
		wear.anchor_top = 1.0
		wear.anchor_bottom = 1.0
		wear.offset_left = 4.0
		wear.offset_top = -7.0
		wear.offset_bottom = -3.0
		wear.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(wear)
		bar.add_child(slot)
		_hotbar_slots.append({"style": style, "icon": icon, "count": count, "wear": wear})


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


func _build_inventory_panel() -> void:
	_panel = PanelContainer.new()
	var style := _make_style(Color(0.06, 0.05, 0.04, 0.94), 8, 2)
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

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	_panel.add_child(cols)

	# --- columna izquierda: casilleros
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	cols.add_child(box)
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
	_slot_nodes.clear()
	for i in _player.inventory.SLOT_COUNT:
		var sl := Control.new()
		sl.set_script(SlotScript)
		_grid.add_child(sl)
		sl.setup(i, _player.inventory, self, SLOT_SIZE)
		_slot_nodes.append(sl)

	var hint := _make_label(13)
	hint.text = "Arrastrá para mover o juntar · fuera de la mochila: tirar · doble clic: equipar · clic derecho: más · Tab o I: cerrar"
	hint.modulate = Color(1.0, 1.0, 1.0, 0.7)
	hint.custom_minimum_size = Vector2(6 * (SLOT_SIZE + 6.0), 0.0)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)

	# --- columna derecha: fabricar a mano
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(330.0, 0.0)
	cols.add_child(right)
	var rt := _make_label(22)
	rt.text = "FABRICAR"
	right.add_child(rt)
	var sub := _make_label(13)
	sub.text = "A mano (sin estación de trabajo)"
	sub.modulate = Color(1.0, 1.0, 1.0, 0.7)
	right.add_child(sub)
	_recipe_list = ItemList.new()
	_recipe_list.custom_minimum_size = Vector2(330.0, 190.0)
	_recipe_list.max_columns = 1
	_recipe_list.icon_mode = ItemList.ICON_MODE_LEFT
	_recipe_list.fixed_icon_size = Vector2i(28, 28)
	_recipe_list.add_theme_font_size_override("font_size", 16)
	_recipe_list.item_selected.connect(func(_i): _refresh_recipe_info())
	right.add_child(_recipe_list)
	_recipe_info = RichTextLabel.new()
	_recipe_info.bbcode_enabled = true
	_recipe_info.fit_content = true
	_recipe_info.scroll_active = false
	_recipe_info.custom_minimum_size = Vector2(330.0, 130.0)
	_recipe_info.add_theme_font_size_override("normal_font_size", 15)
	_recipe_info.add_theme_font_size_override("bold_font_size", 17)
	right.add_child(_recipe_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	_craft_btn = Button.new()
	_craft_btn.text = "Fabricar"
	_craft_btn.custom_minimum_size = Vector2(120.0, 36.0)
	_craft_btn.pressed.connect(_on_craft_pressed)
	row.add_child(_craft_btn)
	_craft_bar = ProgressBar.new()
	_craft_bar.show_percentage = false
	_craft_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_bar.custom_minimum_size = Vector2(0.0, 22.0)
	_craft_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_craft_bar)

	# --- menú del clic derecho y selector para dividir
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(_on_menu_pressed)
	add_child(_menu)
	_build_split_panel()


# ------------------------------------------------------------- mochila

func _set_open(on: bool) -> void:
	_open = on
	_panel.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # para poder usar el mouse sobre los casilleros
		_refresh_grid()
		_refresh_recipes()
	else:
		_split_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh_inventory() -> void:
	_refresh_chips()
	_refresh_hotbar()
	if _open:
		_refresh_grid()
		_refresh_recipes()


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
	for sl in _slot_nodes:
		sl.refresh()
	var used := 0
	for sc in _player.inventory.slots:
		if sc != null:
			used += 1
	_count_label.text = "%d / %d casilleros" % [used, _player.inventory.SLOT_COUNT]





# ------------------------------------------------------ herramientas y avisos

func _refresh_hotbar() -> void:
	var inv = _player.inventory
	for i in _hotbar_slots.size():
		var h: Dictionary = _hotbar_slots[i]
		var st: StyleBoxFlat = h["style"]
		st.border_color = COL_ACTIVE if i == inv.selected else COL_BORDER
		var sc = inv.slot_at(i)
		var icon: TextureRect = h["icon"]
		var count: Label = h["count"]
		var wear: ColorRect = h["wear"]
		if sc == null:
			icon.texture = null
			count.text = ""
			wear.visible = false
			continue
		icon.texture = ItemDB.icon(sc["id"])
		count.text = "×%d" % int(sc["count"]) if int(sc["count"]) > 1 else ""
		var d = Items.get_item(sc["id"])
		if float(sc["dur"]) >= 0.0 and d != null and d.durability > 0:
			var frac := float(sc["dur"]) / float(d.durability)
			wear.visible = true
			wear.offset_right = 4.0 + 76.0 * clampf(frac, 0.0, 1.0)
			wear.color = Color(0.4, 0.85, 0.4) if frac > 0.5 else (Color(0.95, 0.75, 0.25) if frac > 0.2 else Color(0.9, 0.3, 0.25))
		else:
			wear.visible = false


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


# ------------------------------------------------- acciones sobre casilleros (las llaman los casilleros)

## Clic derecho sobre un casillero: abre el menú con lo que se puede hacer con ese objeto.
func open_slot_menu(index: int) -> void:
	var sc = _player.inventory.slot_at(index)
	if sc == null:
		return
	_menu_slot = index
	_menu.clear()
	var id: String = sc["id"]
	var n := int(sc["count"])
	if ItemDB.is_equipable(id):
		_menu.add_item("Equipar", 1)
	if n > 1:
		_menu.add_item("Dividir…", 2)
		_menu.add_item("Tirar 1", 3)
	_menu.add_item("Tirar todo" if n > 1 else "Tirar", 4)
	_menu.popup_on_parent(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


func _on_menu_pressed(id: int) -> void:
	var i := _menu_slot
	match id:
		1:
			equip_slot(i)
		2:
			_open_split(i)
		3:
			_player.drop_slot(i, 1)
		4:
			_player.drop_slot(i, -1)


## Doble clic: equipa lo que se pueda equipar.
func equip_slot(index: int) -> void:
	var sc = _player.inventory.slot_at(index)
	if sc == null:
		return
	if _player.inventory.equip(index):
		_show_message("Equipado: %s" % ItemDB.display_name(sc["id"]) if _player.inventory.selected_item().get("id", "") == sc["id"] else "Equipado")
	else:
		_show_message("%s no se puede equipar" % ItemDB.display_name(sc["id"]))


## Se arrastró un objeto fuera de la mochila: se tira entero.
func drop_slot_item(index: int) -> void:
	_player.drop_slot(index, -1)


func _build_split_panel() -> void:
	_split_panel = PanelContainer.new()
	_split_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.07, 0.05, 0.97), 8, 2))
	_split_panel.anchor_left = 0.5
	_split_panel.anchor_right = 0.5
	_split_panel.anchor_top = 0.5
	_split_panel.anchor_bottom = 0.5
	_split_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_split_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_split_panel.visible = false
	add_child(_split_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(300.0, 0.0)
	_split_panel.add_child(box)
	var t := _make_label(20)
	t.text = "Dividir"
	box.add_child(t)
	_split_label = _make_label(16)
	box.add_child(_split_label)
	_split_slider = HSlider.new()
	_split_slider.step = 1.0
	_split_slider.value_changed.connect(func(_v): _update_split_label())
	box.add_child(_split_slider)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var ok := Button.new()
	ok.text = "Dividir"
	ok.pressed.connect(_confirm_split)
	row.add_child(ok)
	var cancel := Button.new()
	cancel.text = "Cancelar"
	cancel.pressed.connect(func(): _split_panel.visible = false)
	row.add_child(cancel)


func _open_split(index: int) -> void:
	var sc = _player.inventory.slot_at(index)
	if sc == null or int(sc["count"]) < 2:
		return
	_split_slot = index
	_split_slider.min_value = 1.0
	_split_slider.max_value = float(int(sc["count"]) - 1)
	_split_slider.value = float(int(sc["count"]) / 2)
	_update_split_label()
	_split_panel.visible = true


func _update_split_label() -> void:
	var sc = _player.inventory.slot_at(_split_slot)
	if sc == null:
		return
	var n := int(_split_slider.value)
	_split_label.text = "%s: queda %d y se separan %d" % [ItemDB.display_name(sc["id"]), int(sc["count"]) - n, n]


func _confirm_split() -> void:
	_split_panel.visible = false
	var e: int = _player.inventory.split(_split_slot, int(_split_slider.value))
	if e < 0:
		_show_message("No hay lugar para dividir")


# ------------------------------------------------------------------ fabricación a mano

func _refresh_recipes() -> void:
	var keep := ""
	var sel := _recipe_list.get_selected_items()
	if not sel.is_empty() and sel[0] < _recipes_shown.size():
		keep = String(_recipes_shown[sel[0]].id)
	_recipes_shown = Items.recipes_at("")
	_recipe_list.clear()
	var select_idx := 0
	for i in _recipes_shown.size():
		var r = _recipes_shown[i]
		var res := String(r.result)
		var n := int(r.result_count)
		var text := Items.display_name(res) + (" ×%d" % n if n > 1 else "")
		var idx := _recipe_list.add_item(text, ItemDB.icon(res))
		if _crafting.can_craft(r):
			_recipe_list.set_item_custom_fg_color(idx, Color(0.75, 0.95, 0.7))
		else:
			_recipe_list.set_item_custom_fg_color(idx, Color(0.62, 0.6, 0.55))
		if String(r.id) == keep:
			select_idx = i
	if not _recipes_shown.is_empty():
		_recipe_list.select(select_idx)
	_refresh_recipe_info()


func _selected_recipe():
	var sel := _recipe_list.get_selected_items()
	if sel.is_empty() or sel[0] >= _recipes_shown.size():
		return null
	return _recipes_shown[sel[0]]


func _refresh_recipe_info() -> void:
	var r = _selected_recipe()
	if r == null:
		_recipe_info.text = ""
		_craft_btn.disabled = true
		return
	var res := String(r.result)
	var d = Items.get_item(res)
	var t := "[b]%s[/b]" % Items.display_name(res)
	if int(r.result_count) > 1:
		t += "  ×%d" % int(r.result_count)
	t += "\n"
	if d != null and String(d.description) != "":
		t += "[color=#bbbbbb]%s[/color]\n" % String(d.description)
	t += "Tiempo: %d s\n[b]Materiales:[/b]\n" % int(r.time)
	for m in r.materials:
		var need := int(r.materials[m])
		var have: int = _player.inventory.get_count(String(m))
		var col := "#9be27f" if have >= need else "#e07a6a"
		t += "  [color=%s]%d / %d  %s[/color]\n" % [col, have, need, Items.display_name(String(m))]
	_recipe_info.text = t
	_craft_btn.disabled = _crafting.is_busy() or not _crafting.can_craft(r)


func _on_craft_pressed() -> void:
	var r = _selected_recipe()
	if r != null:
		_crafting.start(r)
		_craft_btn.disabled = true
