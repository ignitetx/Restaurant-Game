extends Control

enum Screen {
	START,
	NEW_SETUP,
	HOME,
	NEW_LOCATION,
	LOCATION_HUB,
	COMPUTER,
	LOCATIONS,
	MENU,
	STORAGE,
	ORDER,
	PAYABLES,
	EMPLOYEES,
	FINANCES,
	LOANS,
	DAY_SUMMARY,
}

var _stack: Array[int] = []
var _content: Control
var _toast: Label
var _page_box: VBoxContainer
var _page_width: float = 380.0
var _day_summary_report: Dictionary = {}
var _day_summary_animating: bool = false
var _popup_dim: ColorRect
var _popup_panel: PanelContainer
var _viewing_location_id: String = ""
var _applicants: Array = []
var _theme_option: OptionButton
var _logo_option: OptionButton
var _name_input: LineEdit
var _facility_option: OptionButton
var _supplier_option: OptionButton
var _ingredient_option: OptionButton
var _qty_spin: SpinBox
var _price_spin: SpinBox
var _selected_recipe_id: String = ""
var _menu_detail_recipe_id: String = ""
var _selected_payable_id: String = ""
var _order_step: int = 0
var _order_ingredient_id: String = ""
var _order_supplier_id: String = ""
var _order_qty: float = 20.0
var _order_total_label: Label
var _order_tier_label: Label
var _order_qty_label: Label
var _order_slider: HSlider
var _ignore_state_changed: bool = false
var _order_overlay: Control
var _office_layer: Control
var _nav_layer: Control
var _office_payables_btn: BaseButton
var _office_cash_label: Label
var _office_income_label: Label


func _ready() -> void:
	UiKit.apply_root(self)
	add_child(UiKit.make_background())
	var margin := UiKit.make_margin(0, 0, 0, 0)
	add_child(margin)

	_office_layer = Control.new()
	_office_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_office_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	margin.add_child(_office_layer)

	_content = Control.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_content)

	_nav_layer = Control.new()
	_nav_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nav_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_nav_layer)

	_toast = UiKit.make_label("", UiKit.FONT_MUTED, UiKit.COLOR_HEADER, false, 300.0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast.offset_top = -80
	_toast.offset_bottom = -12
	_toast.offset_left = 20
	_toast.offset_right = -20
	add_child(_toast)

	resized.connect(_on_root_resized)
	GameState.state_changed.connect(_on_state_changed)
	GameState.message_emitted.connect(_on_message)
	GameState.week_advanced.connect(_on_week_advanced)
	GameState.day_advanced.connect(_on_day_advanced)

	_page_width = UiKit.content_width_for(self)
	if GameState.business.game_started:
		_open(Screen.HOME, true)
	else:
		_open(Screen.START, true)


func _on_root_resized() -> void:
	var new_width := UiKit.content_width_for(self)
	if absf(new_width - _page_width) < 12.0:
		return
	_page_width = new_width
	if not _stack.is_empty():
		_render(_stack[_stack.size() - 1])


func _on_state_changed() -> void:
	if _ignore_state_changed:
		return
	if _stack.is_empty():
		return
	var screen: int = _stack[_stack.size() - 1]
	if _is_in_game_screen(screen):
		_rebuild_office()
		_rebuild_nav(screen)
	if screen != Screen.HOME:
		_render(screen)
	elif screen == Screen.HOME:
		_clear_overlay()


func _on_message(text: String) -> void:
	_toast.text = UiKit.wrap_text(text, maxf(220.0, _page_width), UiKit.FONT_MUTED)


func _on_week_advanced(report: Dictionary) -> void:
	_day_summary_report = report.duplicate(true)


func _on_day_advanced(report: Dictionary) -> void:
	# Prefer week reports when both fire; day-only advances still update summary.
	if String(report.get("period", "")) == "week":
		return
	_day_summary_report = report.duplicate(true)


func _text_width(extra_inset: float = 0.0) -> float:
	return maxf(220.0, _page_width - float(UiKit.CARD_PAD * 2) - extra_inset)


func _lbl(text: String, size: int = UiKit.FONT_BODY, color: Color = UiKit.COLOR_TEXT, boldish: bool = false) -> Label:
	return UiKit.make_label(text, size, color, boldish, _text_width())


func _btn(text: String, accent: bool = false, height: int = 64) -> Button:
	return UiKit.make_button(text, accent, height, _page_width)


func _slot(text: String, min_height: int = 140, fill: Color = Color("D8E7E3")) -> PanelContainer:
	return UiKit.make_graphic_slot(text, min_height, fill, _text_width())


func _open(screen: int, replace: bool = false) -> void:
	if replace:
		_stack.clear()
	elif _is_in_game_screen(screen) and (not _stack.is_empty()) and int(_stack[0]) != Screen.HOME:
		# Keep the office as the root of in-game navigation.
		_stack.clear()
		_stack.append(Screen.HOME)
	if replace and _is_in_game_screen(screen) and screen != Screen.HOME:
		_stack.append(Screen.HOME)
	_stack.append(screen)
	_render(screen)


func _back() -> void:
	if _stack.size() <= 1:
		return
	_stack.pop_back()
	_render(_stack[_stack.size() - 1])


func _is_title_screen(screen: int) -> bool:
	return screen == Screen.START or screen == Screen.NEW_SETUP


func _is_in_game_screen(screen: int) -> bool:
	return not _is_title_screen(screen)


func _clear_layer(layer: Control) -> void:
	if layer == null:
		return
	for child in layer.get_children():
		child.queue_free()


func _clear_overlay() -> void:
	_clear_layer(_content)
	_page_box = null


func _clear_content() -> void:
	_clear_overlay()


func _render(screen: int) -> void:
	_page_box = null
	if _is_title_screen(screen):
		_office_layer.visible = false
		_nav_layer.visible = false
		_clear_layer(_office_layer)
		_clear_overlay()
		_content.mouse_filter = Control.MOUSE_FILTER_STOP
		match screen:
			Screen.START:
				_build_start()
			Screen.NEW_SETUP:
				_build_new_setup()
		return

	_office_layer.visible = true
	_nav_layer.visible = true
	_rebuild_office()
	_rebuild_nav(screen)

	if screen == Screen.HOME:
		_clear_overlay()
		_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return

	_content.mouse_filter = Control.MOUSE_FILTER_STOP
	_clear_overlay()
	match screen:
		Screen.NEW_LOCATION:
			_build_new_location()
		Screen.LOCATION_HUB:
			_build_location_hub()
		Screen.COMPUTER:
			_build_computer()
		Screen.LOCATIONS:
			_build_locations_overlay()
		Screen.MENU:
			_build_menu()
		Screen.STORAGE:
			_build_storage()
		Screen.ORDER:
			_build_order()
		Screen.PAYABLES:
			_build_payables()
		Screen.EMPLOYEES:
			_build_employees()
		Screen.FINANCES:
			_build_finances()
		Screen.LOANS:
			_build_loans()
		Screen.DAY_SUMMARY:
			_build_day_summary()


func _shell(show_back: bool = false) -> VBoxContainer:
	_page_width = maxf(300.0, UiKit.content_width_for(self))
	var screen := Screen.START
	if not _stack.is_empty():
		screen = int(_stack[_stack.size() - 1]) as Screen
	if _is_title_screen(screen):
		return _shell_fullscreen(show_back)
	return _shell_overlay(show_back)


func _shell_fullscreen(show_back: bool = false) -> VBoxContainer:
	var margin := UiKit.make_margin()
	margin.add_theme_constant_override("margin_bottom", 88)
	_content.add_child(margin)
	var scroll := UiKit.make_scroll()
	margin.add_child(scroll)
	var box := UiKit.make_vbox(14)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.x = _page_width
	scroll.add_child(box)
	_page_box = box
	if show_back:
		var back := UiKit.make_ghost_button("Back", 56)
		back.pressed.connect(_back)
		box.add_child(back)
	return box


func _shell_overlay(show_back: bool = false) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.07, 0.1, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 14)
	outer.add_theme_constant_override("margin_right", 14)
	outer.add_theme_constant_override("margin_top", 18)
	outer.add_theme_constant_override("margin_bottom", 118)
	root.add_child(outer)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("F4EFE4")
	style.set_corner_radius_all(18)
	style.set_border_width_all(2)
	style.border_color = Color("C4B7A2")
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	outer.add_child(panel)

	var col := UiKit.make_vbox(10)
	panel.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	if show_back:
		var back := UiKit.make_ghost_button("Back", 52)
		back.custom_minimum_size = Vector2(110, 52)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(_back)
		top.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(52, 52)
	_style_office_chip(close_btn, Color("8B2E2E"), Color.WHITE)
	close_btn.pressed.connect(func(): _open(Screen.HOME, true))
	top.add_child(close_btn)

	var scroll := UiKit.make_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var box := UiKit.make_vbox(14)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.x = maxf(260.0, _page_width - 48.0)
	scroll.add_child(box)
	_page_box = box
	return box


func _build_start() -> void:
	var box := _shell()
	box.add_child(_slot("App Hero Art", 190, Color("D8E7E3")))
	var title := _lbl("Restaurant Sim", UiKit.FONT_HERO, UiKit.COLOR_HEADER, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_lbl("Build a real restaurant business.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	box.add_child(_lbl("Locations, ingredients, staff, cashflow.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	box.add_child(_slot("Logo / Brand Mark", 100, Color("F7D9C4")))

	var new_btn := _btn("Open New Restaurant", true, 68)
	new_btn.pressed.connect(func(): _open(Screen.NEW_SETUP))
	box.add_child(new_btn)

	var load_btn := _btn("Open Saved Restaurant", false, 68)
	load_btn.disabled = not GameState.has_save()
	load_btn.pressed.connect(_on_load_saved)
	box.add_child(load_btn)

	if not GameState.has_save():
		box.add_child(_lbl("No save found yet.", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))


func _on_load_saved() -> void:
	if GameState.load_game():
		_open(Screen.HOME, true)


func _build_new_setup() -> void:
	var box := _shell(true)
	box.add_child(_lbl("Open a New Restaurant", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_slot("Brand Preview", 120, Color("F7D9C4")))
	box.add_child(_lbl("Restaurant name", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
	_name_input = UiKit.make_line_edit("Harbor Plate", "Harbor Plate")
	box.add_child(_name_input)

	box.add_child(_lbl("Color theme", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
	_theme_option = UiKit.make_option()
	for theme in Catalog.color_themes:
		_theme_option.add_item(String(theme.get("name", theme.get("id", "Theme"))))
		_theme_option.set_item_metadata(_theme_option.item_count - 1, String(theme.get("id", "")))
	box.add_child(_theme_option)

	box.add_child(_lbl("Logo", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
	_logo_option = UiKit.make_option()
	for logo in Catalog.logos:
		_logo_option.add_item(String(logo.get("name", logo.get("id", "Logo"))))
		_logo_option.set_item_metadata(_logo_option.item_count - 1, String(logo.get("id", "")))
	box.add_child(_logo_option)

	var start_btn := _btn("Start with $100,000 Loan", true, 68)
	start_btn.pressed.connect(_on_start_new)
	box.add_child(start_btn)


func _on_start_new() -> void:
	var theme_id := String(_theme_option.get_selected_metadata())
	var logo_id := String(_logo_option.get_selected_metadata())
	GameState.new_game(_name_input.text, theme_id, logo_id)
	_open(Screen.HOME, true)



func _ui_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var loaded := load(path)
		if loaded is Texture2D:
			return loaded
	# Runtime fallback if import sidecar is missing/stale.
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK:
			return ImageTexture.create_from_image(img)
	push_warning("UI texture missing: %s" % path)
	return null


func _make_tex_rect(path: String, min_size: Vector2 = Vector2.ZERO, stretch: int = TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = _ui_tex(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = stretch
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if min_size != Vector2.ZERO:
		rect.custom_minimum_size = min_size
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return rect


func _make_hotspot(art_path: String, caption: String, min_h: float) -> Control:
	# Art behind a transparent click catcher (Button children often fail to show textures).
	var wrap := Control.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.custom_minimum_size.y = min_h

	var art := _make_tex_rect(art_path, Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(art)

	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.flat = true
	btn.text = ""
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	wrap.add_child(btn)

	if not caption.is_empty():
		var label := Label.new()
		label.text = caption
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_bottom = -6
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Color("FFF6E8"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(label)

	wrap.set_meta("hotspot_button", btn)
	return wrap


func _style_texture_button(btn: Button, path: String) -> void:
	var tex := _ui_tex(path)
	if tex == null:
		return
	btn.add_theme_stylebox_override("normal", _tex_style(tex))
	btn.add_theme_stylebox_override("hover", _tex_style(tex, 1.08))
	btn.add_theme_stylebox_override("pressed", _tex_style(tex, 0.92))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)


func _tex_style(tex: Texture2D, modulate_v: float = 1.0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = tex
	style.modulate_color = Color(modulate_v, modulate_v, modulate_v, 1.0)
	# Preserve pill ends when stretched.
	style.texture_margin_left = 90
	style.texture_margin_right = 90
	style.texture_margin_top = 40
	style.texture_margin_bottom = 40
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _build_home() -> void:
	# Office is rebuilt by _render; keep for compatibility.
	_rebuild_office()


func _rebuild_office() -> void:
	_clear_layer(_office_layer)
	_office_payables_btn = null
	_office_cash_label = null
	_office_income_label = null

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_office_layer.add_child(root)

	const TOP_BAR_H := 78.0
	const NAV_H := 96.0

	# 1) Dedicated top status bar (not part of the office graphic).
	var top_bar := Control.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = TOP_BAR_H
	root.add_child(top_bar)
	_add_office_top_hud(top_bar)

	# 2) Office graphic + hotspots start below the top bar.
	var scene_host := Control.new()
	scene_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_host.offset_top = TOP_BAR_H
	scene_host.offset_bottom = -NAV_H
	root.add_child(scene_host)

	var scene := TextureRect.new()
	var base_tex := _ui_tex("res://assets/ui/office/office_scene.png")
	if base_tex == null:
		base_tex = _ui_tex("res://assets/ui/office/office_home.png")
	if base_tex:
		# Skip the mockup's baked top status strip; live cash bar sits above.
		var atlas := AtlasTexture.new()
		atlas.atlas = base_tex
		var th := float(base_tex.get_height())
		var tw := float(base_tex.get_width())
		var crop_top := th * 0.075
		atlas.region = Rect2(0.0, crop_top, tw, th - crop_top)
		scene.texture = atlas
	scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_host.add_child(scene)

	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_host.add_child(stage)

	_add_office_overview(stage)
	_add_office_map_hotspots(stage)
	_add_office_desk_hotspots(stage)


func _anchor_box(parent: Control, left: float, top: float, right: float, bottom: float) -> Control:
	var box := Control.new()
	box.set_anchor(SIDE_LEFT, left)
	box.set_anchor(SIDE_TOP, top)
	box.set_anchor(SIDE_RIGHT, right)
	box.set_anchor(SIDE_BOTTOM, bottom)
	box.offset_left = 0
	box.offset_top = 0
	box.offset_right = 0
	box.offset_bottom = 0
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(box)
	return box


func _office_weekly_income() -> float:
	var total := 0.0
	var report: Dictionary = GameState.last_day_report
	var loc_reports: Dictionary = report.get("location_reports", {})
	for loc_id in loc_reports.keys():
		total += float(loc_reports[loc_id].get("revenue", 0.0))
	if total <= 0.0:
		for location in GameState.business.locations:
			total += float(location.last_day_report.get("revenue", 0.0))
	return snappedf(total, 0.01)


func _office_daily_income() -> float:
	return _office_weekly_income()


func _add_office_top_hud(host: Control) -> void:
	var b := GameState.business
	var cash := float(GameState.finance_summary().get("cash", b.cash))
	var income := _office_weekly_income()

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 8
	panel.offset_top = 6
	panel.offset_right = -8
	panel.offset_bottom = -4
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.08, 0.82)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	host.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var cash_icon := _make_tex_rect("res://assets/ui/icons/cash.png", Vector2(34, 34), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	cash_icon.custom_minimum_size = Vector2(34, 34)
	cash_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cash_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cash_icon)

	var cash_col := VBoxContainer.new()
	cash_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cash_col)
	_office_cash_label = Label.new()
	_office_cash_label.text = UiKit.money(cash)
	_office_cash_label.add_theme_font_size_override("font_size", 26)
	_office_cash_label.add_theme_color_override("font_color", Color("7DDA8A"))
	cash_col.add_child(_office_cash_label)
	var cash_cap := Label.new()
	cash_cap.text = "CASH"
	cash_cap.add_theme_font_size_override("font_size", 14)
	cash_cap.add_theme_color_override("font_color", Color("7DDA8A"))
	cash_col.add_child(cash_cap)

	var income_icon := _make_tex_rect("res://assets/ui/icons/growth.png", Vector2(34, 34), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	income_icon.custom_minimum_size = Vector2(34, 34)
	income_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	income_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(income_icon)

	var income_col := VBoxContainer.new()
	income_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(income_col)
	_office_income_label = Label.new()
	_office_income_label.text = UiKit.money(income)
	_office_income_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_office_income_label.add_theme_font_size_override("font_size", 26)
	_office_income_label.add_theme_color_override("font_color", Color("E6C35C"))
	income_col.add_child(_office_income_label)
	var income_cap := Label.new()
	income_cap.text = "WEEKLY INCOME"
	income_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	income_cap.add_theme_font_size_override("font_size", 14)
	income_cap.add_theme_color_override("font_color", Color("E6C35C"))
	income_col.add_child(income_cap)

	var day_btn := Button.new()
	day_btn.text = "W%d\n%s" % [b.week_number(), b.format_calendar_date()]
	day_btn.custom_minimum_size = Vector2(150, 56)
	_style_office_chip(day_btn, Color("C9A46A"), Color("1B1410"))
	day_btn.add_theme_font_size_override("font_size", 12)
	day_btn.pressed.connect(_on_advance_week)
	row.add_child(day_btn)


func _add_office_overview(stage: Control) -> void:
	var b := GameState.business
	var income := _office_weekly_income()
	var employees := 0
	var rating := 0.0
	var rating_n := 0
	for location in b.locations:
		employees += location.staff.size()
		rating += location.popularity
		rating_n += 1
	var rating_pct := 0.0 if rating_n == 0 else (rating / float(rating_n))

	# Matches left wall panel in the mockup.
	var host := _anchor_box(stage, 0.02, 0.02, 0.30, 0.42)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.1, 0.78)
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color(0.78, 0.65, 0.35, 0.45)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	host.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	panel.add_child(box)

	var title := Label.new()
	title.text = "COMPANY OVERVIEW\nTHIS WEEK"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("E8D7B0"))
	box.add_child(title)

	var rows := [
		{"label": "Total Revenue", "value": UiKit.money(income), "color": Color("7DDA8A"), "icon": "res://assets/ui/icons/gold_dollar.png"},
		{"label": "Weekly Income", "value": UiKit.money(income), "color": Color("E6C35C"), "icon": "res://assets/ui/icons/growth.png"},
		{"label": "Customer Rating", "value": "%.0f%%" % rating_pct, "color": Color("F0A35E"), "icon": "res://assets/ui/icons/rating.png"},
		{"label": "Employees", "value": str(employees), "color": Color("D6D3D1"), "icon": "res://assets/ui/icons/staff.png"},
		{"label": "Locations", "value": str(b.locations.size()), "color": Color("D6D3D1"), "icon": "res://assets/ui/icons/pin.png"},
	]
	for row in rows:
		var row_box := HBoxContainer.new()
		row_box.add_theme_constant_override("separation", 6)
		box.add_child(row_box)
		var icon := _make_tex_rect(String(row["icon"]), Vector2(22, 22), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		icon.custom_minimum_size = Vector2(22, 22)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_box.add_child(icon)
		var line := Label.new()
		line.text = "%s\n%s" % [String(row["label"]), String(row["value"])]
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color", row["color"])
		row_box.add_child(line)


func _add_office_map_hotspots(stage: Control) -> void:
	var host := _anchor_box(stage, 0.30, 0.02, 0.98, 0.42)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var title := Label.new()
	title.text = "COMPANY LOCATIONS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchor(SIDE_LEFT, 0.05)
	title.set_anchor(SIDE_RIGHT, 0.95)
	title.set_anchor(SIDE_TOP, 0.0)
	title.set_anchor(SIDE_BOTTOM, 0.12)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("F5E6C8"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(title)

	var pin_area := Control.new()
	pin_area.set_anchor(SIDE_LEFT, 0.04)
	pin_area.set_anchor(SIDE_RIGHT, 0.96)
	pin_area.set_anchor(SIDE_TOP, 0.14)
	pin_area.set_anchor(SIDE_BOTTOM, 0.98)
	pin_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(pin_area)

	var locations: Array = GameState.business.locations
	if locations.is_empty():
		var empty := Button.new()
		empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		empty.text = "Tap to lease your first location"
		empty.add_theme_font_size_override("font_size", 18)
		_style_office_chip(empty, Color(0.08, 0.09, 0.12, 0.75), Color("F5E6C8"))
		empty.pressed.connect(func(): _open(Screen.LOCATIONS, true))
		pin_area.add_child(empty)
		return

	# Scatter pins across the framed map like the mockup.
	var slots := [
		{"l": 0.02, "t": 0.02, "r": 0.48, "b": 0.48},
		{"l": 0.52, "t": 0.08, "r": 0.98, "b": 0.54},
		{"l": 0.18, "t": 0.52, "r": 0.82, "b": 0.98},
		{"l": 0.02, "t": 0.52, "r": 0.48, "b": 0.98},
		{"l": 0.52, "t": 0.54, "r": 0.98, "b": 0.98},
	]
	for i in range(mini(locations.size(), slots.size())):
		var location: LocationState = locations[i]
		var slot: Dictionary = slots[i]
		var pin_host := Control.new()
		pin_host.set_anchor(SIDE_LEFT, float(slot["l"]))
		pin_host.set_anchor(SIDE_TOP, float(slot["t"]))
		pin_host.set_anchor(SIDE_RIGHT, float(slot["r"]))
		pin_host.set_anchor(SIDE_BOTTOM, float(slot["b"]))
		pin_area.add_child(pin_host)
		pin_host.add_child(_build_map_pin(location))


func _build_map_pin(location: LocationState) -> Button:
	var revenue := float(location.last_day_report.get("revenue", 0.0))
	var warn := location.rent_months_past_due > 0 or not location.is_buildout_complete()
	var text := "%s\nRev %s\nRating %.0f%%" % [
		location.display_name.to_upper(),
		UiKit.money(revenue),
		location.popularity,
	]
	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = true
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.06, 0.08, 0.88)
	normal.set_corner_radius_all(10)
	normal.set_border_width_all(2)
	normal.border_color = Color("C0392B") if warn else Color("2ECC71")
	normal.content_margin_left = 10
	normal.content_margin_right = 8
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 15)
	var pin_tex := _ui_tex("res://assets/ui/icons/pin.png")
	if pin_tex:
		btn.icon = pin_tex
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 28)
	var loc_id: String = location.id
	btn.pressed.connect(func(): _open_location(loc_id))
	return btn


func _make_scene_hotspot(parent: Control) -> Button:
	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.flat = true
	btn.text = ""
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	parent.add_child(btn)
	return btn


func _add_office_desk_hotspots(stage: Control) -> void:
	# Invisible hit areas over the scene's laptop + payables art.
	var computer_host := _anchor_box(stage, 0.16, 0.46, 0.56, 0.92)
	var computer_btn := _make_scene_hotspot(computer_host)
	computer_btn.pressed.connect(func(): _open(Screen.COMPUTER))

	var open_payables := GameState.business.open_payables()
	var count := open_payables.size()
	var total := 0.0
	var overdue := 0
	var due_soon := 0
	var day := GameState.business.current_day
	for payable in open_payables:
		total += payable.amount
		if payable.status == Payable.Status.PAST_DUE or payable.due_day < day:
			overdue += 1
		elif payable.due_day <= day + 3:
			due_soon += 1

	# Expand upward a bit as invoices pile up so the clickable stack "grows".
	var top := clampf(0.48 - float(mini(count, 14)) * 0.01, 0.36, 0.50)
	var pay_host := _anchor_box(stage, 0.56, top, 0.96, 0.92)
	var pay_btn := _make_scene_hotspot(pay_host)
	_office_payables_btn = pay_btn

	# Cover baked mock numbers with live payables readout.
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_TOP_WIDE)
	veil.offset_bottom = 90
	veil.color = Color(0.08, 0.06, 0.05, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pay_host.add_child(veil)

	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_bottom = 90
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if count <= 0:
		label.text = "PAYABLES\nNo invoices"
	else:
		var stamp := ""
		if overdue > 0:
			stamp = "\nOVERDUE"
		elif due_soon > 0:
			stamp = "\nDUE SOON"
		label.text = "PAYABLES\n%d INVOICES\n%s%s" % [count, UiKit.money(total), stamp]
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("FF6B6B") if overdue > 0 else Color("FFF6E8"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pay_host.add_child(label)

	pay_btn.pressed.connect(func(): _open(Screen.PAYABLES))


func _style_office_chip(button: Button, bg: Color, fg: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.08)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", fg)
	button.add_theme_font_size_override("font_size", 18)


func _rebuild_nav(active_screen: int) -> void:
	_clear_layer(_nav_layer)
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -92
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.07, 0.94)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	bar.add_theme_stylebox_override("panel", style)
	_nav_layer.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)

	var items := [
		{"id": "office", "label": "OFFICE", "screen": Screen.HOME, "icon": "res://assets/ui/office/chair.png"},
		{"id": "inv", "label": "INVENTORY", "screen": Screen.STORAGE, "icon": "res://assets/ui/icons/inventory.png"},
		{"id": "staff", "label": "STAFF", "screen": Screen.EMPLOYEES, "icon": "res://assets/ui/icons/staff.png"},
		{"id": "fin", "label": "FINANCE", "screen": Screen.FINANCES, "icon": "res://assets/ui/icons/finance.png"},
		{"id": "loc", "label": "LOCATIONS", "screen": Screen.LOCATIONS, "icon": "res://assets/ui/icons/locations.png"},
	]
	for item in items:
		var screen: int = int(item["screen"])
		var active := false
		if screen == Screen.HOME:
			active = active_screen == Screen.HOME
		elif screen == Screen.STORAGE:
			active = active_screen in [Screen.STORAGE, Screen.ORDER]
		elif screen == Screen.EMPLOYEES:
			active = active_screen == Screen.EMPLOYEES
		elif screen == Screen.FINANCES:
			active = active_screen in [Screen.FINANCES, Screen.LOANS, Screen.PAYABLES]
		elif screen == Screen.LOCATIONS:
			active = active_screen in [Screen.LOCATIONS, Screen.LOCATION_HUB, Screen.NEW_LOCATION]

		var btn := Button.new()
		btn.text = String(item["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 78
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var icon_tex := _ui_tex(String(item.get("icon", "")))
		if icon_tex:
			btn.icon = icon_tex
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 34)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.14, 0.16, 0.2, 1)
		normal.set_corner_radius_all(12)
		normal.set_border_width_all(2)
		normal.border_color = Color("C9A46A") if active else Color(0.25, 0.28, 0.34)
		normal.content_margin_left = 4
		normal.content_margin_right = 4
		normal.content_margin_top = 6
		normal.content_margin_bottom = 4
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", normal)
		btn.add_theme_stylebox_override("pressed", normal)
		btn.add_theme_color_override("font_color", Color("E6C35C") if active else Color("D1D5DB"))
		btn.add_theme_font_size_override("font_size", 13)
		var target := screen
		btn.pressed.connect(func(): _on_nav_pressed(target))
		row.add_child(btn)


func _on_nav_pressed(screen: int) -> void:
	_menu_detail_recipe_id = ""
	if screen == Screen.HOME:
		_open(Screen.HOME, true)
		return
	if screen in [Screen.STORAGE, Screen.EMPLOYEES, Screen.ORDER, Screen.MENU]:
		if not _ensure_active_location():
			return
	_open(screen, true)


func _ensure_active_location() -> bool:
	var b := GameState.business
	if b.locations.is_empty():
		_on_message("Lease a location first.")
		_open(Screen.LOCATIONS, true)
		return false
	if _viewing_location_id.is_empty() or b.get_location(_viewing_location_id) == null:
		_viewing_location_id = b.active_location_id
		if _viewing_location_id.is_empty():
			_viewing_location_id = b.locations[0].id
		GameState.set_active_location(_viewing_location_id)
	return true


func _build_computer() -> void:
	var box := _shell(true)
	box.add_child(_lbl("Management Computer", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Run the business from here, or use the buttons below.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	if GameState.business.locations.is_empty():
		var lease := _btn("Lease First Location", true, 68)
		lease.pressed.connect(func(): _open(Screen.NEW_LOCATION))
		box.add_child(lease)
		return

	if not _ensure_active_location():
		return
	var location := _current_location()
	if location:
		box.add_child(_lbl("Active: %s" % location.display_name, UiKit.FONT_SECTION, UiKit.COLOR_TEAL, true))

	var links := [
		{"title": "Location Hub", "screen": Screen.LOCATION_HUB},
		{"title": "Menu", "screen": Screen.MENU},
		{"title": "Storage / Inventory", "screen": Screen.STORAGE},
		{"title": "Weekly Orders", "screen": Screen.ORDER, "reset_order": true},
		{"title": "Payables", "screen": Screen.PAYABLES},
		{"title": "Employees", "screen": Screen.EMPLOYEES},
		{"title": "Finances", "screen": Screen.FINANCES},
		{"title": "Loans", "screen": Screen.LOANS},
	]
	for link in links:
		var btn := _btn(String(link["title"]), false, 64)
		var target: int = int(link["screen"])
		var reset_order := bool(link.get("reset_order", false))
		btn.pressed.connect(func():
			if reset_order:
				_reset_order_flow()
			_open(target)
		)
		box.add_child(btn)

	var day_btn := _btn("Advance Week", true, 68)
	day_btn.pressed.connect(_on_advance_week)
	box.add_child(day_btn)

	var save_btn := UiKit.make_ghost_button("Save Game")
	save_btn.pressed.connect(func(): GameState.save_game())
	box.add_child(save_btn)

	var title_btn := UiKit.make_ghost_button("Back to Title")
	title_btn.pressed.connect(_on_back_to_title)
	box.add_child(title_btn)


func _build_locations_overlay() -> void:
	var box := _shell(true)
	var b := GameState.business
	box.add_child(_lbl("Locations", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Select a location pin from the office map, or manage leases here.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	if b.locations.is_empty():
		box.add_child(_lbl("No locations yet. Lease your first spot to start serving.", UiKit.FONT_BODY, UiKit.COLOR_WARN))
	else:
		for location in b.locations:
			var btn := _btn(_location_button_text(location), false, 88)
			var loc_id: String = location.id
			btn.pressed.connect(func(): _open_location(loc_id))
			box.add_child(btn)

	var new_loc := _btn("Open New Location", true, 68)
	new_loc.pressed.connect(func(): _open(Screen.NEW_LOCATION))
	box.add_child(new_loc)



func _location_button_text(location: LocationState) -> String:
	var status := "OPEN" if location.is_open else "CLOSED"
	if not location.is_buildout_complete():
		status = "BUILDOUT %d days" % location.buildout_days_remaining
	return "%s\n%s  ·  Popularity %.0f" % [location.display_name, status, location.popularity]


func _open_location(location_id: String) -> void:
	_viewing_location_id = location_id
	GameState.set_active_location(location_id)
	_open(Screen.LOCATION_HUB)


func _on_advance_week() -> void:
	var report := GameState.advance_week()
	if report.is_empty():
		return
	_day_summary_report = report.duplicate(true)
	var alerts: Dictionary = report.get("stock_alerts", {})
	var unavailable_n := (alerts.get("unavailable", []) as Array).size()
	var low_n := (alerts.get("low", []) as Array).size()
	if unavailable_n > 0 or low_n > 0:
		_on_message("Stock alerts: %d unavailable, %d low on ingredients." % [unavailable_n, low_n])
	_open(Screen.DAY_SUMMARY, true)


func _on_advance_day() -> void:
	_on_advance_week()


func _close_day_summary() -> void:
	_day_summary_animating = false
	if _popup_dim and _popup_panel:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_popup_dim, "color:a", 0.0, 0.15)
		tw.tween_property(_popup_panel, "modulate:a", 0.0, 0.15)
		await tw.finished
	_day_summary_report = {}
	_popup_dim = null
	_popup_panel = null
	_open(Screen.HOME, true)




func _append_stock_alert_section(cash_box: VBoxContainer, report: Dictionary) -> Array[Label]:
	var labels: Array[Label] = []
	var alerts: Dictionary = report.get("stock_alerts", {})
	if alerts.is_empty():
		alerts = GameState.build_stock_alerts()
	var unavailable: Array = alerts.get("unavailable", [])
	var low: Array = alerts.get("low", [])
	if unavailable.is_empty() and low.is_empty():
		return labels

	var header := _lbl("Inventory Alerts", UiKit.FONT_SECTION, UiKit.COLOR_WARN, true)
	header.modulate.a = 0.0
	cash_box.add_child(header)
	labels.append(header)

	for entry in unavailable:
		var line := _lbl(
			"Unavailable: %s at %s (missing ingredients)" % [
				String(entry.get("recipe_name", "Item")),
				String(entry.get("location_name", "Location")),
			],
			UiKit.FONT_BODY,
			UiKit.COLOR_WARN,
			true
		)
		line.modulate.a = 0.0
		cash_box.add_child(line)
		labels.append(line)

	for entry in low:
		var parts: Array[String] = []
		for miss in entry.get("missing", []):
			if not (miss is Dictionary):
				continue
			parts.append("%s %.1f/%s" % [
				String(miss.get("ingredient_name", "Item")),
				float(miss.get("on_hand", 0.0)),
				str(float(miss.get("need_for_week", miss.get("need_for_2_days", 0.0)))),
			])
		var detail := ", ".join(parts)
		var line := _lbl(
			"Low stock: %s at %s (need ~%d servings / week)%s" % [
				String(entry.get("recipe_name", "Item")),
				String(entry.get("location_name", "Location")),
				int(entry.get("servings_week", entry.get("servings_2_days", 0))),
				("\n" + detail) if not detail.is_empty() else "",
			],
			UiKit.FONT_BODY,
			UiKit.COLOR_WARN,
			true
		)
		line.modulate.a = 0.0
		cash_box.add_child(line)
		labels.append(line)
	return labels


func _build_day_summary() -> void:
	_page_width = maxf(300.0, UiKit.content_width_for(self))
	var report := _day_summary_report
	if report.is_empty():
		report = GameState.last_day_report
	var summary: Dictionary = report.get("summary", {})
	var cashflow: Dictionary = report.get("cashflow", {})
	var day_num := int(summary.get("completed_day", maxi(1, GameState.business.current_day)))
	var week_num := int(summary.get("completed_week", GameState.business.week_number()))
	var date_label := GameState.business.format_calendar_date(day_num)
	var is_week := String(report.get("period", "")) == "week" or summary.has("completed_week")

	var total_customers := 0
	var total_meals := 0
	var loc_reports: Dictionary = report.get("location_reports", {})
	for loc_id in loc_reports.keys():
		var lr: Dictionary = loc_reports[loc_id]
		total_customers += int(lr.get("customers", lr.get("demand", 0)))
		total_meals += int(lr.get("served", 0))
	var outstanding := float(summary.get("payables_total", GameState.finance_summary().get("open_payables_total", 0.0)))

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(root)

	_popup_dim = ColorRect.new()
	_popup_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_dim.color = Color(0.08, 0.1, 0.12, 0.0)
	_popup_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_popup_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	_popup_panel = PanelContainer.new()
	_popup_panel.modulate.a = 0.0
	_popup_panel.custom_minimum_size = Vector2(minf(_page_width, size.x - 36.0), minf(size.y * 0.72, 640.0))
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("FFFDF8")
	panel_style.set_corner_radius_all(22)
	panel_style.set_border_width_all(2)
	panel_style.border_color = UiKit.COLOR_LINE
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 12
	panel_style.shadow_color = Color(0, 0, 0, 0.25)
	panel_style.shadow_size = 12
	panel_style.shadow_offset = Vector2(0, 6)
	_popup_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_popup_panel)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 10)
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_popup_panel.add_child(shell)

	var scroll := UiKit.make_scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(scroll)

	var box := UiKit.make_vbox(12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.x = maxf(240.0, _popup_panel.custom_minimum_size.x - 36.0)
	scroll.add_child(box)

	box.add_child(_lbl(date_label, UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	if is_week:
		box.add_child(_lbl("Week %d results" % week_num, UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	else:
		box.add_child(_lbl("Day %d results" % day_num, UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	var week_events: Array = report.get("events", [])
	if is_week and not week_events.is_empty():
		var order_notes: Array[String] = []
		for event in week_events:
			var text := String(event)
			if "Weekly" in text or "weekly" in text:
				order_notes.append(text)
		if not order_notes.is_empty():
			box.add_child(_lbl("\n".join(order_notes.slice(0, 4)), UiKit.FONT_BODY, UiKit.COLOR_TEAL))

	var cash_card := UiKit.make_card()
	box.add_child(cash_card)
	var cash_box := UiKit.make_vbox(10)
	cash_card.add_child(cash_box)
	cash_box.add_child(_lbl("Cash Flow", UiKit.FONT_SECTION, UiKit.COLOR_HEADER, true))

	cash_box.add_child(_lbl(
		"Starting bank balance: %s" % UiKit.money(float(cashflow.get("starting_cash", 0.0))),
		UiKit.FONT_BODY,
		UiKit.COLOR_TEXT,
		true
	))

	var animated_rows: Array[Label] = []
	var anim_specs := [
		{"label": "Funded loans", "value": float(cashflow.get("loans_funded", 0.0)), "color": UiKit.COLOR_TEAL, "sign": "+"},
		{"label": "Income", "value": float(cashflow.get("income", 0.0)), "color": UiKit.COLOR_SUCCESS, "sign": "+"},
		{"label": "Buildout costs", "value": float(cashflow.get("buildout_cost", 0.0)), "color": UiKit.COLOR_WARN, "sign": "-"},
		{"label": "Payables paid", "value": float(cashflow.get("payables_paid", 0.0)), "color": UiKit.COLOR_WARN, "sign": "-"},
		{"label": "Ending bank balance", "value": float(cashflow.get("ending_cash", GameState.business.cash)), "color": UiKit.COLOR_HEADER, "sign": "="},
	]
	for spec in anim_specs:
		var prefix := String(spec["sign"])
		var line := ""
		if prefix == "=":
			line = "%s: %s" % [String(spec["label"]), UiKit.money(float(spec["value"]))]
		elif prefix == "+":
			line = "+ %s: %s" % [String(spec["label"]), UiKit.money(float(spec["value"]))]
		else:
			line = "- %s: %s" % [String(spec["label"]), UiKit.money(float(spec["value"]))]
		var label := _lbl(line, UiKit.FONT_CARD if prefix == "=" else UiKit.FONT_BODY, spec["color"], prefix == "=")
		label.modulate.a = 0.0
		cash_box.add_child(label)
		animated_rows.append(label)

	# Extra top-section stats under ending balance.
	var extra_specs := [
		{"label": "Total customers", "value": str(total_customers), "color": UiKit.COLOR_TEXT},
		{"label": "Meals served", "value": str(total_meals), "color": UiKit.COLOR_TEXT},
		{"label": "Outstanding payables", "value": UiKit.money(outstanding), "color": UiKit.COLOR_WARN},
	]
	for spec in extra_specs:
		var extra := _lbl("%s: %s" % [String(spec["label"]), String(spec["value"])], UiKit.FONT_BODY, spec["color"], true)
		extra.modulate.a = 0.0
		cash_box.add_child(extra)
		animated_rows.append(extra)

	var alert_labels := _append_stock_alert_section(cash_box, report)
	for alert_label in alert_labels:
		animated_rows.append(alert_label)

	var close_btn := _btn("Close", true, 72)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	close_btn.pressed.connect(_close_day_summary)
	shell.add_child(close_btn)

	call_deferred("_play_day_summary_animation", animated_rows, close_btn)


func _play_day_summary_animation(animated_rows: Array, close_btn: Button) -> void:
	_day_summary_animating = true
	if _popup_dim == null or _popup_panel == null:
		_day_summary_animating = false
		return

	var intro := create_tween()
	intro.set_parallel(true)
	intro.tween_property(_popup_dim, "color:a", 0.55, 0.28)
	intro.tween_property(_popup_panel, "modulate:a", 1.0, 0.32)
	await intro.finished

	for row in animated_rows:
		if row == null or not is_instance_valid(row):
			continue
		await get_tree().create_timer(0.28).timeout
		var line_tween := create_tween()
		line_tween.tween_property(row, "modulate:a", 1.0, 0.2)
		await line_tween.finished

	_day_summary_animating = false



func _on_back_to_title() -> void:

	GameState.return_to_title(true)
	_open(Screen.START, true)


func _build_new_location() -> void:
	var box := _shell(true)
	box.add_child(_lbl("Open New Location", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_slot("City / Map Art", 120, Color("D8E7E3")))
	box.add_child(_lbl("Choose a facility. Buildout is paid up front.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	_facility_option = UiKit.make_option()
	for facility in Catalog.facilities.values():
		_facility_option.add_item(facility.name)
		_facility_option.set_item_metadata(_facility_option.item_count - 1, facility.id)
	box.add_child(_facility_option)

	var details := UiKit.make_card()
	box.add_child(details)
	var details_box := UiKit.make_vbox(6)
	details.add_child(details_box)
	_facility_option.item_selected.connect(func(_i): _refresh_facility_details(details_box))
	_refresh_facility_details(details_box)

	var lease_btn := _btn("Lease & Start Buildout", true, 68)
	lease_btn.pressed.connect(_on_lease_location)
	box.add_child(lease_btn)


func _refresh_facility_details(box: VBoxContainer) -> void:
	for child in box.get_children():
		child.queue_free()
	if _facility_option.item_count == 0:
		return
	var facility_id := String(_facility_option.get_selected_metadata())
	var facility: FacilityDef = Catalog.get_facility(facility_id)
	if facility == null:
		return
	box.add_child(_lbl(facility.name, UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
	box.add_child(_lbl(facility.description, UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	box.add_child(_lbl(
		"Kitchen %d cooks  •  %d tables  •  Storefront x%.2f" % [
			facility.kitchen_capacity, facility.table_count, facility.storefront_value
		],
		UiKit.FONT_BODY,
		UiKit.COLOR_TEXT
	))
	box.add_child(_lbl(
		"Buildout %s  •  %d days  •  Rent %s / mo" % [
			UiKit.money(facility.buildout_cost), facility.buildout_days, UiKit.money(facility.monthly_rent)
		],
		UiKit.FONT_BODY,
		UiKit.COLOR_WARN
	))


func _on_lease_location() -> void:
	var facility_id := String(_facility_option.get_selected_metadata())
	if GameState.lease_location(facility_id):
		GameState.save_game()
		_back()


func _current_location() -> LocationState:
	return GameState.business.get_location(_viewing_location_id)


func _build_location_hub() -> void:
	var location := _current_location()
	var box := _shell(true)
	if location == null:
		box.add_child(_lbl("Location not found.", UiKit.FONT_BODY, UiKit.COLOR_WARN))
		return

	var header := UiKit.make_header_bar()
	box.add_child(header)
	var header_box := UiKit.make_vbox(6)
	header.add_child(header_box)
	header_box.add_child(_lbl(location.display_name, UiKit.FONT_HEADER, Color.WHITE, true))
	var status := "OPEN" if location.is_open else "CLOSED"
	if not location.is_buildout_complete():
		status = "Buildout: %d days left" % location.buildout_days_remaining
	header_box.add_child(_lbl("%s\nPop %.0f  •  Credit %d" % [
		status, location.popularity, GameState.business.credit_score
	], UiKit.FONT_BODY, Color("D8E7E3")))

	box.add_child(_slot("Location Photo Placeholder", 120, Color("F7D9C4")))

	var toggle := _btn("Close Location" if location.is_open else "Open Location", true, 64)
	toggle.pressed.connect(_on_toggle_open)
	if not location.is_buildout_complete():
		toggle.disabled = true
		toggle.text = "Finish Buildout Before Opening"
	box.add_child(toggle)

	var sections := [
		{"title": "Menu", "screen": Screen.MENU},
		{"title": "Storage", "screen": Screen.STORAGE},
		{"title": "Weekly Orders", "screen": Screen.ORDER, "reset_order": true},
		{"title": "Payables", "screen": Screen.PAYABLES},
		{"title": "Employees", "screen": Screen.EMPLOYEES},
		{"title": "Finances", "screen": Screen.FINANCES},
	]
	for section in sections:
		var btn := _btn(String(section["title"]), false, 68)
		var target: int = int(section["screen"])
		var reset_order := bool(section.get("reset_order", false))
		btn.pressed.connect(func():
			if reset_order:
				_reset_order_flow()
			_open(target)
		)
		box.add_child(btn)


func _on_toggle_open() -> void:
	var location := _current_location()
	if location == null:
		return
	GameState.set_location_open(location.id, not location.is_open)
	GameState.save_game()


func _build_menu() -> void:
	var box := _shell(true)
	box.add_child(_lbl("Menu", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))

	if not _menu_detail_recipe_id.is_empty():
		_build_menu_recipe_detail(box)
		return

	box.add_child(_lbl("Tap a dish to view ingredients and order stock.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	_price_spin = UiKit.make_spin(0.01, 999.0, 9.99, 0.01)
	var rows := GameState.menu_economics(_viewing_location_id)
	if rows.is_empty():
		box.add_child(_lbl("No unlocked menu items yet.", UiKit.FONT_BODY, UiKit.COLOR_WARN))
	for row in rows:
		var recipe_id := String(row["recipe_id"])
		var btn := _btn("%s\nCost %s  ·  Price %s  ·  Profit %s\n%s" % [
			String(row["name"]),
			UiKit.money(float(row["avg_cost"])),
			UiKit.money(float(row["price"])),
			UiKit.money(float(row["profit"])),
			"In stock" if row["available"] else "Out of ingredients",
		], false, 110)
		btn.pressed.connect(func():
			_menu_detail_recipe_id = recipe_id
			_selected_recipe_id = recipe_id
			_price_spin.value = float(row["price"])
			_render(Screen.MENU)
		)
		box.add_child(btn)

	box.add_child(_lbl("Quick price edit (select a dish first)", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
	box.add_child(_price_spin)
	var set_price := _btn("Update Selected Price", true, 64)
	set_price.pressed.connect(func():
		if _selected_recipe_id.is_empty():
			_toast.text = "Open a menu item first."
			return
		GameState.set_menu_price(_selected_recipe_id, _price_spin.value)
		GameState.save_game()
	)
	box.add_child(set_price)

	var buy := _btn("Buy Next Recipe Unlock", false, 64)
	buy.pressed.connect(func():
		for recipe in Catalog.purchasable_recipes():
			if GameState.business.menu.has(recipe.id) and GameState.business.menu[recipe.id].unlocked:
				continue
			GameState.purchase_recipe(recipe.id)
			GameState.save_game()
			return
		_toast.text = "No more recipes to buy."
	)
	box.add_child(buy)


func _build_menu_recipe_detail(box: VBoxContainer) -> void:
	var recipe: RecipeDef = Catalog.get_recipe(_menu_detail_recipe_id)
	if recipe == null:
		_menu_detail_recipe_id = ""
		_render(Screen.MENU)
		return

	var location := _current_location()
	var item: MenuItemState = GameState.business.menu.get(_menu_detail_recipe_id, null)
	var price: float = recipe.default_price
	if item:
		price = item.price

	var back := UiKit.make_ghost_button("Back to Menu", 52)
	back.pressed.connect(func():
		_menu_detail_recipe_id = ""
		_render(Screen.MENU)
	)
	box.add_child(back)

	box.add_child(_lbl(recipe.name, UiKit.FONT_SECTION, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Price %s  ·  %d cook ticks" % [UiKit.money(price), recipe.cook_ticks], UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	box.add_child(_lbl("Ingredients", UiKit.FONT_CARD, UiKit.COLOR_TEAL, true))

	if recipe.components.is_empty():
		box.add_child(_lbl("No ingredients listed for this recipe.", UiKit.FONT_BODY, UiKit.COLOR_WARN))
	else:
		for comp in recipe.components:
			var ingredient_id := String(comp.get("ingredient_id", ""))
			var need := float(comp.get("qty", 0.0))
			var ingredient: IngredientDef = Catalog.get_ingredient(ingredient_id)
			if ingredient == null:
				continue
			var on_hand := 0.0
			var weekly_line := "\nNo weekly order"
			if location:
				on_hand = location.stock_qty(ingredient_id)
				var standing: StandingOrder = GameState.business.get_standing_order(location.id, ingredient_id)
				if standing:
					weekly_line = "\nWeekly: %.0f %s @ %s" % [
						standing.qty_per_week,
						ingredient.unit,
						UiKit.money(standing.unit_cost),
					]
			var status_color := UiKit.COLOR_SUCCESS if on_hand + 0.001 >= need else UiKit.COLOR_WARN
			var card := UiKit.make_card()
			box.add_child(card)
			var card_box := UiKit.make_vbox(8)
			card.add_child(card_box)
			card_box.add_child(_lbl(ingredient.name, UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
			card_box.add_child(_lbl(
				"Needs %.1f %s\nOn hand: %.1f %s%s" % [
					need, ingredient.unit, on_hand, ingredient.unit, weekly_line,
				],
				UiKit.FONT_BODY,
				status_color
			))
			var order_btn := _btn("Set Weekly Order", true, 56)
			var ing_id := ingredient_id
			order_btn.pressed.connect(func():
				_open_order_for_ingredient(ing_id)
			)
			card_box.add_child(order_btn)

	_price_spin = UiKit.make_spin(0.01, 999.0, price, 0.01)
	box.add_child(_lbl("Edit price", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
	box.add_child(_price_spin)
	var set_price := _btn("Update Price", false, 60)
	var recipe_id := recipe.id
	set_price.pressed.connect(func():
		GameState.set_menu_price(recipe_id, _price_spin.value)
		GameState.save_game()
		_toast.text = "Price updated."
	)
	box.add_child(set_price)


func _open_order_for_ingredient(ingredient_id: String) -> void:
	if not _ensure_active_location():
		return
	_reset_order_flow()
	_order_ingredient_id = ingredient_id
	var location := _current_location()
	var existing: StandingOrder = null
	if location != null:
		existing = GameState.business.get_standing_order(location.id, ingredient_id)
	if existing != null:
		_order_supplier_id = existing.supplier_id
		_order_qty = existing.qty_per_week
		_order_step = 2
	else:
		_order_qty = 40.0
		_order_step = 1
	_open(Screen.ORDER)



func _build_storage() -> void:
	var box := _shell(true)
	var location := _current_location()
	box.add_child(_lbl("Storage", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_slot("Walk-in / Pantry Art", 100, Color("D8E7E3")))
	if location == null:
		return
	if location.inventory.is_empty():
		box.add_child(_lbl("Storage is empty. Set weekly orders to stock up.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))
		return

	var totals: Dictionary = {}
	for lot in location.inventory:
		if not totals.has(lot.ingredient_id):
			totals[lot.ingredient_id] = {"qty": 0.0, "value": 0.0, "soonest": lot.expires_day}
		totals[lot.ingredient_id]["qty"] += lot.qty
		totals[lot.ingredient_id]["value"] += lot.qty * lot.unit_cost
		totals[lot.ingredient_id]["soonest"] = mini(int(totals[lot.ingredient_id]["soonest"]), lot.expires_day)

	for ingredient_id in totals.keys():
		var ingredient: IngredientDef = Catalog.get_ingredient(ingredient_id)
		var ingredient_name: String = String(ingredient_id)
		var unit: String = ""
		if ingredient:
			ingredient_name = ingredient.name
			unit = ingredient.unit
		var data: Dictionary = totals[ingredient_id]
		var card := UiKit.make_card()
		box.add_child(card)
		var card_box := UiKit.make_vbox(4)
		card.add_child(card_box)
		card_box.add_child(_lbl(ingredient_name, UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
		card_box.add_child(_lbl(
			"%.1f %s\nValue %s  •  Expires day %d" % [
				float(data["qty"]), unit, UiKit.money(float(data["value"])), int(data["soonest"])
			],
			UiKit.FONT_BODY,
			UiKit.COLOR_MUTED
		))


func _reset_order_flow() -> void:
	_order_step = 0
	_order_ingredient_id = ""
	_order_supplier_id = ""
	_order_qty = 20.0
	_order_total_label = null
	_order_tier_label = null
	_order_qty_label = null
	_order_slider = null


func _order_back() -> void:
	if _order_step <= 0:
		_reset_order_flow()
		_back()
		return
	_order_step -= 1
	if _order_step == 0:
		_order_supplier_id = ""
	_render(Screen.ORDER)


func _build_order() -> void:
	var box := _shell(false)
	var back := UiKit.make_ghost_button("Back", 56)
	back.pressed.connect(_order_back)
	box.add_child(back)

	match _order_step:
		0:
			_build_order_pick_ingredient(box)
		1:
			_build_order_pick_supplier(box)
		_:
			_build_order_quantity(box)


func _build_order_pick_ingredient(box: VBoxContainer) -> void:
	box.add_child(_lbl("Weekly Orders", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl(
		"Set how much of each ingredient arrives each week, at a locked unit price. Schedules fire when you Advance Week.",
		UiKit.FONT_BODY,
		UiKit.COLOR_MUTED
	))

	var ingredients := GameState.menu_ingredients()
	if ingredients.is_empty():
		box.add_child(_lbl("Unlock menu items before setting weekly orders.", UiKit.FONT_BODY, UiKit.COLOR_WARN))
		return

	var location := _current_location()
	var weekly_total := 0.0
	if location:
		for standing_any in GameState.business.standing_orders_for(location.id):
			var standing_order: StandingOrder = standing_any
			weekly_total += standing_order.weekly_total()
		if weekly_total > 0.0:
			box.add_child(_lbl(
				"Active weekly spend: %s" % UiKit.money(weekly_total),
				UiKit.FONT_CARD,
				UiKit.COLOR_TEAL,
				true
			))

	for ingredient_any in ingredients:
		var ingredient: IngredientDef = ingredient_any
		var on_hand := 0.0
		var label: String = ingredient.name
		if location:
			on_hand = location.stock_qty(ingredient.id)
			var standing: StandingOrder = GameState.business.get_standing_order(location.id, ingredient.id)
			if standing:
				var supplier: SupplierDef = Catalog.get_supplier(standing.supplier_id)
				var supplier_name: String = standing.supplier_id
				if supplier:
					supplier_name = supplier.name
				label = "%s\n%.0f %s/wk @ %s  (%s)\nOn hand: %.0f %s" % [
					ingredient.name,
					standing.qty_per_week,
					ingredient.unit,
					UiKit.money(standing.unit_cost),
					supplier_name,
					on_hand,
					ingredient.unit,
				]
			else:
				label = "%s\nNo weekly order\nOn hand: %.0f %s" % [ingredient.name, on_hand, ingredient.unit]
		var btn := _btn(label, false, 110)
		var ingredient_id: String = ingredient.id
		btn.pressed.connect(func():
			_order_ingredient_id = ingredient_id
			_order_supplier_id = ""
			var existing: StandingOrder = null
			if not _viewing_location_id.is_empty():
				existing = GameState.business.get_standing_order(_viewing_location_id, ingredient_id)
			if existing != null:
				_order_supplier_id = existing.supplier_id
				_order_qty = existing.qty_per_week
				_order_step = 2
			else:
				_order_qty = 40.0
				_order_step = 1
			_render(Screen.ORDER)
		)
		box.add_child(btn)

	var starter := _btn("Set Starter Weekly Pack (40/wk each)", false, 72)
	starter.pressed.connect(_on_starter_pack)
	box.add_child(starter)


func _build_order_pick_supplier(box: VBoxContainer) -> void:
	var ingredient: IngredientDef = Catalog.get_ingredient(_order_ingredient_id)
	if ingredient == null:
		_reset_order_flow()
		_render(Screen.ORDER)
		return

	box.add_child(_lbl(ingredient.name, UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Choose a supplier for this weekly schedule.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	var vendors := GameState.order_vendors()
	if vendors.is_empty():
		box.add_child(_lbl("No suppliers will take your order at this credit score.", UiKit.FONT_BODY, UiKit.COLOR_WARN))
		return

	for vendor_any in vendors:
		var supplier: SupplierDef = vendor_any
		var sample: Dictionary = GameState.quote_ingredient_order(supplier.id, ingredient.id, 40.0)
		var btn := _btn(
			"%s\nPay terms: %d days\nSample 40 %s/wk: %s (%s each)" % [
				supplier.name,
				supplier.term_days,
				ingredient.unit,
				UiKit.money(float(sample.get("total", 0.0))),
				UiKit.money(float(sample.get("unit_cost", 0.0))),
			],
			false,
			110
		)
		var supplier_id: String = supplier.id
		btn.pressed.connect(func():
			_order_supplier_id = supplier_id
			if _order_qty <= 0.0:
				_order_qty = 40.0
			_order_step = 2
			_render(Screen.ORDER)
		)
		box.add_child(btn)


func _build_order_quantity(box: VBoxContainer) -> void:
	var quote := GameState.quote_ingredient_order(_order_supplier_id, _order_ingredient_id, _order_qty)
	if quote.is_empty():
		_order_step = 0
		_render(Screen.ORDER)
		return

	box.add_child(_lbl(String(quote["ingredient_name"]), UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Weekly schedule from %s" % String(quote["supplier_name"]), UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	var tiers_card := UiKit.make_card()
	box.add_child(tiers_card)
	var tiers_box := UiKit.make_vbox(8)
	tiers_card.add_child(tiers_box)
	tiers_box.add_child(_lbl("Volume Pricing (locks with schedule)", UiKit.FONT_SECTION, UiKit.COLOR_HEADER, true))
	for row in quote.get("tier_rows", []):
		var mark := ">" if bool(row.get("active", false)) else " "
		var color := UiKit.COLOR_TEAL if bool(row.get("active", false)) else UiKit.COLOR_TEXT
		tiers_box.add_child(_lbl(
			"%s %s: %s / %s" % [mark, String(row["label"]), UiKit.money(float(row["unit_cost"])), String(quote["unit"])],
			UiKit.FONT_BODY,
			color,
			bool(row.get("active", false))
		))

	box.add_child(_lbl("Amount per week", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
	_order_qty_label = _lbl(
		"%.0f %s / week" % [_order_qty, String(quote["unit"])],
		UiKit.FONT_CARD,
		UiKit.COLOR_TEXT,
		true
	)
	box.add_child(_order_qty_label)
	_order_slider = UiKit.make_slider(1, 200, _order_qty, 1)
	_order_slider.value_changed.connect(_on_order_qty_changed)
	box.add_child(_order_slider)
	box.add_child(_lbl("Drag to set weekly quantity (1-200)", UiKit.FONT_MUTED, UiKit.COLOR_MUTED))

	_order_tier_label = _lbl("Current tier: %s" % String(quote["tier_label"]), UiKit.FONT_BODY, UiKit.COLOR_TEAL, true)
	box.add_child(_order_tier_label)
	box.add_child(_lbl(
		"Pay terms: %d days  •  Delivered early each week" % int(quote["term_days"]),
		UiKit.FONT_BODY,
		UiKit.COLOR_MUTED
	))
	_order_total_label = _lbl(
		"%.0f / week at %s  =  %s / week" % [
			float(quote["qty"]),
			UiKit.money(float(quote["unit_cost"])),
			UiKit.money(float(quote["total"])),
		],
		UiKit.FONT_CARD,
		UiKit.COLOR_HEADER,
		true
	)
	box.add_child(_order_total_label)

	var place := _btn("Review Weekly Schedule", true, 72)
	place.pressed.connect(_on_place_order)
	box.add_child(place)

	var location := _current_location()
	if location and GameState.business.get_standing_order(location.id, _order_ingredient_id):
		var cancel := UiKit.make_ghost_button("Cancel Weekly Order", 56)
		cancel.pressed.connect(func():
			GameState.cancel_weekly_order(location.id, _order_ingredient_id)
			GameState.save_game()
			_reset_order_flow()
			_render(Screen.ORDER)
		)
		box.add_child(cancel)


func _on_order_qty_changed(value: float) -> void:
	_order_qty = roundf(value)
	var quote := GameState.quote_ingredient_order(_order_supplier_id, _order_ingredient_id, _order_qty)
	if quote.is_empty():
		return
	if _order_qty_label and is_instance_valid(_order_qty_label):
		_order_qty_label.text = UiKit.wrap_text(
			"%.0f %s / week" % [float(quote["qty"]), String(quote["unit"])],
			_text_width(),
			UiKit.FONT_CARD
		)
	if _order_tier_label and is_instance_valid(_order_tier_label):
		_order_tier_label.text = UiKit.wrap_text(
			"Current tier: %s" % String(quote["tier_label"]),
			_text_width(),
			UiKit.FONT_BODY
		)
	if _order_total_label and is_instance_valid(_order_total_label):
		_order_total_label.text = UiKit.wrap_text(
			"%.0f / week at %s  =  %s / week" % [
				float(quote["qty"]),
				UiKit.money(float(quote["unit_cost"])),
				UiKit.money(float(quote["total"])),
			],
			_text_width(),
			UiKit.FONT_CARD
		)


func _on_place_order() -> void:
	var location := _current_location()
	if location == null:
		_on_message("Select a location before ordering.")
		return
	if _order_ingredient_id.is_empty() or _order_supplier_id.is_empty():
		_on_message("Choose an ingredient and supplier first.")
		return
	if _order_slider and is_instance_valid(_order_slider):
		_order_qty = roundf(_order_slider.value)
	var quote := GameState.quote_ingredient_order(_order_supplier_id, _order_ingredient_id, _order_qty)
	if quote.is_empty():
		_on_message("Could not build that weekly schedule.")
		return
	_show_order_confirm_popup(quote)


func _show_order_confirm_popup(quote: Dictionary) -> void:
	if _order_overlay and is_instance_valid(_order_overlay):
		_order_overlay.queue_free()

	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 100
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	# Attach to root so screen refresh does not destroy the popup mid-tap.
	add_child(overlay)
	_order_overlay = overlay

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.1, 0.12, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(_page_width, size.x - 40.0), 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("FFFDF8")
	style.set_corner_radius_all(20)
	style.set_border_width_all(2)
	style.border_color = UiKit.COLOR_LINE
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	style.shadow_size = 10
	style.shadow_color = Color(0, 0, 0, 0.25)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := UiKit.make_vbox(12)
	panel.add_child(box)
	box.add_child(_lbl("Confirm Weekly Order", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl(String(quote["ingredient_name"]), UiKit.FONT_SECTION, UiKit.COLOR_TEXT, true))
	box.add_child(_lbl("Supplier: %s" % String(quote["supplier_name"]), UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	box.add_child(_lbl(
		"%.0f %s per week at %s" % [
			float(quote["qty"]),
			String(quote["unit"]),
			UiKit.money(float(quote["unit_cost"])),
		],
		UiKit.FONT_BODY,
		UiKit.COLOR_TEXT
	))
	box.add_child(_lbl("Tier: %s" % String(quote["tier_label"]), UiKit.FONT_BODY, UiKit.COLOR_TEAL))
	box.add_child(_lbl("Weekly cost: %s" % UiKit.money(float(quote["total"])), UiKit.FONT_CARD, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl(
		"Fires automatically each Advance Week. Payable terms: %d days." % int(quote["term_days"]),
		UiKit.FONT_BODY,
		UiKit.COLOR_MUTED
	))

	var location_id := _viewing_location_id
	var supplier_id := _order_supplier_id
	var ingredient_id := _order_ingredient_id
	var qty := float(quote["qty"])

	var confirm := _btn("Set Weekly Order", true, 68)
	var cancel := UiKit.make_ghost_button("Cancel", 56)
	confirm.pressed.connect(func():
		_ignore_state_changed = true
		var ok := GameState.set_weekly_order(location_id, supplier_id, ingredient_id, qty)
		_ignore_state_changed = false
		if is_instance_valid(overlay):
			overlay.queue_free()
		_order_overlay = null
		if ok:
			GameState.save_game()
			_on_message(
				"Weekly order set: %s x%.0f/wk at %s." % [
					String(quote["ingredient_name"]),
					qty,
					UiKit.money(float(quote["unit_cost"])),
				]
			)
			_reset_order_flow()
			_render(Screen.ORDER)
		else:
			_on_message("Could not set weekly order. Check supplier credit requirements.")
	)
	cancel.pressed.connect(func():
		if is_instance_valid(overlay):
			overlay.queue_free()
		_order_overlay = null
	)
	box.add_child(confirm)
	box.add_child(cancel)


func _on_starter_pack() -> void:
	var location := _current_location()
	if location == null:
		_toast.text = "Lease a location first."
		return
	var suppliers := GameState.order_vendors()
	if suppliers.is_empty():
		_toast.text = "No suppliers available."
		return
	var supplier: SupplierDef = suppliers[0]
	var ingredients := GameState.menu_ingredients()
	if ingredients.is_empty():
		_toast.text = "No menu ingredients to order."
		return
	for ingredient_any in ingredients:
		var ingredient: IngredientDef = ingredient_any
		GameState.set_weekly_order(location.id, supplier.id, ingredient.id, 40.0)
	GameState.save_game()
	_toast.text = "Starter weekly orders set (40/wk of each menu ingredient)."



func _payable_line_summary(payable: Payable) -> String:
	if payable.type != Payable.Type.INGREDIENTS:
		return ""
	var lines: Array = payable.meta.get("lines", [])
	if lines.is_empty():
		return ""
	var parts: Array[String] = []
	for entry in lines:
		if not (entry is Dictionary):
			continue
		var line: Dictionary = entry
		var name := String(line.get("ingredient_name", "Item"))
		var qty := float(line.get("qty", 0.0))
		parts.append("%s x%.0f" % [name, qty])
	return ", ".join(parts)


func _build_payables() -> void:

	var box := _shell(true)
	box.add_child(_lbl("Payables", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Pay rent, payroll, ingredients, and loans before they go past due.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	var open_payables := GameState.business.open_payables()
	if open_payables.is_empty():
		box.add_child(_lbl("No open payables. Nice.", UiKit.FONT_BODY, UiKit.COLOR_SUCCESS))
	else:
		for payable in open_payables:
			var status := "PAST DUE" if payable.status == Payable.Status.PAST_DUE else "OPEN"
			var card := UiKit.make_card()
			box.add_child(card)
			var card_box := UiKit.make_vbox(8)
			card.add_child(card_box)
			card_box.add_child(_lbl("%s\n%s" % [payable.type_name(), status], UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
			card_box.add_child(_lbl("%s\nDue day %d" % [
				UiKit.money(payable.amount), payable.due_day
			], UiKit.FONT_BODY, UiKit.COLOR_MUTED))
			card_box.add_child(_lbl(payable.description, UiKit.FONT_MUTED, UiKit.COLOR_MUTED))
			var line_summary := _payable_line_summary(payable)
			if not line_summary.is_empty():
				card_box.add_child(_lbl(line_summary, UiKit.FONT_MUTED, UiKit.COLOR_TEAL))
			var pay_btn := _btn("Pay This", true, 56)
			var payable_id: String = payable.id
			pay_btn.pressed.connect(func():
				GameState.pay_payable(payable_id)
				GameState.save_game()
			)
			card_box.add_child(pay_btn)

	var pay_all := UiKit.make_ghost_button("Pay All Affordable")
	pay_all.pressed.connect(func():
		for payable in GameState.business.open_payables().duplicate():
			if GameState.business.cash + 0.001 < payable.amount:
				break
			GameState.pay_payable(payable.id)
		GameState.save_game()
	)
	box.add_child(pay_all)


func _build_employees() -> void:
	var box := _shell(true)
	var location := _current_location()
	box.add_child(_lbl("Employees", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_slot("Team Photo Placeholder", 100, Color("F7D9C4")))
	if location == null:
		return

	box.add_child(_lbl("Current Staff", UiKit.FONT_SECTION, UiKit.COLOR_HEADER, true))
	for employee in location.staff:
		var card := UiKit.make_card()
		box.add_child(card)
		var card_box := UiKit.make_vbox(6)
		card.add_child(card_box)
		card_box.add_child(_lbl("%s\n%s" % [employee.display_name, employee.role_name()], UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
		card_box.add_child(_lbl("Skill %d\n%s / week%s" % [
			employee.skill,
			UiKit.money(employee.weekly_wage),
			"\nOwner" if employee.is_owner else "",
		], UiKit.FONT_BODY, UiKit.COLOR_MUTED))
		if not employee.teachable_recipes.is_empty():
			var teach := UiKit.make_ghost_button("Learn Their Recipe", 52)
			var emp_id: String = employee.id
			var recipe_id: String = employee.teachable_recipes[0]
			teach.pressed.connect(func():
				GameState.teach_recipe_from_cook(location.id, emp_id, recipe_id)
				GameState.save_game()
			)
			card_box.add_child(teach)

	box.add_child(_lbl("Applicants", UiKit.FONT_SECTION, UiKit.COLOR_HEADER, true))
	var refresh := _btn("Refresh Applicants", false, 64)
	refresh.pressed.connect(func():
		_applicants = GameState.generate_applicants(location.id)
		_render(Screen.EMPLOYEES)
	)
	box.add_child(refresh)

	if _applicants.is_empty():
		box.add_child(_lbl("Tap refresh to see who wants to work here.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	else:
		for i in _applicants.size():
			var applicant: Dictionary = _applicants[i]
			var role_name := "Cook" if applicant["role"] == Employee.Role.COOK else "Waiter"
			var teach := ""
			if not applicant["teachable_recipes"].is_empty():
				teach = "\nCan teach a recipe"
			var btn := _btn(
				"%s\n%s  •  Skill %d\n%s/wk%s" % [
					String(applicant["display_name"]),
					role_name,
					int(applicant["skill"]),
					UiKit.money(float(applicant["weekly_wage"])),
					teach,
				],
				false,
				96
			)
			var index := i
			btn.pressed.connect(func(): _hire_applicant(index))
			box.add_child(btn)


func _hire_applicant(index: int) -> void:
	var location := _current_location()
	if location == null or index < 0 or index >= _applicants.size():
		return
	var applicant: Dictionary = _applicants[index]
	var teachable: Array[String] = []
	for recipe_id in applicant["teachable_recipes"]:
		teachable.append(String(recipe_id))
	if GameState.hire_employee(
		location.id,
		applicant["role"],
		int(applicant["skill"]),
		float(applicant["weekly_wage"]),
		String(applicant["display_name"]),
		teachable
	):
		_applicants.remove_at(index)
		GameState.save_game()


func _build_finances() -> void:
	var box := _shell(true)
	var summary := GameState.finance_summary()
	box.add_child(_lbl("Finances", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_slot("Books / Ledger Art", 100, Color("D8E7E3")))

	var card := UiKit.make_card()
	box.add_child(card)
	var card_box := UiKit.make_vbox(10)
	card.add_child(card_box)
	card_box.add_child(_lbl("Cash on hand\n%s" % UiKit.money(float(summary["cash"])), UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
	card_box.add_child(_lbl("Credit score: %d" % int(summary["credit_score"]), UiKit.FONT_BODY, UiKit.COLOR_TEAL))
	card_box.add_child(_lbl("Open payables: %s" % UiKit.money(float(summary["open_payables_total"])), UiKit.FONT_BODY, UiKit.COLOR_TEXT))
	card_box.add_child(_lbl("Payroll due: %s" % UiKit.money(float(summary["payroll_due"])), UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	card_box.add_child(_lbl("Rent due: %s" % UiKit.money(float(summary["rent_due"])), UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	card_box.add_child(_lbl("Ingredients due: %s" % UiKit.money(float(summary["ingredient_due"])), UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	card_box.add_child(_lbl("Loan payments due: %s" % UiKit.money(float(summary["loan_due"])), UiKit.FONT_BODY, UiKit.COLOR_MUTED))
	card_box.add_child(_lbl("Loan balance: %s" % UiKit.money(float(summary["loan_balance"])), UiKit.FONT_BODY, UiKit.COLOR_WARN))

	var loans_btn := _btn("Open Loans", true, 68)
	loans_btn.pressed.connect(func(): _open(Screen.LOANS))
	box.add_child(loans_btn)

	var payables_btn := UiKit.make_ghost_button("Go to Payables")
	payables_btn.pressed.connect(func(): _open(Screen.PAYABLES))
	box.add_child(payables_btn)


func _build_loans() -> void:
	var box := _shell(true)
	box.add_child(_lbl("Loans", UiKit.FONT_TITLE, UiKit.COLOR_HEADER, true))
	box.add_child(_lbl("Monthly repayment schedule. Pay the loan payables from Payables.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))

	if GameState.business.loans.is_empty():
		box.add_child(_lbl("No active loans.", UiKit.FONT_BODY, UiKit.COLOR_MUTED))
		return

	for loan in GameState.business.loans:
		var card := UiKit.make_card()
		box.add_child(card)
		var card_box := UiKit.make_vbox(8)
		card.add_child(card_box)
		card_box.add_child(_lbl("Business Loan", UiKit.FONT_CARD, UiKit.COLOR_TEXT, true))
		card_box.add_child(_lbl("Balance %s" % UiKit.money(loan.balance), UiKit.FONT_BODY, UiKit.COLOR_WARN))
		card_box.add_child(_lbl(
			"Payment %s / mo\n%d months left\nNext due day %d" % [
				UiKit.money(loan.monthly_payment), loan.months_remaining, loan.next_due_day
			],
			UiKit.FONT_BODY,
			UiKit.COLOR_MUTED
		))
		card_box.add_child(_lbl(
			"Rate %.1f%% APR\nOriginal %s" % [loan.annual_rate * 100.0, UiKit.money(loan.principal)],
			UiKit.FONT_MUTED,
			UiKit.COLOR_MUTED
		))
