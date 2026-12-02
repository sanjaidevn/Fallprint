class_name FallprintCraft
extends RefCounted

const FONT_DISPLAY: FontFile = preload("res://art/fonts/FallprintDisplay.ttf")
const FONT_UI: FontFile = preload("res://art/fonts/FallprintUI.ttf")

const INK_DEEP := Color("#070d18")
const SLATE_BG := Color("#0c1728")
const PANEL_BG := Color("#0e1c2fed")
const PLATE_BG := Color("#122338")
const PLATE_HOVER := Color("#183049")
const PLATE_EDGE := Color("#365370")
const BRASS := Color("#efb562")
const BRASS_LIT := Color("#ffd996")
const SEAFOAM := Color("#7ee8cf")
const CORAL := Color("#ff7383")
const VIOLET := Color("#c68fff")
const GREEN := Color("#9ded9c")
const PALE := Color("#ebf2f9")
const MUTED := Color("#8ca4bf")
const INK_TEXT := Color("#0b1322")


static func chamfer_pts(r: Rect2, cut_tl: float = 8.0, cut_tr: float = 0.0, cut_br: float = 8.0, cut_bl: float = 0.0) -> PackedVector2Array:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var pts := PackedVector2Array()
	if cut_tl > 0.0:
		pts.append(Vector2(x0, y0 + cut_tl))
		pts.append(Vector2(x0 + cut_tl, y0))
	else:
		pts.append(Vector2(x0, y0))
	if cut_tr > 0.0:
		pts.append(Vector2(x1 - cut_tr, y0))
		pts.append(Vector2(x1, y0 + cut_tr))
	else:
		pts.append(Vector2(x1, y0))
	if cut_br > 0.0:
		pts.append(Vector2(x1, y1 - cut_br))
		pts.append(Vector2(x1 - cut_br, y1))
	else:
		pts.append(Vector2(x1, y1))
	if cut_bl > 0.0:
		pts.append(Vector2(x0 + cut_bl, y1))
		pts.append(Vector2(x0, y1 - cut_bl))
	else:
		pts.append(Vector2(x0, y1))
	return pts


static func draw_chamfer_plate(ci: CanvasItem, r: Rect2, fill: Color, edge: Color, accent: Color, cut: float = 8.0, rivets: bool = true) -> void:
	var pts := chamfer_pts(r, cut, 0.0, cut, 0.0)
	ci.draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, edge, 1.5)
	if accent.a > 0.0:
		ci.draw_rect(Rect2(r.position.x, r.position.y + cut, 3.0, maxf(4.0, r.size.y - cut - 4.0)), accent)
	ci.draw_line(Vector2(r.position.x + cut + 2.0, r.position.y + 1.5), Vector2(r.end.x - 4.0, r.position.y + 1.5), Color(1, 1, 1, 0.09), 1.0)
	if rivets and r.size.x > 40.0 and r.size.y > 28.0:
		var riv := Color(edge, 0.7)
		ci.draw_rect(Rect2(r.end.x - 9.0, r.position.y + 6.0, 2.0, 2.0), riv)
		ci.draw_rect(Rect2(r.position.x + 7.0, r.end.y - 8.0, 2.0, 2.0), riv)


static func build_theme() -> Theme:
	var th := Theme.new()
	th.default_font = FONT_UI
	th.default_font_size = 18
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		th.set_stylebox(state, "Button", empty)
		th.set_stylebox(state, "CheckButton", empty)
	var empty_icon := ImageTexture.new()
	for icon_name: String in ["checked", "unchecked", "checked_disabled", "unchecked_disabled", "checked_mirrored", "unchecked_mirrored"]:
		th.set_icon(icon_name, "CheckButton", empty_icon)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#182c45")
	track.border_color = PLATE_EDGE
	track.set_border_width_all(1)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	th.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = SEAFOAM
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	th.set_stylebox("grabber_area", "HSlider", fill)
	var fill_hi := StyleBoxFlat.new()
	fill_hi.bg_color = BRASS
	fill_hi.content_margin_top = 4
	fill_hi.content_margin_bottom = 4
	th.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	var edit_sb := StyleBoxFlat.new()
	edit_sb.bg_color = Color("#081220")
	edit_sb.border_color = PLATE_EDGE
	edit_sb.set_border_width_all(1)
	edit_sb.set_content_margin_all(14)
	th.set_stylebox("normal", "TextEdit", edit_sb)
	th.set_stylebox("read_only", "TextEdit", edit_sb)
	th.set_color("font_color", "Label", PALE)
	th.set_color("font_color", "Button", PALE)
	th.set_color("font_hover_color", "Button", PALE)
	th.set_color("font_focus_color", "Button", PALE)
	th.set_color("font_pressed_color", "Button", BRASS_LIT)
	th.set_color("font_disabled_color", "Button", Color("#5c7491"))
	th.set_color("font_color", "TextEdit", PALE)
	th.set_color("font_readonly_color", "TextEdit", PALE)
	return th


class PlatePanel extends Control:
	var fill_color: Color = PANEL_BG
	var edge_color: Color = PLATE_EDGE
	var accent_color: Color = SEAFOAM
	var cut_size: float = 10.0
	var show_grid: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 4.0 or r.size.y < 4.0:
			return
		FallprintCraft.draw_chamfer_plate(self, r, fill_color, edge_color, accent_color, cut_size, true)
		if show_grid:
			var grid_col := Color(edge_color, 0.14)
			var gx := 24.0
			while gx < size.x - 16.0:
				draw_line(Vector2(gx, 6.0), Vector2(gx, size.y - 6.0), grid_col, 1.0)
				gx += 28.0
			var gy := 24.0
			while gy < size.y - 16.0:
				draw_line(Vector2(10.0, gy), Vector2(size.x - 10.0, gy), grid_col, 1.0)
				gy += 28.0


class _ButtonPlate extends Control:
	var owner_btn: Control
	var is_switch: bool = false

	func _init(btn: Control, switch_mode: bool = false) -> void:
		owner_btn = btn
		is_switch = switch_mode
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if owner_btn == null:
			return
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 4.0 or r.size.y < 4.0:
			return
		if is_switch:
			var sw := owner_btn as SwitchRow
			var active := sw._hovered or sw.has_focus()
			var fill := PLATE_HOVER if active else PLATE_BG
			var edge := BRASS if sw.has_focus() else (SEAFOAM if sw._hovered else PLATE_EDGE)
			var bar := BRASS if sw.has_focus() else (SEAFOAM if sw.button_pressed else PLATE_EDGE)
			FallprintCraft.draw_chamfer_plate(self, r, fill, edge, bar, 6.0, false)
			return
		var ab := owner_btn as ActionButton
		var focused := ab.has_focus()
		var active := ab._hovered or focused
		var pressed := ab.is_pressed()
		var fill: Color
		var edge: Color
		var bar: Color
		if ab.disabled:
			fill = Color("#0c1524")
			edge = Color("#24364c")
			bar = Color("#2e4560")
		elif ab.is_accent:
			fill = Color("#ffd591") if pressed else (BRASS_LIT if active else BRASS)
			edge = PALE if focused else Color("#ffe6b8")
			bar = INK_TEXT
		else:
			fill = Color("#0a1626") if pressed else (PLATE_HOVER if active else PLATE_BG)
			edge = BRASS if focused else (ab.stripe_color if ab._hovered else PLATE_EDGE)
			bar = BRASS if focused else ab.stripe_color
		FallprintCraft.draw_chamfer_plate(self, r, fill, edge, bar, ab.cut_size, not ab.disabled)


class ActionButton extends Button:
	var is_accent: bool = false
	var stripe_color: Color = SEAFOAM
	var badge_text: String = ""
	var badge_color: Color = MUTED
	var cut_size: float = 7.0
	var _hovered: bool = false
	var _plate: _ButtonPlate

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font", FONT_UI)
		add_theme_font_size_override("font_size", 18)
		_plate = _ButtonPlate.new(self, false)
		add_child(_plate)
		var redraw_all := func() -> void:
			_plate.queue_redraw()
			queue_redraw()
		mouse_entered.connect(func() -> void: _hovered = true; redraw_all.call())
		mouse_exited.connect(func() -> void: _hovered = false; redraw_all.call())
		focus_entered.connect(redraw_all)
		focus_exited.connect(redraw_all)
		button_down.connect(redraw_all)
		button_up.connect(redraw_all)

	func _ready() -> void:
		var pad_left := 26.0 if alignment == HORIZONTAL_ALIGNMENT_LEFT else 14.0
		var pad_right := 16.0
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = pad_left
		sb.content_margin_right = pad_right
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 8.0
		for st: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, sb)
		if is_accent:
			add_theme_color_override("font_color", INK_TEXT)
			add_theme_color_override("font_hover_color", INK_TEXT)
			add_theme_color_override("font_focus_color", INK_TEXT)
			add_theme_color_override("font_pressed_color", INK_TEXT)
		_plate.queue_redraw()

	func _draw() -> void:
		if size.x < 4.0 or size.y < 4.0:
			return
		if has_focus() and not disabled:
			var marker_col := INK_TEXT if is_accent else BRASS_LIT
			draw_string(FONT_UI, Vector2(9.0, size.y * 0.5 + 6.0), "▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, marker_col)
		if not badge_text.is_empty():
			var bcol := Color("#465d78") if disabled else (INK_TEXT if is_accent else badge_color)
			draw_string(FONT_UI, Vector2(0.0, size.y * 0.5 + 5.0), badge_text, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14.0, 14, bcol)


class SwitchRow extends CheckButton:
	var _hovered: bool = false
	var _plate: _ButtonPlate

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_theme_font_override("font", FONT_UI)
		add_theme_font_size_override("font_size", 17)
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 14.0
		sb.content_margin_right = 76.0
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 8.0
		for st: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, sb)
		_plate = _ButtonPlate.new(self, true)
		add_child(_plate)
		var redraw_all := func() -> void:
			_plate.queue_redraw()
			queue_redraw()
		mouse_entered.connect(func() -> void: _hovered = true; redraw_all.call())
		mouse_exited.connect(func() -> void: _hovered = false; redraw_all.call())
		focus_entered.connect(redraw_all)
		focus_exited.connect(redraw_all)
		toggled.connect(func(_v: bool) -> void: redraw_all.call())

	func _draw() -> void:
		var sw := Rect2(size.x - 60.0, (size.y - 22.0) * 0.5, 46.0, 22.0)
		var track_fill := Color("#16383b") if button_pressed else Color("#0b1422")
		var track_edge := SEAFOAM if button_pressed else PLATE_EDGE
		FallprintCraft.draw_chamfer_plate(self, sw, track_fill, track_edge, Color(0, 0, 0, 0), 4.0, false)
		var knob_x := sw.end.x - 20.0 if button_pressed else sw.position.x + 4.0
		var knob := Rect2(knob_x, sw.position.y + 4.0, 16.0, 14.0)
		draw_rect(knob, SEAFOAM if button_pressed else MUTED)


class RouteGauge extends Control:
	var total_rooms: int = 6
	var current_room: int = 0
	var room_fraction: float = 0.0
	var accent: Color = SEAFOAM

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if total_rooms <= 0 or size.x < 20.0:
			return
		var y := size.y * 0.5
		var span := size.x - 18.0
		draw_rect(Rect2(0.0, y - 3.0, span, 6.0), Color("#15253a"))
		var frac := clampf((float(current_room) + clampf(room_fraction, 0.0, 1.0)) / float(total_rooms), 0.0, 1.0)
		draw_rect(Rect2(0.0, y - 3.0, span * frac, 6.0), accent)
		for i in range(1, total_rooms):
			var px := span * float(i) / float(total_rooms)
			var passed := i <= current_room
			draw_rect(Rect2(px - 2.0, y - 5.0, 4.0, 10.0), INK_DEEP)
			draw_rect(Rect2(px - 1.0, y - 4.0, 2.0, 8.0), BRASS if not passed else SEAFOAM)
		# Blue exit diamond at the end
		var dx := span + 8.0
		var pts := PackedVector2Array([
			Vector2(dx, y - 6.0), Vector2(dx + 6.0, y),
			Vector2(dx, y + 6.0), Vector2(dx - 6.0, y),
		])
		draw_colored_polygon(pts, Color("#63baff"))


class DoorBadge extends Control:
	var is_blue_exit: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(30, 34)

	func _draw() -> void:
		var hue := Color("#63baff") if is_blue_exit else Color("#e5ad75")
		var r := Rect2(2, 2, 26, 30)
		draw_rect(r, INK_DEEP)
		draw_rect(r, hue, false, 2.0)
		draw_rect(r.grow(-3), hue.darkened(0.42), false, 1.0)
		draw_rect(Rect2(7, 7, 16, 20), hue.darkened(0.58))
		for j in range(4):
			draw_rect(Rect2(6 + j * 4, 5, 3, 24), hue.darkened(0.45 + j * 0.04))
		draw_rect(Rect2(5, 7, 20, 2), hue.lightened(0.25))
		draw_rect(Rect2(19, 15, 3, 3), PALE)
		if is_blue_exit:
			var pts := PackedVector2Array([Vector2(15, 8), Vector2(18, 11), Vector2(15, 14), Vector2(12, 11)])
			draw_colored_polygon(pts, SEAFOAM)


class DepthRuler extends Control:
	var accent: Color = SEAFOAM

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x := size.x - 10.0
		draw_line(Vector2(x, 18.0), Vector2(x, size.y - 18.0), Color(PLATE_EDGE, 0.55), 1.0)
		var step := 28.0
		var y := 24.0
		var idx := 0
		while y < size.y - 24.0:
			var major := idx % 4 == 0
			var len_x := 10.0 if major else 5.0
			draw_line(Vector2(x - len_x, y), Vector2(x, y), accent if major else Color(MUTED, 0.45), 1.5 if major else 1.0)
			if major:
				draw_string(FONT_UI, Vector2(0.0, y + 4.0), "%02dm" % (idx * 5), HORIZONTAL_ALIGNMENT_RIGHT, x - 14.0, 11, Color(MUTED, 0.72))
			y += step
			idx += 1
