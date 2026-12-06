extends Control
## Un casillero de la mochila grande. Se puede arrastrar a otro casillero (mover, juntar o intercambiar), arrastrar
## fuera de la mochila (tirar), doble clic (equipar) y clic derecho (menú: equipar, dividir, tirar).

const ItemDB := preload("res://scripts/item_db.gd")
const Items := preload("res://scripts/crafting/items.gd")

const COL_ACTIVE := Color(1.0, 0.82, 0.40, 1.0)
const QUALITY_COLORS := [Color(0.55, 0.55, 0.55), Color(1, 1, 1, 0.14), Color(0.45, 0.85, 0.45), Color(0.45, 0.65, 1.0), Color(0.80, 0.50, 1.0)]
const QUALITY_NAMES := ["Rudimentaria", "Común", "Buena", "Superior", "Excepcional"]

var index := 0
var inventory
var hud
var _style: StyleBoxFlat
var _icon: TextureRect
var _count: Label
var _wear: ColorRect
var _num: Label
var _dragging := false


func setup(i: int, inv, hud_node, slot_size: float) -> void:
	index = i
	inventory = inv
	hud = hud_node
	custom_minimum_size = Vector2(slot_size, slot_size)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := Panel.new()
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.12, 0.10, 0.09, 0.9)
	_style.set_corner_radius_all(5)
	_style.set_border_width_all(2)
	_style.border_color = QUALITY_COLORS[1]
	bg.add_theme_stylebox_override("panel", _style)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 8.0
	_icon.offset_top = 6.0
	_icon.offset_right = -8.0
	_icon.offset_bottom = -12.0
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_count = _label(17)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.anchor_left = 1.0
	_count.anchor_right = 1.0
	_count.anchor_top = 1.0
	_count.anchor_bottom = 1.0
	_count.offset_left = -52.0
	_count.offset_right = -6.0
	_count.offset_top = -28.0
	_count.offset_bottom = -4.0
	add_child(_count)

	_num = _label(13)
	_num.position = Vector2(6.0, 2.0)
	_num.modulate = Color(1.0, 0.9, 0.6, 0.9)
	add_child(_num)
	if i < inventory.HOTBAR_COUNT:
		_num.text = str(i + 1)

	_wear = ColorRect.new()
	_wear.anchor_top = 1.0
	_wear.anchor_bottom = 1.0
	_wear.offset_left = 6.0
	_wear.offset_top = -8.0
	_wear.offset_bottom = -4.0
	_wear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wear)
	refresh()


func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func refresh() -> void:
	var s = inventory.slot_at(index)
	var active: bool = index == inventory.selected and index < inventory.HOTBAR_COUNT
	if s == null:
		_icon.texture = null
		_count.text = ""
		_wear.visible = false
		_style.bg_color = Color(0.09, 0.08, 0.07, 0.7)
		_style.border_color = COL_ACTIVE if active else QUALITY_COLORS[1]
		tooltip_text = ""
		return
	var id: String = s["id"]
	_icon.texture = ItemDB.icon(id)
	_count.text = "×%d" % int(s["count"]) if int(s["count"]) > 1 else ""
	_style.bg_color = Color(0.15, 0.13, 0.10, 0.92)
	var q := clampi(int(s["quality"]), 0, 4)
	_style.border_color = COL_ACTIVE if active else QUALITY_COLORS[q]
	var d = Items.get_item(id)
	var lines := PackedStringArray([ItemDB.display_name(id)])
	if d != null and d.tier > 0:
		lines.append("%s · etapa %d" % [String(d.category).capitalize(), d.tier])
	if ItemDB.description(id) != "":
		lines.append(ItemDB.description(id))
	if float(s["dur"]) >= 0.0 and d != null and d.durability > 0:
		var frac := float(s["dur"]) / float(d.durability)
		_wear.visible = true
		_wear.offset_right = 6.0 + (size.x - 12.0) * clampf(frac, 0.0, 1.0)
		_wear.color = Color(0.4, 0.85, 0.4) if frac > 0.5 else (Color(0.95, 0.75, 0.25) if frac > 0.2 else Color(0.9, 0.3, 0.25))
		lines.append("Durabilidad: %d / %d" % [int(ceil(float(s["dur"]))), d.durability])
	else:
		_wear.visible = false
	if q != 1:
		lines.append("Calidad: " + QUALITY_NAMES[q])
	if d != null and d.weight > 0.0:
		lines.append("Peso: %s kg" % str(snapped(d.weight, 0.01)))
	if ItemDB.stack_size(id) > 1:
		lines.append("Entran %d por casillero" % ItemDB.stack_size(id))
	tooltip_text = "\n".join(lines)


func _get_drag_data(_at: Vector2) -> Variant:
	var s = inventory.slot_at(index)
	if s == null:
		return null
	_dragging = true
	var preview := TextureRect.new()
	preview.texture = ItemDB.icon(s["id"])
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(56.0, 56.0)
	preview.size = Vector2(56.0, 56.0)
	preview.modulate = Color(1, 1, 1, 0.85)
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = Vector2(-28.0, -28.0)
	set_drag_preview(holder)
	return {"slot": index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.has("slot")


func _drop_data(_at: Vector2, data: Variant) -> void:
	inventory.move(int(data["slot"]), index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and inventory.slot_at(index) != null:
			hud.open_slot_menu(index)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click and inventory.slot_at(index) != null:
			hud.equip_slot(index)
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragging:
		_dragging = false
		# Si se soltó donde no hay un casillero (fuera de la mochila), el objeto se tira al suelo.
		if not get_viewport().gui_is_drag_successful():
			hud.drop_slot_item(index)
