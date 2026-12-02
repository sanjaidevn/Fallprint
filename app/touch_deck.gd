class_name FallprintTouchDeck
extends Control

signal action_down(action: String)

const KEYS := ["move_left","move_right","feather","slam","dash","jump","pause_run"]
const WORDS := ["◀","▶","FEATHER","SLAM","ECHO","JUMP","Ⅱ"]
const ACCENTS := [
	Color("#7ee8cf"), Color("#7ee8cf"), Color("#7ee8cf"),
	Color("#ff8b78"), Color("#c68fff"), Color("#efb562"), Color("#8ca4bf")
]

var fingers: Dictionary = {}
var rects: Array[Rect2] = []
var inset_left: float = 0.0
var inset_right: float = 0.0
var inset_top: float = 0.0
var inset_bottom: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _compute_insets() -> void:
	inset_left = 0.0
	inset_right = 0.0
	inset_top = 0.0
	inset_bottom = 0.0
	if DisplayServer.get_name() == "headless":
		return
	var win := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("android") and win.x > 0.0 and win.y > 0.0 and size.x > 0.0 and size.y > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.size.x > 0.0 and safe.size.y > 0.0:
			var to_ui := size / win
			inset_left = clampf(safe.position.x * to_ui.x, 0.0, 96.0)
			inset_right = clampf((win.x - safe.end.x) * to_ui.x, 0.0, 96.0)
			inset_top = clampf(safe.position.y * to_ui.y, 0.0, 48.0)
			inset_bottom = clampf((win.y - safe.end.y) * to_ui.y, 0.0, 48.0)


func _layout() -> void:
	_compute_insets()
	var w := maxf(640.0, size.x)
	var h := maxf(360.0, size.y)
	var lx := 22.0 + inset_left
	var rx := w - 22.0 - inset_right
	var by := h - 20.0 - inset_bottom
	var ty := inset_top
	rects = [
		Rect2(lx, by - 104.0, 122.0, 104.0),            # 0 move_left
		Rect2(lx + 122.0, by - 104.0, 122.0, 104.0),    # 1 move_right (seamless rocker)
		Rect2(rx - 250.0, by - 88.0, 110.0, 88.0),      # 2 feather
		Rect2(rx - 258.0, by - 186.0, 110.0, 84.0),     # 3 slam
		Rect2(rx - 134.0, by - 204.0, 110.0, 84.0),     # 4 dash (Echo)
		Rect2(rx - 126.0, by - 106.0, 126.0, 106.0),    # 5 jump
		Rect2(w - inset_right - 74.0, ty + 4.0, 60.0, 40.0), # 6 pause_run (inside top header)
	]
	queue_redraw()


func key_rect(index: int) -> Rect2:
	if rects.size() != KEYS.size():
		_layout()
	return rects[index]


func _rocker_capture_rect() -> Rect2:
	var combined := key_rect(0).merge(key_rect(1))
	return combined.grow_individual(28.0, 36.0, 34.0, 24.0)


func held(key: String) -> bool:
	return key in fingers.values()


func clear(keep_holds: bool = false) -> void:
	if keep_holds:
		for finger_id: Variant in fingers.keys().duplicate():
			if str(fingers[finger_id]) not in ["move_left", "move_right", "feather"]:
				fingers.erase(finger_id)
	else:
		fingers.clear()
	queue_redraw()


func respond(event: InputEvent) -> bool:
	if not visible or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return false
	var finger: int = event.index
	var previous: String = fingers.get(finger, "")
	fingers.erase(finger)
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		queue_redraw()
		return not previous.is_empty()
	var local_pos: Vector2 = get_global_transform().affine_inverse() * event.position
	# Keep left/right thumb slide fluid even with slight vertical drift outside the rocker box.
	if event is InputEventScreenDrag and previous in ["move_left", "move_right"]:
		if _rocker_capture_rect().has_point(local_pos):
			var split_x: float = key_rect(1).position.x
			var next_dir: String = "move_left" if local_pos.x < split_x else "move_right"
			fingers[finger] = next_dir
			if previous != next_dir:
				action_down.emit(next_dir)
			queue_redraw()
			return true
	for i in range(KEYS.size()):
		if key_rect(i).has_point(local_pos):
			var key: String = KEYS[i]
			fingers[finger] = key
			if previous != key:
				action_down.emit(key)
			queue_redraw()
			return true
	queue_redraw()
	return not previous.is_empty()


func _draw_glyph(i: int, r: Rect2, accent: Color) -> void:
	var cx := r.get_center().x
	var cy := r.position.y + r.size.y * 0.36
	match i:
		0: # Left chevron
			var my := r.get_center().y
			var pts := PackedVector2Array([Vector2(cx - 12, my), Vector2(cx + 8, my - 13), Vector2(cx + 8, my + 13)])
			draw_colored_polygon(pts, accent)
		1: # Right chevron
			var my := r.get_center().y
			var pts := PackedVector2Array([Vector2(cx + 12, my), Vector2(cx - 8, my - 13), Vector2(cx - 8, my + 13)])
			draw_colored_polygon(pts, accent)
		2: # Feather wing lines
			draw_line(Vector2(cx - 14, cy + 5), Vector2(cx + 14, cy - 5), accent, 2.0)
			draw_line(Vector2(cx - 10, cy + 10), Vector2(cx + 12, cy + 1), Color(accent, 0.7), 1.5)
		3: # Slam heavy downward chevrons
			draw_polyline(PackedVector2Array([Vector2(cx - 11, cy - 6), Vector2(cx, cy + 4), Vector2(cx + 11, cy - 6)]), accent, 2.5)
			draw_polyline(PackedVector2Array([Vector2(cx - 8, cy + 2), Vector2(cx, cy + 10), Vector2(cx + 8, cy + 2)]), accent, 2.0)
		4: # Echo diamond + phantom trail
			var d := PackedVector2Array([Vector2(cx + 4, cy - 8), Vector2(cx + 12, cy), Vector2(cx + 4, cy + 8), Vector2(cx - 4, cy)])
			draw_colored_polygon(d, accent)
			draw_line(Vector2(cx - 15, cy), Vector2(cx - 6, cy), Color(accent, 0.75), 2.0)
		5: # Jump upward double chevron
			draw_polyline(PackedVector2Array([Vector2(cx - 13, cy + 5), Vector2(cx, cy - 7), Vector2(cx + 13, cy + 5)]), accent, 2.5)
			draw_polyline(PackedVector2Array([Vector2(cx - 9, cy + 13), Vector2(cx, cy + 3), Vector2(cx + 9, cy + 13)]), Color(accent, 0.75), 2.0)
		6: # Pause twin bars
			var my := r.get_center().y
			draw_rect(Rect2(cx - 7, my - 8, 5, 16), accent)
			draw_rect(Rect2(cx + 2, my - 8, 5, 16), accent)


func _draw() -> void:
	if rects.size() != KEYS.size():
		_layout()
	var font: Font = FallprintCraft.FONT_UI
	for i in range(KEYS.size()):
		var r := rects[i]
		if i == 0:
			r.size.x -= 2.0
		elif i == 1:
			r.position.x += 2.0
			r.size.x -= 2.0
		var active := held(KEYS[i])
		var accent: Color = ACCENTS[i]
		var fill := Color(accent, 0.28) if active else Color("#091524de")
		var edge := accent if active else Color(accent, 0.62)
		var bar := accent if active else Color(accent, 0.45)
		var cut := 6.0 if i == 6 else 10.0
		FallprintCraft.draw_chamfer_plate(self, r, fill, edge, bar if i != 6 else Color(0, 0, 0, 0), cut, false)
		_draw_glyph(i, r, FallprintCraft.PALE if active else accent)
		if i >= 2 and i <= 5:
			var label_y := r.end.y - 14.0
			draw_string(font, Vector2(r.position.x, label_y), WORDS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if i == 5 else 12, FallprintCraft.PALE if active else accent)
