class_name UiKit
extends RefCounted

const COLOR_BG := Color("F3F1EA")
const COLOR_SURFACE := Color("FFFFFF")
const COLOR_HEADER := Color("1F4B43")
const COLOR_ACCENT := Color("E07A3D")
const COLOR_ACCENT_DARK := Color("C45D28")
const COLOR_TEAL := Color("2F6F66")
const COLOR_TEXT := Color("1C1917")
const COLOR_MUTED := Color("6B7280")
const COLOR_SUCCESS := Color("3F7D4E")
const COLOR_WARN := Color("B45309")
const COLOR_LINE := Color("E5E0D6")

const FONT_BODY := 28
const FONT_MUTED := 26
const FONT_CARD := 30
const FONT_SECTION := 34
const FONT_TITLE := 42
const FONT_HERO := 48
const FONT_BUTTON := 28
const FONT_HEADER := 34

const PAGE_MARGIN := 20
const CARD_PAD := 16


static func apply_root(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func content_width_for(root: Control) -> float:
	return maxf(300.0, root.size.x - float(PAGE_MARGIN * 2))


## Manual word wrap. We avoid Label autowrap because inside a
## ScrollContainer it often gets ~0 width and draws one letter per line.
static func wrap_text(text: String, width_px: float, font_size: int) -> String:
	if text.is_empty():
		return text
	var font: Font = ThemeDB.fallback_font
	var lines: PackedStringArray = PackedStringArray()
	# Preserve intentional newlines first.
	for paragraph in text.split("\n"):
		if paragraph.is_empty():
			lines.append("")
			continue
		var current := ""
		for word in paragraph.split(" ", false):
			var candidate := word if current.is_empty() else "%s %s" % [current, word]
			var measured := font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			if measured <= width_px or current.is_empty():
				current = candidate
			else:
				lines.append(current)
				current = word
		if not current.is_empty():
			lines.append(current)
	return "\n".join(lines)


static func make_background() -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COLOR_BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


static func make_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return scroll


static func make_vbox(separation: int = 14) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", separation)
	return box


static func make_margin(left: int = PAGE_MARGIN, top: int = 16, right: int = PAGE_MARGIN, bottom: int = 28) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin


static func make_label(text: String, size: int = FONT_BODY, color: Color = COLOR_TEXT, boldish: bool = false, wrap_width: float = 0.0) -> Label:
	var label := Label.new()
	var display := text
	if wrap_width > 0.0:
		display = wrap_text(text, wrap_width, size)
	label.text = display
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if boldish:
		label.add_theme_color_override("font_color", color)
	return label


static func make_button(text: String, accent: bool = false, height: int = 76, wrap_width: float = 0.0) -> Button:
	var button := Button.new()
	var display := text
	if wrap_width > 0.0:
		display = wrap_text(text, wrap_width - float(CARD_PAD * 2), FONT_BUTTON)
	button.text = display
	var line_count := display.count("\n") + 1
	button.custom_minimum_size = Vector2(0, maxi(height, 36 + line_count * 36))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_button(button, accent)
	return button


static func make_ghost_button(text: String, height: int = 68) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.set_border_width_all(2)
	normal.border_color = COLOR_TEAL
	normal.set_corner_radius_all(16)
	normal.content_margin_left = CARD_PAD
	normal.content_margin_right = CARD_PAD
	normal.content_margin_top = 12
	normal.content_margin_bottom = 12
	var hover := normal.duplicate()
	hover.bg_color = Color(COLOR_TEAL.r, COLOR_TEAL.g, COLOR_TEAL.b, 0.08)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", COLOR_TEAL)
	button.add_theme_font_size_override("font_size", FONT_BUTTON)
	return button


static func _style_button(button: Button, accent: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_ACCENT if accent else COLOR_SURFACE
	normal.set_corner_radius_all(16)
	normal.content_margin_left = CARD_PAD
	normal.content_margin_right = CARD_PAD
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	if not accent:
		normal.set_border_width_all(1)
		normal.border_color = COLOR_LINE
	var hover := normal.duplicate()
	hover.bg_color = COLOR_ACCENT_DARK if accent else Color("F8F6F1")
	var pressed := normal.duplicate()
	pressed.bg_color = COLOR_ACCENT_DARK if accent else Color("EFEDE6")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color.WHITE if accent else COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE if accent else COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", Color.WHITE if accent else COLOR_TEXT)
	button.add_theme_font_size_override("font_size", FONT_BUTTON)


static func make_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_SURFACE
	style.set_corner_radius_all(18)
	style.content_margin_left = CARD_PAD
	style.content_margin_right = CARD_PAD
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	style.set_border_width_all(1)
	style.border_color = COLOR_LINE
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func make_graphic_slot(label_text: String, min_height: int = 140, fill: Color = Color("D8E7E3"), wrap_width: float = 0.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, min_height)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(20)
	style.set_border_width_all(2)
	style.border_color = Color(COLOR_TEAL.r, COLOR_TEAL.g, COLOR_TEAL.b, 0.25)
	style.content_margin_left = 12
	style.content_margin_right = 12
	panel.add_theme_stylebox_override("panel", style)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var label := make_label(label_text, FONT_MUTED, COLOR_TEAL, false, wrap_width)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(label)
	panel.add_child(center)
	return panel


static func make_header_bar() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_HEADER
	style.set_corner_radius_all(18)
	style.content_margin_left = CARD_PAD
	style.content_margin_right = CARD_PAD
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func make_line_edit(placeholder: String, text: String = "") -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.text = text
	edit.custom_minimum_size = Vector2(0, 68)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", FONT_BODY)
	return edit


static func make_option() -> OptionButton:
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(0, 68)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.clip_text = true
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	option.add_theme_font_size_override("font_size", FONT_BODY)
	return option


static func make_spin(min_value: float, max_value: float, value: float, step: float = 1.0) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.value = value
	spin.step = step
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.custom_minimum_size = Vector2(0, 68)
	spin.add_theme_font_size_override("font_size", FONT_BODY)
	return spin


static func make_slider(min_value: float, max_value: float, value: float, step: float = 1.0) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.value = value
	slider.step = step
	slider.rounded = true
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 48)
	slider.scrollable = true
	return slider


static func money(amount: float) -> String:
	return "$%.2f" % amount
