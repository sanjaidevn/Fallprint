extends Control

const PALE := FallprintCraft.PALE
const MUTED := FallprintCraft.MUTED
const CYAN := FallprintCraft.SEAFOAM
const AMBER := FallprintCraft.BRASS
const GREEN := FallprintCraft.GREEN
const HOT := FallprintCraft.CORAL
const UI_ACTIONS: Dictionary = {"ui_up":11,"ui_down":12,"ui_left":13,"ui_right":14,"ui_accept":0,"ui_cancel":1}
const BINDINGS: Dictionary = {
	"move_left": [[KEY_LEFT,KEY_A], [13], [Vector2(0,-1)]],
	"move_right": [[KEY_RIGHT,KEY_D], [14], [Vector2(0,1)]],
	"jump": [[KEY_SPACE,KEY_UP,KEY_W], [0], []],
	"feather": [[KEY_SHIFT,KEY_Z], [9], []],
	"slam": [[KEY_DOWN,KEY_S], [1,12], []],
	"dash": [[KEY_X,KEY_C], [2], []],
	"retry": [[KEY_R], [4], []],
	"pause_run": [[KEY_ESCAPE], [6], []],
	"ghost_toggle": [[KEY_G], [10], []],
}
const BIND_LABELS: Dictionary = {
	"move_left":"Move left","move_right":"Move right","jump":"Jump","feather":"Feather-Step",
	"slam":"Slam-Drop","dash":"Echo-Dash","retry":"Retry","pause_run":"Pause","ghost_toggle":"Ghost-Trail"
}

var touch: FallprintTouchDeck
var atlas_district := 0
var atlas_selected_level := 0
var run_resumed := false
var route_gauge: FallprintCraft.RouteGauge
var campaign: FallprintCampaign
var stage: FallprintStage
var view: SubViewport
var world_display: TextureRect
var world_frame: ReferenceRect
var ui: Control
var hud: Control
var hud_top_bg: ColorRect
var hud_bottom_bg: ColorRect
var hud_swatch: ColorRect
var touch_pill: FallprintCraft.PlatePanel
var touch_msg_label: Label
var current_page: String = ""
var settings_source: String = "title"
var bind_action: String = ""
var bind_message: Label
var label_room: Label
var label_seals: Label
var label_attempt: Label
var label_message: Label
var label_keys: Label
var label_timer: Label
var atlas_detail_box: VBoxContainer
var game_scale: float = 0.0
var display_ticks: int = 0
var next_delay: int = 0
var start_index: int = 0
var last_device: String = "keyboard"
var jump_edge: bool = false
var touch_jump_hold: int = 0
var dash_edge: bool = false
var slam_edge: bool = false
var retry_edge: bool = false
var keycode_holds: Dictionary = {}
var polled_holds: Dictionary = {}
var verifying: bool = false
var qa: Node = null
var ferry_departure: int = 0
var _cleared_level: int = 0
var _cleared_falls: int = 0
var _cleared_best: bool = false


func _ready() -> void:
	_apply_bindings()
	theme = FallprintCraft.build_theme()
	var bg := ColorRect.new()
	bg.name = "Backdrop"
	bg.color = FallprintCraft.INK_DEEP
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_display = TextureRect.new()
	world_display.name = "PixelWorld"
	world_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world_display.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(world_display)
	world_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_frame = ReferenceRect.new()
	world_frame.name = "ViewportBorder"
	world_frame.border_color = Color("#1e3450")
	world_frame.border_width = 2.0
	world_frame.editor_only = false
	world_frame.visible = false
	world_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_display.add_child(world_frame)
	world_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.name = "WorldViewport"
	view.size = Vector2i(640,360)
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	world_display.texture = view.get_texture()
	campaign = FallprintCampaign.new()
	campaign.name = "RunDirector"
	add_child(campaign)
	campaign.cue.connect(Sound.play_cue)
	campaign.won_pocket.connect(_pocket_cleared)
	campaign.retry_started.connect(_save_falls)
	stage = FallprintStage.new()
	stage.name = "PocketStage"
	stage.game = campaign
	view.add_child(stage)
	var layer := CanvasLayer.new()
	layer.name = "Screens"
	add_child(layer)
	hud = Control.new()
	hud.name = "HUD"
	hud.theme = theme
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui = Control.new()
	ui.name = "Menu"
	ui.theme = theme
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_hud()
	touch = FallprintTouchDeck.new()
	hud.add_child(touch)
	touch.action_down.connect(_touch_action)
	resized.connect(_on_resized)
	_on_resized()
	_show_title()
	var args := OS.get_cmdline_user_args()
	if args.has("--verify-route"):
		verifying = true
		qa = load("res://tests/verify_route.gd").new()
		add_child(qa)
		qa.launch(self)
	if args.has("--verify-state"):
		verifying = true
		qa = load("res://tests/verify_state.gd").new()
		add_child(qa)
		qa.launch(self)


func _safe_insets() -> Array[float]:
	if DisplayServer.get_name() == "headless":
		return [0.0, 0.0, 0.0, 0.0]
	var win := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("android") and win.x > 0.0 and win.y > 0.0 and size.x > 0.0 and size.y > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.size.x > 0.0 and safe.size.y > 0.0:
			var to_ui := size / win
			return [
				clampf(safe.position.x * to_ui.x, 0.0, 96.0),
				clampf(safe.position.y * to_ui.y, 0.0, 48.0),
				clampf((win.x - safe.end.x) * to_ui.x, 0.0, 96.0),
				clampf((win.y - safe.end.y) * to_ui.y, 0.0, 48.0),
			]
	return [0.0, 0.0, 0.0, 0.0]


func _on_resized() -> void:
	_adjust_world()
	_layout_hud()
	if touch:
		touch._layout()
	if current_page in ["title", "atlas", "pause", "settings", "notices", "between", "ending"]:
		match current_page:
			"title": _show_title()
			"atlas": _atlas_sheet()
			"pause": _show_pause()
			"settings": _show_settings(settings_source)
			"notices": _show_notices()


func _adjust_world() -> void:
	if world_display == null or view == null or size.x <= 0.0 or size.y <= 0.0:
		return
	world_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if world_frame:
		world_frame.visible = false
	var aspect: float = size.x / maxf(1.0, size.y)
	var target_size: Vector2i
	if aspect >= (16.0 / 9.0) - 0.005:
		var vw: int = clampi(roundi(360.0 * aspect), 640, 1280)
		target_size = Vector2i(vw, 360)
	else:
		var vh: int = clampi(roundi(640.0 / maxf(0.5, aspect)), 360, 640)
		target_size = Vector2i(640, vh)
	if view.size != target_size:
		view.size = target_size
	if stage:
		stage.queue_redraw()


func _build_theme() -> Theme:
	return FallprintCraft.build_theme()


func _label(value: String, font_size: int, color: Color = PALE, display_font: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", FallprintCraft.FONT_DISPLAY if display_font else FallprintCraft.FONT_UI)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(parent: Node, value: String, action: Callable, accent: bool = false, stripe: Color = CYAN, badge: String = "") -> FallprintCraft.ActionButton:
	var item := FallprintCraft.ActionButton.new()
	item.text = value
	item.is_accent = accent
	item.stripe_color = stripe
	item.badge_text = badge
	item.custom_minimum_size = Vector2(200, 46)
	item.pressed.connect(func() -> void: Sound.play_cue("menu"); action.call())
	parent.add_child(item)
	return item


func _shade(parent: Node, color: Color, rect: Vector4) -> ColorRect:
	var plate := ColorRect.new()
	plate.color = color
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(plate)
	plate.anchor_left = rect.x
	plate.anchor_top = rect.y
	plate.anchor_right = rect.z
	plate.anchor_bottom = rect.w
	return plate


func _margin_wrap(parent: Node, extra_x: float = 40.0, extra_y: float = 30.0) -> MarginContainer:
	var ins := _safe_insets()
	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", int(extra_x + ins[0]))
	mc.add_theme_constant_override("margin_top", int(extra_y + ins[1]))
	mc.add_theme_constant_override("margin_right", int(extra_x + ins[2]))
	mc.add_theme_constant_override("margin_bottom", int(extra_y + ins[3]))
	parent.add_child(mc)
	return mc


func _layer(page: String, dark: bool = true, keep_touch_holds: bool = false) -> void:
	for child: Node in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	var prev_page := current_page
	current_page = page
	var want_touch := page == "live" and (OS.has_feature("android") or OS.get_cmdline_user_args().has("--touch"))
	if touch:
		touch.clear(keep_touch_holds and prev_page == "live" and want_touch)
		touch.visible = want_touch
	hud.visible = page in ["live", "pause", "between"]
	if dark and page != "live":
		_shade(ui, Color("#050a16cc"), Vector4(0, 0, 1, 1))
	if page == "live":
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
	if not (keep_touch_holds and prev_page == "live" and page == "live"):
		touch_jump_hold = 0
		keycode_holds.clear()
		polled_holds.clear()
	if page == "live":
		for act: String in ["jump", "slam", "dash", "retry", "pause_run"]:
			polled_holds[act] = _is_action_down(act)
	_flush_edges()
	_layout_hud()


func _give_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree():
		control.grab_focus()


func _chain_vertical(controls: Array) -> void:
	var valid: Array[Control] = []
	for item: Variant in controls:
		if item is Control and not (item is Button and item.disabled):
			valid.append(item)
	for i in range(valid.size()):
		var prev_ctrl: Control = valid[posmod(i - 1, valid.size())]
		var next_ctrl: Control = valid[(i + 1) % valid.size()]
		valid[i].focus_neighbor_top = prev_ctrl.get_path()
		valid[i].focus_neighbor_bottom = next_ctrl.get_path()


func _show_title() -> void:
	_layer("title", false)
	var here := int(Profile.data.story_level)
	campaign.start_level(here, int(Profile.data.checkpoint))
	if campaign.decks.size() > 4:
		var perch: Dictionary = campaign.decks[mini(4, campaign.decks.size() - 1)]
		campaign.courier.position = Vector2(float(perch.x) + float(perch.w) * 0.5, float(perch.y) - 18.0)
		campaign.courier.ground_id = ""
	stage.preview = true
	stage.reduced = bool(Profile.data.reduced)
	stage.ghost_enabled = false
	stage.queue_redraw()
	Sound.adapt(0)

	var ins := _safe_insets()
	var wing_w := clampf(size.x * 0.42, 430.0, 520.0)
	var wing := FallprintCraft.PlatePanel.new()
	wing.fill_color = Color("#070e1bed")
	wing.edge_color = Color("#2e4866")
	wing.accent_color = AMBER
	wing.cut_size = 16.0
	wing.show_grid = true
	ui.add_child(wing)
	wing.anchor_left = 0.0
	wing.anchor_top = 0.0
	wing.anchor_bottom = 1.0
	wing.offset_left = ins[0]
	wing.offset_right = ins[0] + wing_w

	var ruler := FallprintCraft.DepthRuler.new()
	ruler.accent = Color(FloodAtlas.COLORS[here / 5]).lightened(0.2)
	wing.add_child(ruler)
	ruler.anchor_left = 1.0
	ruler.anchor_right = 1.0
	ruler.anchor_top = 0.0
	ruler.anchor_bottom = 1.0
	ruler.offset_left = -46.0
	ruler.offset_right = -6.0

	var left_pad := MarginContainer.new()
	left_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(left_pad)
	left_pad.anchor_left = 0.0
	left_pad.anchor_top = 0.0
	left_pad.anchor_bottom = 1.0
	left_pad.offset_left = ins[0] + 38.0
	left_pad.offset_right = ins[0] + wing_w - 52.0
	left_pad.offset_top = ins[1] + 38.0
	left_pad.offset_bottom = -ins[3] - 28.0

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 6)
	left_pad.add_child(left_col)
	left_col.add_child(_label("FLOODWORKS  //  TRANSIT AUTHORITY", 14, CYAN))
	var title_lbl := _label("FALLPRINT", 68, PALE, true)
	left_col.add_child(title_lbl)
	left_col.add_child(_label("ATLAS OF THE DROWNED CITY", 19, AMBER, true))
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 2)
	sep.color = Color(AMBER, 0.45)
	left_col.add_child(sep)
	var gap_top := Control.new()
	gap_top.custom_minimum_size = Vector2(0, 18)
	left_col.add_child(gap_top)

	var btns: Array[Control] = []
	var has_resume := here > 0 or int(Profile.data.checkpoint) > 0
	var main_btn := _button(
		left_col,
		"Continue route" if has_resume else "Enter the floodworks",
		func() -> void: _begin(here, false, false, int(Profile.data.checkpoint), true),
		true,
		AMBER,
		"CH.%02d" % (here + 1)
	)
	main_btn.custom_minimum_size.y = 54
	btns.append(main_btn)
	btns.append(_button(left_col, "Open route atlas", _show_atlas, false, CYAN, "%02d / 50" % (int(Profile.data.unlocked) + 1)))
	btns.append(_button(left_col, "Settings & controls", func() -> void: _show_settings("title"), false, CYAN))
	if Profile.data.finished:
		btns.append(_button(left_col, "One-life expedition", func() -> void: _begin(0, true), false, HOT, "1-LIFE"))
	if not OS.has_feature("android"):
		btns.append(_button(left_col, "Exit game", func() -> void: get_tree().quit(), false, MUTED))
	_chain_vertical(btns)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(spacer)
	var footer_text := "10 DISTRICTS  ·  50 CROSSINGS  ·  360 LOCATIONS"
	if int(Profile.data.best) > 0:
		footer_text = "BEST CLEAR  %s  ·  %d / 50 OPEN" % [_time(int(Profile.data.best)), int(Profile.data.unlocked) + 1]
	left_col.add_child(_label(footer_text, 13, MUTED))

	# Right departure manifest card
	var dist_col := Color(FloodAtlas.COLORS[here / 5]).lightened(0.22)
	var card := FallprintCraft.PlatePanel.new()
	card.fill_color = Color("#081322e4")
	card.edge_color = dist_col
	card.accent_color = dist_col
	card.cut_size = 12.0
	ui.add_child(card)
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 0.0
	card.offset_right = -32.0 - ins[2]
	card.offset_left = card.offset_right - minf(440.0, size.x - wing_w - 64.0)
	card.offset_top = 34.0 + ins[1]
	card.offset_bottom = card.offset_top + 152.0

	var card_box := VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 6)
	card.add_child(card_box)
	card_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_box.offset_left = 22
	card_box.offset_top = 16
	card_box.offset_right = -18
	card_box.offset_bottom = -14
	card_box.add_child(_label("NEXT DEPARTURE  /  " + FloodAtlas.district(here).to_upper(), 13, dist_col))
	card_box.add_child(_label("%02d  %s" % [here + 1, FloodAtlas.NAMES[here]], 28, PALE, true))
	var room_total := FloodAtlas.room_count(here)
	card_box.add_child(_label("Location %d of %d  ·  %s" % [campaign.section + 1, room_total, campaign.spec.room_name], 15, MUTED))
	var route_strip := _build_route_dots(here, campaign.section)
	card_box.add_child(route_strip)
	_give_focus.call_deferred(main_btn)


func _build_route_dots(level_idx: int, active_sec: int = -1) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var route_word: String = FloodAtlas.ROUTES[level_idx]
	for i in range(route_word.length()):
		var tok := route_word.substr(i, 1)
		var is_pocket := tok.is_valid_int()
		var is_final := i == route_word.length() - 1
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18 if is_pocket else 12, 8)
		if i == active_sec:
			pip.color = AMBER
		elif is_final:
			pip.color = Color("#63baff")
		elif active_sec >= 0 and i < active_sec:
			pip.color = CYAN
		elif is_pocket:
			pip.color = FallprintCraft.VIOLET
		else:
			pip.color = Color("#314a69")
		row.add_child(pip)
	return row


func _show_atlas() -> void:
	atlas_district = int(Profile.data.story_level) / 5
	atlas_selected_level = int(Profile.data.story_level)
	_atlas_sheet()


func _atlas_sheet() -> void:
	_layer("atlas", false)
	_shade(ui, Color("#070e1bf2"), Vector4(0, 0, 1, 1))
	var tint := Color(FloodAtlas.COLORS[atlas_district]).lightened(0.24)
	var mc := _margin_wrap(ui, 38.0, 26.0)
	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 14)
	mc.add_child(root_col)

	# Header + District Title
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 18)
	root_col.add_child(head_row)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	head_row.add_child(title_box)
	title_box.add_child(_label("FLOODWORKS  //  ROUTE ATLAS", 14, CYAN))
	title_box.add_child(_label(FloodAtlas.DISTRICTS[atlas_district].to_upper(), 42, PALE, true))
	title_box.add_child(_label("District %02d of 10  ·  Crossings %02d–%02d" % [atlas_district + 1, atlas_district * 5 + 1, atlas_district * 5 + 5], 16, tint))

	# 10-District quick-jump ribbon
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(tabs)
	for d_idx in range(10):
		var d_col := Color(FloodAtlas.COLORS[d_idx]).lightened(0.2)
		var tb := _button(tabs, "%02d" % (d_idx + 1), func() -> void:
			atlas_district = d_idx
			atlas_selected_level = d_idx * 5
			_atlas_sheet()
		, d_idx == atlas_district, d_col)
		tb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tb.custom_minimum_size = Vector2(48, 40)

	# Split Body: Crossings list + Blueprint detail panel
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	root_col.add_child(body)

	var list_col := VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.size_flags_stretch_ratio = 1.3
	list_col.add_theme_constant_override("separation", 8)
	body.add_child(list_col)

	var first_btn: Button = null
	var level_btns: Array[Control] = []
	for slot in range(5):
		var idx := atlas_district * 5 + slot
		var rooms_n := FloodAtlas.room_count(idx)
		var badge := "%d LOCS" % rooms_n
		if Profile.data.level_bests.has(str(idx)):
			badge = "BEST %dF  ·  %d LOCS" % [int(Profile.data.level_bests[str(idx)]), rooms_n]
		elif idx > int(Profile.data.unlocked):
			badge = "LOCKED"
		var item := _button(list_col, "%02d   %s" % [idx + 1, FloodAtlas.NAMES[idx]], func() -> void: _begin(idx, false, true), false, tint, badge)
		item.custom_minimum_size.y = 58
		item.badge_color = GREEN if Profile.data.level_bests.has(str(idx)) else tint
		item.disabled = idx > int(Profile.data.unlocked)
		item.focus_entered.connect(func() -> void: _refresh_atlas_detail(idx))
		item.mouse_entered.connect(func() -> void: _refresh_atlas_detail(idx))
		if not item.disabled:
			level_btns.append(item)
			if first_btn == null or idx == atlas_selected_level:
				first_btn = item

	var detail_panel := FallprintCraft.PlatePanel.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 0.95
	detail_panel.fill_color = Color("#0b1729ee")
	detail_panel.edge_color = tint
	detail_panel.accent_color = tint
	detail_panel.show_grid = true
	body.add_child(detail_panel)

	var detail_mc := MarginContainer.new()
	detail_mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_mc.add_theme_constant_override("margin_left", 24)
	detail_mc.add_theme_constant_override("margin_top", 20)
	detail_mc.add_theme_constant_override("margin_right", 22)
	detail_mc.add_theme_constant_override("margin_bottom", 20)
	detail_panel.add_child(detail_mc)

	atlas_detail_box = VBoxContainer.new()
	atlas_detail_box.add_theme_constant_override("separation", 10)
	detail_mc.add_child(atlas_detail_box)
	_refresh_atlas_detail(clampi(atlas_selected_level, atlas_district * 5, atlas_district * 5 + 4))

	# Bottom navigation
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	root_col.add_child(nav)
	var back := _button(nav, "Title", _show_title, false, MUTED)
	var prev := _button(nav, "Previous district", func() -> void: atlas_district -= 1; atlas_selected_level = atlas_district * 5; _atlas_sheet(), false, tint)
	prev.disabled = atlas_district == 0
	var next := _button(nav, "Next district", func() -> void: atlas_district += 1; atlas_selected_level = atlas_district * 5; _atlas_sheet(), false, tint)
	next.disabled = atlas_district == 9
	var nav_focus: Array[Control] = []
	for nb: Control in [back, prev, next]:
		if not (nb as Button).disabled:
			nav_focus.append(nb)
	if not level_btns.is_empty():
		_chain_vertical(level_btns + [back])
		back.focus_neighbor_top = level_btns.back().get_path()
	for i in range(nav_focus.size()):
		nav_focus[i].focus_neighbor_left = nav_focus[posmod(i - 1, nav_focus.size())].get_path()
		nav_focus[i].focus_neighbor_right = nav_focus[(i + 1) % nav_focus.size()].get_path()
	_give_focus.call_deferred(first_btn if first_btn != null else back)


func _refresh_atlas_detail(level_idx: int) -> void:
	if atlas_detail_box == null or not is_instance_valid(atlas_detail_box):
		return
	atlas_selected_level = level_idx
	for c: Node in atlas_detail_box.get_children():
		atlas_detail_box.remove_child(c)
		c.queue_free()
	var info: Dictionary = FloodAtlas.level_summary(level_idx)
	var tint := Color(FloodAtlas.COLORS[int(info.district_index)]).lightened(0.24)
	atlas_detail_box.add_child(_label("CROSSING BLUEPRINT  /  %02d" % (level_idx + 1), 13, tint))
	atlas_detail_box.add_child(_label(str(info.name).to_upper(), 28, PALE, true))
	var rooms_list: Array[String] = info.rooms
	atlas_detail_box.add_child(_build_route_dots(level_idx, -1))
	var seq_lbl := _label("Sequence: " + "  →  ".join(rooms_list), 14, MUTED)
	seq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	atlas_detail_box.add_child(seq_lbl)
	var mech_list: Array[String] = info.mechanics
	var mech_lbl := _label("Hazards & Tools: " + "  ·  ".join(mech_list), 15, CYAN)
	mech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	atlas_detail_box.add_child(mech_lbl)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	atlas_detail_box.add_child(sp)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(tint, 0.4)
	atlas_detail_box.add_child(rule)
	atlas_detail_box.add_child(_label("DOOR MARKINGS", 13, tint))
	for pair: Array in [[false, "Wood Door  /  Checkpoint", "Saves the next location."], [true, "Blue Door  /  Level Exit", "Completes crossing & unlocks next."]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var icon := FallprintCraft.DoorBadge.new()
		icon.is_blue_exit = bool(pair[0])
		row.add_child(icon)
		var txt_col := VBoxContainer.new()
		txt_col.add_theme_constant_override("separation", 1)
		txt_col.add_child(_label(str(pair[1]), 17, PALE))
		txt_col.add_child(_label(str(pair[2]), 13, MUTED))
		row.add_child(txt_col)
		atlas_detail_box.add_child(row)
	atlas_detail_box.add_child(_label("Practice runs preserve your story checkpoint.", 13, tint))


func _begin(index: int, marathon: bool = false, practice: bool = false, checkpoint: int = 0, resume: bool = false) -> void:
	run_resumed = resume and (checkpoint > 0 or int(Profile.data.falls) > 0)
	start_index = index if checkpoint == 0 else -1
	campaign.begin(index, marathon, practice, bool(Profile.data.assist))
	if checkpoint > 0:
		campaign.open_section(checkpoint)
	if resume:
		campaign.level_falls = int(Profile.data.falls)
		campaign.deaths = campaign.level_falls
	_enter_room()


func _save_falls() -> void:
	if not campaign.full_route and not campaign.practice:
		Profile.checkpoint(campaign.level, campaign.section, campaign.level_falls)


func _enter_room(keep_touch_holds: bool = false) -> void:
	_layer("live", false, keep_touch_holds)
	stage.preview = false
	stage.ghost_enabled = bool(Profile.data.ghost)
	stage.reduced = bool(Profile.data.reduced)
	game_scale = 0.0
	Sound.adapt(2 if campaign.section >= 3 else 1)
	_update_hud()
	stage.queue_redraw()


func _make_hud() -> void:
	hud_top_bg = _shade(hud, Color("#070d18eb"), Vector4(0, 0, 1, 0))
	hud_swatch = ColorRect.new()
	hud_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_top_bg.add_child(hud_swatch)

	route_gauge = FallprintCraft.RouteGauge.new()
	hud.add_child(route_gauge)

	hud_bottom_bg = _shade(hud, Color("#070d18eb"), Vector4(0, 1, 1, 1))

	label_room = _label("", 17, PALE)
	hud.add_child(label_room)
	label_seals = _label("", 14, CYAN)
	hud.add_child(label_seals)
	label_timer = _label("", 16, MUTED)
	hud.add_child(label_timer)
	label_attempt = _label("", 17, AMBER)
	label_attempt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(label_attempt)

	label_message = _label("", 16, PALE)
	label_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(label_message)

	label_keys = _label("", 13, MUTED)
	hud.add_child(label_keys)

	touch_pill = FallprintCraft.PlatePanel.new()
	touch_pill.fill_color = Color("#070d18df")
	touch_pill.edge_color = CYAN
	touch_pill.accent_color = CYAN
	touch_pill.cut_size = 6.0
	touch_pill.visible = false
	hud.add_child(touch_pill)
	touch_msg_label = _label("", 14, PALE)
	touch_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touch_msg_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	touch_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	touch_pill.add_child(touch_msg_label)
	touch_msg_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_msg_label.offset_left = 16
	touch_msg_label.offset_right = -16
	touch_msg_label.offset_top = 4
	touch_msg_label.offset_bottom = -4
	_layout_hud()


func _layout_hud() -> void:
	if hud_top_bg == null:
		return
	var ins := _safe_insets()
	var top_h := 48.0 + ins[1]
	var is_touch := touch != null and touch.visible
	hud_top_bg.offset_bottom = top_h
	hud_swatch.position = Vector2(14.0 + ins[0], 11.0 + ins[1])
	hud_swatch.size = Vector2(6.0, 26.0)

	route_gauge.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	route_gauge.offset_left = 14.0 + ins[0]
	route_gauge.offset_right = -14.0 - ins[2]
	route_gauge.offset_top = top_h - 4.0
	route_gauge.offset_bottom = top_h + 6.0

	label_room.position = Vector2(28.0 + ins[0], 12.0 + ins[1])
	label_seals.position = Vector2(500.0 + ins[0], 14.0 + ins[1])

	label_attempt.anchor_left = 1.0
	label_attempt.anchor_right = 1.0
	var right_pad := (88.0 if is_touch else 20.0) + ins[2]
	label_attempt.offset_right = -right_pad
	label_attempt.offset_left = -right_pad - 240.0
	label_attempt.offset_top = 12.0 + ins[1]

	label_timer.anchor_left = 1.0
	label_timer.anchor_right = 1.0
	label_timer.offset_right = -right_pad - 210.0
	label_timer.offset_left = -right_pad - 320.0
	label_timer.offset_top = 13.0 + ins[1]
	label_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	hud_bottom_bg.visible = not is_touch
	hud_bottom_bg.offset_top = -58.0 - ins[3]
	label_message.visible = not is_touch
	label_message.anchor_top = 1.0
	label_message.anchor_bottom = 1.0
	label_message.anchor_right = 1.0
	label_message.offset_left = 20.0 + ins[0]
	label_message.offset_right = -20.0 - ins[2]
	label_message.offset_top = -52.0 - ins[3]
	label_keys.visible = not is_touch
	label_keys.anchor_top = 1.0
	label_keys.anchor_bottom = 1.0
	label_keys.offset_left = 20.0 + ins[0]
	label_keys.offset_top = -25.0 - ins[3]

	if touch_pill:
		touch_pill.visible = is_touch and current_page == "live" and not touch_msg_label.text.is_empty()
		var pill_w := minf(880.0, maxf(360.0, size.x - 140.0 - ins[0] - ins[2]))
		var two_lines := touch_msg_label.text.length() > 82
		touch_pill.anchor_left = 0.5
		touch_pill.anchor_right = 0.5
		touch_pill.anchor_top = 0.0
		touch_pill.offset_left = -pill_w * 0.5
		touch_pill.offset_right = pill_w * 0.5
		touch_pill.offset_top = top_h + 10.0
		touch_pill.offset_bottom = top_h + (54.0 if two_lines else 38.0)


func _update_hud() -> void:
	var total := FloodAtlas.room_count(campaign.level)
	var dist_col := Color(FloodAtlas.COLORS[campaign.level / 5]).lightened(0.24)
	hud_swatch.color = dist_col
	route_gauge.total_rooms = total
	route_gauge.current_room = campaign.section
	route_gauge.room_fraction = clampf(campaign.courier.position.x / maxf(1.0, float(campaign.spec.width)), 0.0, 1.0)
	route_gauge.accent = dist_col
	route_gauge.queue_redraw()

	label_room.text = "%02d  %s   /   %d·%d  %s" % [campaign.level + 1, FloodAtlas.NAMES[campaign.level], campaign.section + 1, total, campaign.spec.room_name]
	var seals := campaign.seal_status()
	if seals.y > 0:
		label_seals.visible = true
		label_seals.position.x = label_room.position.x + label_room.get_minimum_size().x + 18.0
		var s_txt := "SEALS "
		for s_i in range(seals.y):
			s_txt += "◆" if s_i < seals.x else ("×" if campaign.flags.has("broken_seal") else "◇")
		label_seals.text = s_txt
		label_seals.add_theme_color_override("font_color", GREEN if seals.x == seals.y else (HOT if campaign.flags.has("broken_seal") else CYAN))
	else:
		label_seals.visible = false

	label_attempt.text = "%d FALLS  ·  TRY %d" % [campaign.level_falls, campaign.attempt]
	label_timer.text = _time(campaign.total_ticks) if Profile.data.timer or campaign.full_route else ""

	var text: String = _hint()
	var tone: Color = PALE
	if campaign.status == "dead":
		text = "%s · Returning to door" % campaign.fault
		tone = HOT
	elif campaign.message_age > 0:
		text = campaign.message
		tone = CYAN
	elif not campaign.fault.is_empty():
		text = "%s · Last try. %s" % [campaign.fault, _hint()]
		tone = HOT
	label_message.text = text
	label_message.add_theme_color_override("font_color", tone)
	touch_msg_label.text = text
	touch_msg_label.add_theme_color_override("font_color", tone)
	touch_pill.edge_color = tone
	touch_pill.accent_color = tone
	touch_pill.visible = touch != null and touch.visible and current_page == "live" and not text.is_empty()
	var pill_h := 54.0 if text.length() > 82 else 38.0
	touch_pill.offset_bottom = touch_pill.offset_top + pill_h
	touch_pill.queue_redraw()
	var device: String = "pad" if last_device == "controller" else "key"
	label_keys.text = "%s/%s MOVE  ·  %s JUMP  ·  %s FEATHER  ·  %s SLAM  ·  %s ECHO  ·  %s RETRY  ·  %s PAUSE" % [
		_binding("move_left", device), _binding("move_right", device), _binding("jump", device), _binding("feather", device),
		_binding("slam", device), _binding("dash", device), _binding("retry", device), _binding("pause_run", device)
	]


func _time(ticks: int) -> String:
	var seconds: float = ticks / 60.0
	return "%02d:%05.2f" % [int(seconds / 60.0), fmod(seconds, 60.0)]


func _pocket_cleared() -> void:
	var final_door := campaign.section + 1 == FloodAtlas.room_count(campaign.level)
	if not final_door:
		campaign.open_section(campaign.section + 1)
		if not campaign.practice and not campaign.full_route:
			Profile.checkpoint(campaign.level, campaign.section, campaign.level_falls)
		campaign._note("Checkpoint · " + campaign.spec.room_name + "  /  " + _hint())
		_enter_room(true)
		return
	_cleared_level = campaign.level
	_cleared_falls = campaign.level_falls
	_cleared_best = false
	if not campaign.practice and not campaign.full_route:
		var key := str(campaign.level)
		if not campaign.assisted and (not Profile.data.level_bests.has(key) or campaign.level_falls < int(Profile.data.level_bests[key])):
			Profile.data.level_bests[key] = campaign.level_falls
			_cleared_best = true
		Profile.finish_pocket(campaign.level)
	if campaign.practice or campaign.level == 49:
		if not campaign.practice:
			Profile.finish_escape(campaign.total_ticks, campaign.deaths, campaign.assisted, campaign.full_route, start_index == 0 and not run_resumed)
		_show_end(campaign.practice)
		return
	_layer("between", true)
	next_delay = 90
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(center)
	var card := FallprintCraft.PlatePanel.new()
	card.custom_minimum_size = Vector2(560, 250)
	card.fill_color = Color("#0b1829f5")
	card.edge_color = CYAN
	card.accent_color = Color("#63baff")
	card.show_grid = true
	center.add_child(card)
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 28)
	mc.add_theme_constant_override("margin_top", 22)
	mc.add_theme_constant_override("margin_right", 28)
	mc.add_theme_constant_override("margin_bottom", 22)
	card.add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	mc.add_child(col)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	col.add_child(hrow)
	var badge := FallprintCraft.DoorBadge.new()
	badge.is_blue_exit = true
	hrow.add_child(badge)
	var htxt := VBoxContainer.new()
	hrow.add_child(htxt)
	htxt.add_child(_label("BLUE DOOR  /  CROSSING CLEARED", 14, CYAN))
	htxt.add_child(_label("%02d  %s" % [_cleared_level + 1, FloodAtlas.NAMES[_cleared_level]], 24, PALE, true))
	var stats := "%d %s" % [_cleared_falls, "fall" if _cleared_falls == 1 else "falls"]
	if _cleared_best:
		stats += "  ·  NEW RECORD"
	col.add_child(_label(stats, 16, GREEN if _cleared_best else AMBER))
	var next_lvl := _cleared_level + 1
	var next_col := Color(FloodAtlas.COLORS[next_lvl / 5]).lightened(0.24)
	col.add_child(_label("NEXT  ·  %02d  %s  (%s)" % [next_lvl + 1, FloodAtlas.NAMES[next_lvl], FloodAtlas.district(next_lvl)], 16, next_col))
	var cont := _button(col, "Continue to next crossing", _next, true, CYAN, "JUMP / TAP")
	_give_focus.call_deferred(cont)


func _next() -> void:
	campaign.start_level(campaign.level + 1)
	_enter_room()


func _hint() -> String:
	return campaign.spec.hint.replace("SPACE","Jump").replace("SHIFT","Feather").replace("press X","use Echo").replace("press DOWN","use Slam")


func _show_end(practice: bool) -> void:
	_layer("ending", false)
	ferry_departure = 0 if practice or Profile.data.reduced else 155
	Sound.adapt(0)
	var ins := _safe_insets()
	var wing := FallprintCraft.PlatePanel.new()
	wing.fill_color = Color("#070e1be6")
	wing.edge_color = GREEN if not practice else CYAN
	wing.accent_color = GREEN if not practice else CYAN
	wing.show_grid = true
	ui.add_child(wing)
	wing.anchor_left = 0.0
	wing.anchor_top = 0.0
	wing.anchor_bottom = 1.0
	wing.offset_left = ins[0]
	wing.offset_right = ins[0] + minf(580.0, size.x * 0.52)

	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 42)
	mc.add_theme_constant_override("margin_top", int(46 + ins[1]))
	mc.add_theme_constant_override("margin_right", 36)
	mc.add_theme_constant_override("margin_bottom", int(30 + ins[3]))
	wing.add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	mc.add_child(col)
	col.add_child(_label("EXPEDITION COMPLETE" if not practice else "PRACTICE COMPLETE", 15, GREEN))
	col.add_child(_label("THE DAYBREAK FERRY" if not practice else FloodAtlas.NAMES[campaign.level].to_upper(), 48, PALE, true))
	var sub := _label("The city’s floodlamps recede astern as the courier clears the outer lock." if not practice else "Blue door cleared. Choose another crossing or step back to the atlas.", 18, MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	col.add_child(_label("%s   /   %d %s" % [_time(campaign.total_ticks), campaign.deaths, "fall" if campaign.deaths == 1 else "falls"], 22, AMBER, true))
	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(0, 14)
	col.add_child(sp1)
	var btns: Array[Control] = []
	var back := _button(col, "Return to title", _show_title, true, AMBER)
	btns.append(back)
	if practice:
		btns.append(_button(col, "Replay crossing", func() -> void: _begin(campaign.level, false, true), false, CYAN))
		btns.append(_button(col, "Route atlas", _show_atlas, false, CYAN))
	else:
		btns.append(_button(col, "Start escape again", func() -> void: _begin(0), false, CYAN))
		btns.append(_button(col, "One-life expedition", func() -> void: _begin(0, true), false, HOT))
	_chain_vertical(btns)
	var sp2 := Control.new()
	sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp2)
	if not practice:
		col.add_child(_label("FALLPRINT  /  ORIGINAL PIXEL ART, MUSIC AND DESIGN", 13, MUTED))
	_give_focus.call_deferred(back)


func _show_pause() -> void:
	_layer("pause")
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(center)
	var card := FallprintCraft.PlatePanel.new()
	card.custom_minimum_size = Vector2(460, 410)
	card.fill_color = Color("#091525f4")
	card.edge_color = AMBER
	card.accent_color = AMBER
	card.show_grid = true
	center.add_child(card)
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 28)
	mc.add_theme_constant_override("margin_top", 24)
	mc.add_theme_constant_override("margin_right", 28)
	mc.add_theme_constant_override("margin_bottom", 24)
	card.add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	mc.add_child(col)
	col.add_child(_label("%02d  %s  ·  LOC %d/%d" % [campaign.level + 1, FloodAtlas.NAMES[campaign.level].to_upper(), campaign.section + 1, FloodAtlas.room_count(campaign.level)], 13, CYAN))
	col.add_child(_label("CROSSING PAUSED", 36, PALE, true))
	col.add_child(_label("%s  ·  %d falls" % [campaign.spec.room_name, campaign.level_falls], 15, MUTED))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	col.add_child(sp)
	var btns: Array[Control] = []
	var resume := _button(col, "Resume", _enter_room, true, AMBER)
	btns.append(resume)
	btns.append(_button(col, "Retry from door", func() -> void: campaign.retry(true); _enter_room(), false, CYAN))
	btns.append(_button(col, "Settings & controls", func() -> void: _show_settings("pause"), false, CYAN))
	btns.append(_button(col, "Open route atlas", _show_atlas, false, CYAN))
	btns.append(_button(col, "Return to title", _show_title, false, MUTED))
	_chain_vertical(btns)
	_give_focus.call_deferred(resume)


func _toggle(parent: Node, label: String, key: String) -> CheckButton:
	var check := FallprintCraft.SwitchRow.new()
	check.text = label
	check.button_pressed = bool(Profile.data[key])
	check.custom_minimum_size = Vector2(320, 44)
	parent.add_child(check)
	check.toggled.connect(func(active: bool) -> void:
		Profile.data[key] = active
		Profile.keep()
		stage.reduced = bool(Profile.data.reduced)
		stage.ghost_enabled = bool(Profile.data.ghost)
		if key == "assist" and active and settings_source == "pause":
			campaign.assisted = true
	)
	return check


func _volume(parent: Node, title: String, key: String) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := _label(title, 14, MUTED)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var pct := _label("%d%%" % roundi(float(Profile.data[key]) * 100.0), 14, CYAN)
	row.add_child(pct)
	var slide := HSlider.new()
	slide.max_value = 1.0
	slide.step = 0.01
	slide.value = float(Profile.data[key])
	slide.custom_minimum_size = Vector2(260, 26)
	parent.add_child(slide)
	slide.value_changed.connect(func(value: float) -> void:
		Profile.data[key] = value
		pct.text = "%d%%" % roundi(value * 100.0)
		Sound.apply_levels()
	)
	slide.drag_ended.connect(func(_changed: bool) -> void: Profile.keep())
	slide.focus_exited.connect(Profile.keep)
	return slide


func _show_settings(from_page: String) -> void:
	settings_source = from_page
	_layer("settings")
	var mc := _margin_wrap(ui, 38.0, 24.0)
	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 12)
	mc.add_child(root_col)
	root_col.add_child(_label("FLOODWORKS  //  SYSTEM & INPUT", 14, CYAN))
	root_col.add_child(_label("SETTINGS & CONTROLS", 38, PALE, true))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root_col.add_child(body)

	var left_panel := FallprintCraft.PlatePanel.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.72
	left_panel.fill_color = Color("#0b1729ee")
	left_panel.edge_color = CYAN
	left_panel.accent_color = CYAN
	body.add_child(left_panel)
	var left_mc := MarginContainer.new()
	left_mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left_mc.add_theme_constant_override("margin_left", 20)
	left_mc.add_theme_constant_override("margin_top", 18)
	left_mc.add_theme_constant_override("margin_right", 20)
	left_mc.add_theme_constant_override("margin_bottom", 18)
	left_panel.add_child(left_mc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	left_mc.add_child(box)

	var left_controls: Array[Control] = []
	var focus := _toggle(box, "Show Ghost-Trail", "ghost")
	left_controls.append(focus)
	left_controls.append(_toggle(box, "Reduce animated effects", "reduced"))
	left_controls.append(_toggle(box, "75% speed assist", "assist"))
	left_controls.append(_toggle(box, "Show run timer", "timer"))
	left_controls.append(_volume(box, "MUSIC LEVEL", "music"))
	left_controls.append(_volume(box, "EFFECTS LEVEL", "effects"))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(sp)
	if not OS.has_feature("android"):
		left_controls.append(_button(box, "Toggle fullscreen", _toggle_fullscreen, false, CYAN))
	left_controls.append(_button(box, "Back", _settings_back, true, AMBER))
	_chain_vertical(left_controls)

	var right_panel := FallprintCraft.PlatePanel.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.15
	right_panel.fill_color = Color("#0b1729ee")
	right_panel.edge_color = AMBER
	right_panel.accent_color = AMBER
	right_panel.show_grid = true
	body.add_child(right_panel)
	var right_mc := MarginContainer.new()
	right_mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right_mc.add_theme_constant_override("margin_left", 22)
	right_mc.add_theme_constant_override("margin_top", 18)
	right_mc.add_theme_constant_override("margin_right", 22)
	right_mc.add_theme_constant_override("margin_bottom", 18)
	right_panel.add_child(right_mc)

	if OS.has_feature("android"):
		var help := VBoxContainer.new()
		help.add_theme_constant_override("separation", 10)
		right_mc.add_child(help)
		help.add_child(_label("TOUCH DECK LAYOUT", 16, CYAN))
		for line: String in [
			"Left rocker · Hold arrow or slide thumb seamlessly between ◀ and ▶",
			"Jump · Primary bottom-right pad. Hold for apex height",
			"Feather · Left of Jump. Hold while descending onto glass",
			"Echo · Above Jump. Tap in mid-air to dash & drop a phantom",
			"Slam · Above Feather. Tap in mid-air to drop & invert violet plates",
			"Ⅱ · Top-right header button opens pause & retry"
		]:
			var lbl := _label(line, 18, PALE)
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			help.add_child(lbl)
		var hsp := Control.new()
		hsp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		help.add_child(hsp)
		_button(help, "Engine notices", _show_notices, false, MUTED)
		_give_focus.call_deferred(focus)
		return

	var bindings := VBoxContainer.new()
	bindings.add_theme_constant_override("separation", 5)
	right_mc.add_child(bindings)
	bindings.add_child(_label("KEYBOARD & GAMEPAD BINDINGS", 14, AMBER))
	for action: String in BIND_LABELS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		bindings.add_child(row)
		var caption := _label(BIND_LABELS[action], 16)
		caption.custom_minimum_size.x = 138
		row.add_child(caption)
		var key := _button(row, "Key: " + _binding(action, "key"), func() -> void: _capture(action), false, CYAN)
		var pad := _button(row, "Pad: " + _binding(action, "pad"), func() -> void: _capture(action), false, AMBER)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.custom_minimum_size = Vector2(150, 38)
		pad.custom_minimum_size = Vector2(150, 38)
	bind_message = _label("Select an action, then press a key or controller button.", 14, AMBER)
	bindings.add_child(bind_message)
	var bsp := Control.new()
	bsp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bindings.add_child(bsp)
	var bfoot := HBoxContainer.new()
	bfoot.add_theme_constant_override("separation", 10)
	bindings.add_child(bfoot)
	var rst := _button(bfoot, "Restore default bindings", func() -> void:
		Profile.data.binds = {}
		Profile.keep()
		_apply_bindings()
		_show_settings(settings_source)
	, false, HOT)
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nt := _button(bfoot, "Engine notices", _show_notices, false, MUTED)
	nt.custom_minimum_size.x = 180
	_give_focus.call_deferred(focus)


func _show_notices() -> void:
	_layer("notices")
	var mc := _margin_wrap(ui, 40.0, 26.0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	mc.add_child(col)
	col.add_child(_label("LEGAL  //  OPEN SOURCE LICENSES", 14, CYAN))
	col.add_child(_label("ENGINE NOTICES", 36, PALE, true))
	var body := TextEdit.new()
	body.editable = false
	body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var items := PackedStringArray([Engine.get_license_text()])
	var licenses := Engine.get_license_info()
	for key in licenses:
		items.append(str(key) + "\n" + str(licenses[key]))
	body.text = "\n\n".join(items)
	col.add_child(body)
	var nav := HBoxContainer.new()
	col.add_child(nav)
	_give_focus.call_deferred(_button(nav, "Back to settings", func() -> void: _show_settings(settings_source), true, AMBER))


func _settings_back() -> void:
	bind_action = ""
	if settings_source == "pause":
		_show_pause()
	else:
		_show_title()


func _toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _capture(action: String) -> void:
	bind_action = action
	bind_message.text = "Press a key or controller button for " + BIND_LABELS[action] + "."


func _binding(action: String, group: String) -> String:
	var slots: Dictionary = Profile.data.binds.get(action, {})
	var id: int = int(slots.get(group, BINDINGS[action][0 if group == "key" else 1][0]))
	if group == "key":
		return OS.get_keycode_string(id).to_upper()
	return ["A","B","X","Y","VIEW","GUIDE","MENU","L3","R3","LB","RB","D↑","D↓","D←","D→"][clampi(id, 0, 14)]


func _apply_bindings() -> void:
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.26)
		InputMap.action_erase_events(action)
		var keysets: Array = BINDINGS[action]
		var custom: Dictionary = Profile.data.binds.get(action, {})
		for id: int in ([int(custom.key)] if custom.has("key") else keysets[0]):
			var event := InputEventKey.new()
			event.physical_keycode = id
			InputMap.action_add_event(action, event)
		for id: int in ([int(custom.pad)] if custom.has("pad") else keysets[1]):
			var event := InputEventJoypadButton.new()
			event.button_index = id as JoyButton
			InputMap.action_add_event(action, event)
		for value: Vector2 in keysets[2]:
			var event := InputEventJoypadMotion.new()
			event.axis = int(value.x) as JoyAxis
			event.axis_value = value.y
			InputMap.action_add_event(action, event)
	for action: String in UI_ACTIONS:
		var event := InputEventJoypadButton.new()
		event.button_index = int(UI_ACTIONS[action]) as JoyButton
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


func _handle_binding(event: InputEvent) -> bool:
	if bind_action.is_empty() or not event.is_pressed() or event.is_echo():
		return false
	var group: String = ""
	var id: int = -1
	if event is InputEventKey:
		id = event.physical_keycode
		group = "key"
	elif event is InputEventJoypadButton:
		id = event.button_index
		group = "pad"
	if id <= 0 and group == "key" or id < 0:
		return false
	for action: String in BINDINGS:
		if action == bind_action:
			continue
		var custom: Dictionary = Profile.data.binds.get(action, {})
		if (custom.has(group) and int(custom[group]) == id) or (not custom.has(group) and id in BINDINGS[action][0 if group == "key" else 1]):
			bind_message.text = "Already used by " + BIND_LABELS[action] + ". Choose another."
			return true
	var slots: Dictionary = Profile.data.binds.get(bind_action, {})
	slots[group] = id
	Profile.data.binds[bind_action] = slots
	bind_action = ""
	Profile.keep()
	_apply_bindings()
	_show_settings(settings_source)
	return true


func _touch_action(key: String) -> void:
	match key:
		"jump":
			jump_edge = true
			touch_jump_hold = 15
		"dash": dash_edge = true
		"slam":
			slam_edge = true
			touch_jump_hold = 0
		"pause_run": _show_pause()


func _action_has_keycode(action: String, code: int) -> bool:
	if code <= 0:
		return false
	var custom: Dictionary = Profile.data.binds.get(action, {})
	if custom.has("key"):
		return int(custom.key) == code
	return code in BINDINGS[action][0]


func _is_action_down(action: String) -> bool:
	return Input.is_action_pressed(action) or int(keycode_holds.get(action, 0)) > 0


func _sample_live_actions() -> Dictionary:
	var go_right: bool = _is_action_down("move_right") or (touch != null and touch.held("move_right"))
	var go_left: bool = _is_action_down("move_left") or (touch != null and touch.held("move_left"))
	var axis_val: float = Input.get_axis("move_left", "move_right")
	if touch != null:
		axis_val += float(touch.held("move_right")) - float(touch.held("move_left"))
	if int(keycode_holds.get("move_right", 0)) > 0:
		axis_val += 1.0
	if int(keycode_holds.get("move_left", 0)) > 0:
		axis_val -= 1.0
	axis_val = clampf(axis_val, -1.0, 1.0)
	if is_zero_approx(axis_val) and (go_right != go_left):
		axis_val = 1.0 if go_right else -1.0
	if slam_edge or _is_action_down("slam") or (touch != null and touch.held("slam")):
		touch_jump_hold = 0
	return {
		"axis": axis_val,
		"jump": jump_edge,
		"hold": _is_action_down("jump") or (touch != null and touch.held("jump")) or touch_jump_hold > 0,
		"slam": slam_edge,
		"dash": dash_edge,
		"retry": retry_edge,
		"feather": _is_action_down("feather") or (touch != null and touch.held("feather"))
	}


func _input(event: InputEvent) -> void:
	if verifying:
		return
	if current_page == "live" and touch != null and touch.respond(event):
		get_viewport().set_input_as_handled()
		return
	if current_page == "settings" and _handle_binding(event):
		get_viewport().set_input_as_handled()
		return
	var ek: InputEventKey = event as InputEventKey
	var is_kc: bool = ek != null and ek.physical_keycode == 0 and ek.keycode > 0
	if is_kc:
		for action: String in BINDINGS:
			if _action_has_keycode(action, ek.keycode):
				if ek.pressed:
					keycode_holds[action] = ek.keycode
				elif int(keycode_holds.get(action, 0)) == ek.keycode:
					keycode_holds.erase(action)
	if ek != null and ek.is_pressed():
		last_device = "keyboard"
	elif event is InputEventJoypadButton and event.is_pressed():
		last_device = "controller"
	var pause_hit: bool = event.is_action_pressed("pause_run") or (is_kc and ek.pressed and not ek.is_echo() and _action_has_keycode("pause_run", ek.keycode))
	if pause_hit or (current_page != "live" and event.is_action_pressed("ui_cancel")):
		if current_page == "live":
			_show_pause()
		elif current_page == "pause":
			_enter_room()
		elif current_page == "atlas" or current_page == "ending":
			_show_title()
		elif current_page == "settings":
			_settings_back()
		elif current_page == "notices":
			_show_settings(settings_source)
		elif current_page == "between":
			_next()
		get_viewport().set_input_as_handled()
		return
	if current_page == "between" and (event.is_action_pressed("jump") or (event is InputEventScreenTouch and event.pressed)):
		_next()
		get_viewport().set_input_as_handled()
	elif current_page == "live" and not event.is_echo():
		var is_kc_press: bool = is_kc and ek.pressed
		jump_edge = jump_edge or event.is_action_pressed("jump") or (is_kc_press and _action_has_keycode("jump", ek.keycode))
		slam_edge = slam_edge or event.is_action_pressed("slam") or (is_kc_press and _action_has_keycode("slam", ek.keycode))
		dash_edge = dash_edge or event.is_action_pressed("dash") or (is_kc_press and _action_has_keycode("dash", ek.keycode))
		retry_edge = retry_edge or event.is_action_pressed("retry") or (is_kc_press and _action_has_keycode("retry", ek.keycode))
		if event.is_action_pressed("ghost_toggle") or (is_kc_press and _action_has_keycode("ghost_toggle", ek.keycode)):
			Profile.data.ghost = not Profile.data.ghost
			Profile.keep()
			stage.ghost_enabled = bool(Profile.data.ghost)


func _flush_edges() -> void:
	jump_edge = false
	slam_edge = false
	dash_edge = false
	retry_edge = false


func _physics_process(_delta: float) -> void:
	if campaign == null:
		return
	display_ticks += 1
	if verifying and qa != null:
		qa.drive(self)
		_update_hud()
		stage.queue_redraw()
		return
	if current_page == "title":
		stage.preview_clock = display_ticks
		stage.queue_redraw()
	elif current_page == "live":
		for act: String in ["jump", "slam", "dash", "retry", "pause_run"]:
			var now_down: bool = _is_action_down(act)
			var just_hit: bool = (now_down and not bool(polled_holds.get(act, false))) or Input.is_action_just_pressed(act)
			polled_holds[act] = now_down
			if just_hit:
				match act:
					"jump": jump_edge = true
					"slam": slam_edge = true
					"dash": dash_edge = true
					"retry": retry_edge = true
					"pause_run":
						_show_pause()
						return
		game_scale += 0.75 if Profile.data.assist else 1.0
		if game_scale >= 1.0:
			game_scale -= 1.0
			var actions: Dictionary = _sample_live_actions()
			if touch_jump_hold > 0:
				touch_jump_hold -= 1
			campaign.tick(actions)
			_flush_edges()
			_update_hud()
			stage.queue_redraw()
	elif current_page == "between":
		next_delay -= 1
		if next_delay <= 0:
			_next()
	elif current_page == "ending" and ferry_departure > 0:
		ferry_departure -= 1
		var speed: float = lerpf(0.25, 2.4, 1.0 - ferry_departure / 155.0)
		var ferry: Dictionary = campaign.floor_by_id("ferry")
		if not ferry.is_empty():
			ferry.x = float(ferry.x) + speed
			campaign.courier.position.x += speed
			campaign.clock += 1
			stage.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if current_page == "live":
			_show_pause()
		elif current_page == "pause":
			_enter_room()
		elif current_page == "settings":
			_settings_back()
		elif current_page == "notices":
			_show_settings(settings_source)
		elif current_page == "atlas" or current_page == "ending":
			_show_title()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and current_page == "live" and not verifying:
		_show_pause()
