class_name FallprintTouchDeck
extends Control

signal action_down(action: String)

const KEYS := ["move_left","move_right","feather","slam","dash","jump","pause_run"]
const WORDS := ["◀","▶","FEATHER","SLAM","ECHO","JUMP","Ⅱ"]
const ACCENTS := [
	Color("#7ee8cf"), Color("#7ee8cf"), Color("#7ee8cf"),
	Color("#ff8b78"), Color("#c68fff"), Color("#efb562"), Color("#8ca4bf")
]
const RIGHT_CLUSTER := [2, 3, 4, 5]

var fingers: Dictionary = {}
var rects: Array[Rect2] = []
var flash_until: Dictionary = {}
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


func _process(_delta: float) -> void:
	if flash_until.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	var dirty := false
	for k: Variant in flash_until.keys().duplicate():
		if now >= int(flash_until[k]):
			flash_until.erase(k)
			dirty = true
	if dirty or not flash_until.is_empty():
		queue_redraw()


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
	var s := clampf(h / 720.0, 0.85, 1.3)
	var lx := 16.0 + inset_left
	var rx := w - 16.0 - inset_right
	var by := h - 14.0 - inset_bottom
	var ty := inset_top
	var d_w := 136.0 * s
	var d_h := 116.0 * s
	var j_w := 142.0 * s
	var j_h := 122.0 * s
	var f_w := 118.0 * s
	var f_h := 104.0 * s
	var s_w := 122.0 * s
	var s_h := 94.0 * s
	var e_w := 118.0 * s
	var e_h := 94.0 * s
	var gap := 10.0 * s
	rects = [
		Rect2(lx, by - d_h, d_w, d_h),                                              # 0 move_left
		Rect2(lx + d_w, by - d_h, d_w, d_h),                                        # 1 move_right (seamless rocker)
		Rect2(rx - j_w - gap - f_w, by - f_h, f_w, f_h),                            # 2 feather (paired left of Jump)
		Rect2(rx - s_w, by - j_h - gap - s_h, s_w, s_h),                         # 3 slam (above Jump, flush right)
		Rect2(rx - j_w - gap - e_w, by - f_h - gap - e_h, e_w, e_h),                # 4 dash (Echo, upper-left arc)
		Rect2(rx - j_w, by - j_h, j_w, j_h),                                        # 5 jump (primary anchor)
		Rect2(w - inset_right - 74.0, ty + 4.0, 62.0, 40.0),                        # 6 pause_run (top-right header)
	]
	queue_redraw()


func key_rect(index: int) -> Rect2:
	if rects.size() != KEYS.size():
		_layout()
	return rects[index]


func _hit_rect(index: int) -> Rect2:
	var r := key_rect(index)
	var w := maxf(640.0, size.x)
	var h := maxf(360.0, size.y)
	match index:
		0: return Rect2(0.0, r.position.y - 20.0, r.end.x, h - r.position.y + 20.0)
		1: return Rect2(r.position.x, r.position.y - 20.0, r.size.x + 24.0, h - r.position.y + 20.0)
		2: return Rect2(r.position.x - 16.0, r.position.y - 6.0, r.size.x + 22.0, h - r.position.y + 6.0)
		3: return Rect2(r.position.x - 6.0, r.position.y - 16.0, w - r.position.x + 6.0, r.size.y + 22.0)
		4: return r.grow_individual(16.0, 16.0, 6.0, 6.0)
		5: return Rect2(r.position.x - 6.0, r.position.y - 6.0, w - r.position.x + 6.0, h - r.position.y + 6.0)
		6: return Rect2(r.position.x - 14.0, 0.0, w - r.position.x + 14.0, r.end.y + 12.0)
	return r


func _rocker_capture_rect() -> Rect2:
	var combined := key_rect(0).merge(key_rect(1))
	return Rect2(0.0, combined.position.y - 36.0, combined.end.x + 38.0, maxf(360.0, size.y) - combined.position.y + 36.0)


func _pick_hit(local_pos: Vector2) -> int:
	if _hit_rect(6).has_point(local_pos):
		return 6
	if local_pos.x < key_rect(1).end.x + 24.0 and _hit_rect(0).merge(_hit_rect(1)).has_point(local_pos):
		return 0 if local_pos.x < key_rect(1).position.x else 1
	var best_idx := -1
	var best_d2 := INF
	for i: int in RIGHT_CLUSTER:
		if _hit_rect(i).has_point(local_pos):
			var d2: float = key_rect(i).get_center().distance_squared_to(local_pos)
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
	return best_idx


func held(key: String) -> bool:
	return key in fingers.values()


func clear(keep_holds: bool = false) -> void:
	if keep_holds:
		for finger_id: Variant in fingers.keys().duplicate():
			if str(fingers[finger_id]) not in ["move_left", "move_right", "feather"]:
				fingers.erase(finger_id)
	else:
		fingers.clear()
		flash_until.clear()
	queue_redraw()


func _activate_finger(finger: int, idx: int, previous: String) -> void:
	var key: String = KEYS[idx]
	fingers[finger] = key
	if previous != key:
		flash_until[key] = Time.get_ticks_msec() + 140
		action_down.emit(key)


func respond(event: InputEvent) -> bool:
	if not visible or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return false
	var finger: int = event.index
	var previous: String = fingers.get(finger, "")
	var prev_idx: int = KEYS.find(previous)
	fingers.erase(finger)
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		queue_redraw()
		return not previous.is_empty()
	var local_pos: Vector2 = get_global_transform().affine_inverse() * event.position

	if event is InputEventScreenDrag and prev_idx != -1:
		if prev_idx in [0, 1] and _rocker_capture_rect().has_point(local_pos):
			var next_dir_idx: int = 0 if local_pos.x < key_rect(1).position.x else 1
			_activate_finger(finger, next_dir_idx, previous)
			queue_redraw()
			return true
		if prev_idx in RIGHT_CLUSTER:
			for other: int in RIGHT_CLUSTER:
				if other != prev_idx and key_rect(other).grow(-10.0).has_point(local_pos):
					_activate_finger(finger, other, previous)
					queue_redraw()
					return true
			if _hit_rect(prev_idx).grow(28.0).has_point(local_pos):
				fingers[finger] = previous
				queue_redraw()
				return true

	var hit_idx: int = _pick_hit(local_pos)
	if hit_idx >= 0:
		_activate_finger(finger, hit_idx, previous)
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
			var pts := PackedVector2Array([Vector2(cx - 14, my), Vector2(cx + 9, my - 14), Vector2(cx + 9, my + 14)])
			draw_colored_polygon(pts, accent)
		1: # Right chevron
			var my := r.get_center().y
			var pts := PackedVector2Array([Vector2(cx + 14, my), Vector2(cx - 9, my - 14), Vector2(cx - 9, my + 14)])
			draw_colored_polygon(pts, accent)
		2: # Feather wing lines
			draw_line(Vector2(cx - 15, cy + 5), Vector2(cx + 15, cy - 6), accent, 2.2)
			draw_line(Vector2(cx - 11, cy + 11), Vector2(cx + 13, cy + 1), Color(accent, 0.72), 1.6)
		3: # Slam heavy downward chevrons
			draw_polyline(PackedVector2Array([Vector2(cx - 12, cy - 6), Vector2(cx, cy + 5), Vector2(cx + 12, cy - 6)]), accent, 2.5)
			draw_polyline(PackedVector2Array([Vector2(cx - 9, cy + 3), Vector2(cx, cy + 11), Vector2(cx + 9, cy + 3)]), accent, 2.0)
		4: # Echo diamond + phantom trail
			var d := PackedVector2Array([Vector2(cx + 5, cy - 8), Vector2(cx + 13, cy), Vector2(cx + 5, cy + 8), Vector2(cx - 3, cy)])
			draw_colored_polygon(d, accent)
			draw_line(Vector2(cx - 15, cy), Vector2(cx - 6, cy), Color(accent, 0.75), 2.0)
		5: # Jump upward double chevron
			draw_polyline(PackedVector2Array([Vector2(cx - 14, cy + 6), Vector2(cx, cy - 8), Vector2(cx + 14, cy + 6)]), accent, 2.6)
			draw_polyline(PackedVector2Array([Vector2(cx - 10, cy + 14), Vector2(cx, cy + 3), Vector2(cx + 10, cy + 14)]), Color(accent, 0.8), 2.0)
		6: # Pause twin bars
			var my := r.get_center().y
			draw_rect(Rect2(cx - 7, my - 8, 5, 16), accent)
			draw_rect(Rect2(cx + 2, my - 8, 5, 16), accent)


func _draw() -> void:
	if rects.size() != KEYS.size():
		_layout()
	var now: int = Time.get_ticks_msec()
	var font: Font = FallprintCraft.FONT_UI
	for i in range(KEYS.size()):
		var r := rects[i]
		if i == 0:
			r.size.x -= 2.0
		elif i == 1:
			r.position.x += 2.0
			r.size.x -= 2.0
		var key: String = KEYS[i]
		var active := held(key)
		var flashing := now < int(flash_until.get(key, 0))
		var accent: Color = ACCENTS[i]
		if active:
			r.position.y += 2.0
		var fill := Color("#0b1a2ee4").lerp(accent, 0.34 if active else (0.20 if flashing else 0.0))
		var edge := FallprintCraft.PALE if active else (accent if flashing else Color(accent, 0.68))
		var bar := accent if (active or flashing) else Color(accent, 0.5)
		var cut := 6.0 if i == 6 else 11.0
		FallprintCraft.draw_chamfer_plate(self, r, fill, edge, bar if i != 6 else Color(0, 0, 0, 0), cut, false)
		if active or flashing:
			draw_rect(r.grow(1.5), Color(accent, 0.16), false, 2.0)
		_draw_glyph(i, r, FallprintCraft.PALE if active else accent)
		if i >= 2 and i <= 5:
			var label_y := r.end.y - 14.0
			draw_string(font, Vector2(r.position.x, label_y), WORDS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14 if i == 5 else 12, FallprintCraft.PALE if active else accent)
