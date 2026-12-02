class_name FallprintStage
extends Node2D

const INK := Color("#080e24")
const STEEL := Color("#203a68")
const CYAN := Color("#75e4ef")
const AMBER := Color("#ffb357")
const HOT := Color("#ff6272")
const GREEN := Color("#9ded9c")
const VIOLET := Color("#c88cff")
const PALE := Color("#dae8ef")
const SHADE := Color("#071020")
const WAVES := Color("#4e7598")
const PIXEL_FONT = preload("res://art/pixel_font.fnt")
var scroll_x := 0.0
var game: FallprintCampaign
var ghost_enabled: bool = true
var reduced: bool = false
var preview: bool = false
var preview_clock: int = 0


func block(color: Color, x: float, y: float, w: float, h: float) -> void:
	if w > 0.0 and h > 0.0:
		draw_rect(Rect2(roundf(x), roundf(y), ceilf(w), ceilf(h)), color)


func outline(color: Color, r: Rect2) -> void:
	block(color, r.position.x, r.position.y, r.size.x, 1)
	block(color, r.position.x, r.end.y - 1, r.size.x, 1)
	block(color, r.position.x, r.position.y, 1, r.size.y)
	block(color, r.end.x - 1, r.position.y, 1, r.size.y)


func legend(value: String, at: Vector2, color: Color, weight: int = 7) -> void:
	draw_string(PIXEL_FONT, at.round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, weight, color)


func _draw() -> void:
	if game == null or game.spec == null:
		return
	var tone := Color(FloodAtlas.COLORS[game.level/5])
	var vp := get_viewport_rect().size
	var vw := maxf(640.0, vp.x)
	var vh := maxf(360.0, vp.y)
	if game.spec.width <= vw:
		scroll_x = roundf(-(vw - game.spec.width) * 0.5)
	else:
		scroll_x = clampf(roundf(game.courier.position.x - (vw * 0.72 if preview else vw * 0.36)), 0.0, game.spec.width - vw)
	var clock: int = preview_clock if preview else game.clock
	draw_market(tone, clock, vw, vh)
	landmarks(tone, clock, vw)
	draw_set_transform(Vector2(-scroll_x,0))
	if not reduced and game.status == "dead":
		draw_set_transform(Vector2(-scroll_x + (2 if game.age % 2 == 0 else -1),0))
	elif not reduced and _slam_shake():
		draw_set_transform(Vector2(-scroll_x + (1 if clock % 2 == 0 else -1),0))
	if game.section > 0 and not preview:
		paint_entry_door()
	for ring: Dictionary in game.spec.rings:
		paint_ring(ring, clock)
	for deck: Dictionary in game.decks:
		paint_wire(deck)
	if game.room == 2:
		paint_pulley()
	for deck: Dictionary in game.decks:
		paint_deck(deck, tone)
	for wall: Dictionary in game.spec.walls:
		if not game.flags.has("wall_" + str(wall.id)):
			paint_wall(wall)
	for device: Dictionary in game.devices.values():
		paint_device(device, clock)
	paint_hatch(game.floor_by_id(game.spec.exit_floor), false)
	if game.room == 4 and game.floor_by_id("mimic").enabled:
		paint_hatch(game.floor_by_id("mimic"), true)
	paint_water(tone, clock, vw, vh)
	if ghost_enabled and not game.ghost.is_empty():
		paint_ghost()
	for echo: Dictionary in game.echoes:
		var point: Vector2 = echo.point
		paint_body(point, int(echo.gravity), 1, 0, VIOLET, true)
	if not reduced:
		paint_effects()
	if game.status == "dead":
		var point: Vector2 = game.courier.center()
		outline(HOT, Rect2(point - Vector2(9,10), Vector2(18,20)))
		cross(point, HOT)
	else:
		paint_courier(clock)
	draw_set_transform(Vector2.ZERO)


func _slam_shake() -> bool:
	for fx: Dictionary in game.fx:
		if fx.kind == "slam" and game.clock - int(fx.at) < 5:
			return true
	return false


func draw_market(tone: Color, clock: int, vw: float = 640.0, vh: float = 360.0) -> void:
	for y in range(0, int(ceilf(vh)), 30):
		block(INK.lerp(tone, 0.045 + float(y) / 2800.0), 0, y, vw + 8, 30)
	var moon := Vector2(vw * 0.64 - (game.level * 17 + game.section*21)%186 - int(scroll_x*.055), 73)
	for radius: int in [52, 45, 37]:
		block(INK.lerp(tone, 0.22 - float(radius) / 500.0), moon.x-radius, moon.y-radius, radius*2, radius*2)
	for y in range(-28, 29, 2):
		var extent: float = sqrt(maxf(0.0, 30.0 * 30.0 - y * y))
		block(tone.lerp(PALE, 0.33 if y < 13 else 0.23), moon.x - extent, moon.y+y, extent * 2, 2)
	var tower_cols := int(ceilf(vw / 36.0)) + 2
	for n in range(tower_cols):
		var x: int = n * 36 - 16 - int(scroll_x*.11)%36
		var y: int = 123 + (n * 51 + game.level * 21 + game.section*11) % 102
		var width: int = 19 + n * 15 % 30
		block(INK.lerp(tone, 0.24), x, y, width, vh - 125.0)
		block(INK.lerp(tone, 0.34), x+2, y, width-4, 2)
		for column in range(x+5, x+width-3, 8):
			for row in range(y+8, int(vh) - 65, 15):
				if (column * 3 + row * 7 + n * 5) % 13 <= 5:
					block(tone.lerp(AMBER,0.12 if (row + n) % 4 == 0 else 0.0).lerp(INK, 0.56), column, row, 3, 5)
		if n % 3 == 0:
			block(INK.lerp(tone, 0.43), x+width-7, y-15, 2, 15)
	for h: int in [56, 133, 284]:
		block(INK.lerp(tone, 0.20), 0, h, vw + 4, 6)
		block(INK.lerp(tone, 0.43), 0, h, vw + 4, 1)
		for x in range(h % 23, int(vw), 38):
			block(INK.lerp(tone, 0.36), x, h-2, 3, 9)
	for x: int in [4, int(vw * 0.175), int(vw * 0.472), int(vw * 0.727), int(vw) - 14]:
		block(INK.lerp(tone, 0.11), x, 0, 12, vh - 49.0)
		block(INK.lerp(tone, 0.36), x+2, 0, 1, vh - 49.0)
		for h in range(18, int(vh) - 68, 53):
			block(INK.lerp(tone,0.46), x+5, h, 4, 3)
	var rain_count := int(ceilf(vw / 25.0))
	for i in range(rain_count):
		var x: int = (i * 77 + 33 + (0 if reduced else clock / 2)) % int(vw)
		var y: int = 56 + (i * 41 + (0 if reduced else clock * 2)) % int(maxf(120.0, vh - 117.0))
		block(tone.lerp(PALE, 0.20).lerp(INK,0.52), x, y, 1, 2+(i%2))


func link_color(kind: String) -> Color:
	match kind:
		"feather": return CYAN
		"slam", "echo": return VIOLET
		_: return AMBER


func paint_wire(deck: Dictionary) -> void:
	var id: String = game.link_of(deck)
	if id.is_empty() and deck.has("memory"):
		id = "ram%d" % int(deck.memory)
	if not game.devices.has(id):
		return
	var device: Dictionary = game.devices[id]
	var g: int = deck.get("gravity", 1)
	var a := Vector2(float(deck.x) + float(deck.w) / 2.0, float(deck.y) + g * 9.0)
	var b := Vector2(float(device.x) + float(device.w) / 2.0, (float(device.y) + float(device.h)) if g == 1 else float(device.y))
	var link_y: float = maxf(a.y,b.y) + 22.0 if g == 1 else minf(a.y,b.y) - 22.0
	var points := PackedVector2Array([a.round(),Vector2(a.x,link_y).round(),Vector2(b.x,link_y).round(),b.round()])
	var polished: Color = VIOLET if str(deck.get("surface","")) in ["violet","memory"] else AMBER
	draw_polyline(points,SHADE,5)
	draw_polyline(points,polished.darkened(0.53),2)
	for point: Vector2 in points:
		block(polished.darkened(0.28),point.x-1,point.y-1,3,3)
	if device.at >= 0 and str(device.source) == str(deck.id) and game.clock < int(device.due):
		var frac: float = clampf(float(game.clock - int(device.at))/maxf(1.0,float(device.due-device.at)),0.0,1.0)
		var distance: float = absf(a.y-link_y) + absf(a.x-b.x) + absf(link_y-b.y)
		var remain: float = distance * frac
		var point: Vector2 = b
		for i in range(3):
			var length: float = points[i].distance_to(points[i+1])
			if remain <= length and length > 0.0:
				point = points[i].lerp(points[i+1],remain/length).round()
				break
			remain -= length
		diamond(point, link_color(device.kind_sent), 3)


func paint_pulley() -> void:
	var a: Dictionary = game.floor_by_id("pulley")
	var b: Dictionary = game.floor_by_id("lift")
	for deck: Dictionary in [a,b]:
		var x: float = float(deck.x) + float(deck.w)/2.0
		block(AMBER.darkened(0.56), x, 166, 2, float(deck.y)-166)
		diamond(Vector2(x,164),AMBER.darkened(0.26),5)
	block(AMBER.darkened(0.56), float(a.x)+float(a.w)/2, 163, float(b.x)-float(a.x), 2)
	if game.weight_ticks > 0 and game.lever_at < 0:
		var x: float = float(a.x) + 9.0
		block(INK,x,float(a.y)-28,54,6)
		block(AMBER,x+1,float(a.y)-27,52.0*minf(1,float(game.weight_ticks)/72),4)


func paint_deck(deck: Dictionary, tone: Color) -> void:
	var x: float = deck.x
	var y: float = deck.y
	var w: float = deck.w
	var gravity: int = deck.get("gravity",1)
	var surface: String = deck.get("surface","")
	if not deck.enabled:
		for i in range(7):
			block(AMBER.darkened(0.34), x + i*w/7.0, y + gravity * (3 + i%3), 2, 2)
		return
	var edge: Color = WAVES.lerp(tone,0.27).lightened(0.17)
	if not game.link_of(deck).is_empty() or surface in ["pulley","mimic","basin"]:
		edge = AMBER
	if surface in ["violet","memory"]:
		edge = VIOLET
	if surface == "glass":
		edge = CYAN
	if surface in ["ferry","float","lift","elevator","rail"]:
		edge = GREEN
	if deck.id == "out" and game.spec.flood_trigger >= 0.0:
		edge = GREEN
	if surface in ["spring","belt","fuse","echo_run","violet"]:
		edge = {"spring":AMBER,"belt":CYAN,"fuse":Color("#e47866"),"echo_run":VIOLET,"violet":VIOLET}[surface]
	var top: float = y if gravity == 1 else y-16.0
	block(SHADE, x+4, top+3, w, 18)
	block(tone.lerp(INK,0.45), x, top, w, 16)
	block(tone.lerp(INK,0.72), x+2, top+5, w-4, 8)
	block(edge, x, y if gravity == 1 else y-2, w, 2)
	for i in range(5,int(w)-2,8):
		block(edge.darkened(0.25), x+i, top+4, 3, 2)
		block(INK, x+i, top+10, 3, 4)
		if surface == "glass":
			block(CYAN.darkened(0.22),x+i+2,top+7+i%3,3,1)
	if surface == "glass":
		var g: float = y + gravity*5
		draw_polyline(PackedVector2Array([Vector2(x+10,g),Vector2(x+19,g+3*gravity),Vector2(x+w*.59,g+gravity),Vector2(x+w*.66,g+5*gravity)]),CYAN.lightened(0.21),1)
		if int(deck.break_at) >= 0:
			block(HOT, x, y, w, 2)
	if surface in ["rail","elevator"]:
		var p := Vector2(float(deck.base_x) + w/2,float(deck.base)+23)
		var d := Vector2(float(deck.travel)+7,0) if surface=="rail" else Vector2(0,float(deck.travel)+7)
		draw_line(p-d,p+d,Color("#74939a"),3)
		diamond(p-d,PALE,2)
		diamond(p+d,PALE,2)
	if surface in ["belt","spring","echo_run","fuse"]:
		for index in range(5,int(w)-5,11):
			var p := Vector2(x+index,top+8)
			match surface:
				"spring": mark_arrow(p,-1,AMBER)
				"echo_run": diamond(p,VIOLET,2)
				"belt":
					var drift := int(game.clock/4)%5 if not reduced else 0
					var sign_x := signf(float(deck.push))
					p.x += sign_x*drift
					draw_polyline(PackedVector2Array([p+Vector2(-2*sign_x,-3),p+Vector2(sign_x,0),p+Vector2(-2*sign_x,3)]),CYAN,1)
				"fuse": block(AMBER if deck.break_at < 0 else HOT,p.x,p.y,3,4)
	if deck.has("seal"):
		diamond(Vector2(x+w/2,y-12),GREEN if game.flags.has(str(deck.seal)) else CYAN,4)
	if deck.has("memory"):
		var i: int = deck.memory
		for pip in range(3):
			block(VIOLET if pip <= i else INK, x+9+pip*6, y-9, 3, 3)
		if game.memory.size() > i:
			block(GREEN,x+w-10,y-9,4,3)
	if surface == "basin":
		for i in range(0,int(w)-5,9):
			block(CYAN.darkened(0.33), x+i, y-2-i%2, 4, 1)
	if surface == "ferry":
		block(SHADE,x-7,y+2,w+15,5)
		block(GREEN.darkened(0.54),x-5,y+5,w+10,4)
		block(GREEN.darkened(0.64),x+4,y+14,w-7,8)
		block(GREEN.darkened(0.67),x+12,y+22,w-26,5)
		block(GREEN, x-5, y+4, 6, 2)
		block(AMBER, x+w+2, y+4, 3, 2)
		for i in range(0,int(w)-23,17):
			block(GREEN.darkened(.2),x+12+i,y+16,5,2)


func paint_ring(ring: Dictionary, clock: int) -> void:
	var pos := Vector2(float(ring.x) + float(ring.w)/2.0,float(ring.y)+float(ring.h)*.58)
	outline(VIOLET.darkened(0.56),Rect2(pos-Vector2(16,32),Vector2(32,64)))
	outline(VIOLET,Rect2(pos-Vector2(12,26),Vector2(24,52)))
	for i in range(5):
		var y: float = pos.y + float(i * 8 - 20) - float(0 if reduced else clock % 6)
		mark_arrow(Vector2(pos.x,y),-1,VIOLET.lightened(0.22))
	legend("GRAVITY",pos+Vector2(-21,41),VIOLET)


func paint_wall(wall: Dictionary) -> void:
	var box := Rect2(wall.x,wall.y,wall.w,wall.h)
	var id: String = wall.get("link","")
	if game.devices.has(id):
		var device: Dictionary = game.devices[id]
		var destination := Vector2(float(device.x)+float(device.w)*0.5, float(device.y))
		draw_polyline(PackedVector2Array([box.get_center(),Vector2(box.get_center().x,destination.y),destination]),AMBER.darkened(.48),2)
	draw_rect(box,STEEL)
	outline(AMBER,box)
	for i in range(int(box.position.y)+5,int(box.end.y)-3,7):
		block(AMBER.darkened(0.28),box.position.x+3,i,5,2)


func paint_device(device: Dictionary, clock: int) -> void:
	var key: String = game.device_phase(device)
	var basic := Rect2(device.x,device.y,device.w,device.h)
	if device.kind == "gate":
		if key == "active":
			block(GREEN, basic.position.x, basic.position.y, basic.size.x, 5)
		else:
			draw_rect(basic,STEEL)
			var gate_col := VIOLET if device.get("echo_only",false) else AMBER
			outline(gate_col,basic)
			for y in range(int(basic.position.y)+6,int(basic.end.y),9):
				block(gate_col.darkened(0.45), basic.position.x+2,y,basic.size.x-4,2)
			if device.get("echo_only", false):
				diamond(basic.get_center(), VIOLET.lightened(0.2), 4)
				diamond(basic.get_center(), INK, 2)
		return
	var orientation: int = device.get("orientation",1)
	var mouth_y: float = basic.end.y-4 if orientation > 0 else basic.position.y
	if device.kind == "shutter":
		mouth_y = basic.position.y-5
		# Draw subtle sweep track brackets so shutter reach is always readable.
		block(Color(AMBER, 0.22), basic.position.x, basic.position.y, 1, basic.size.y)
		block(Color(AMBER, 0.22), basic.end.x - 1, basic.position.y, 1, basic.size.y)
		block(Color(AMBER, 0.12), basic.position.x, basic.position.y, basic.size.x, 1)
	else:
		var tell_col := VIOLET if device.kind == "polarity" else AMBER
		block(Color(tell_col, 0.14), basic.position.x, basic.position.y, 1, basic.size.y)
		block(Color(tell_col, 0.14), basic.end.x - 1, basic.position.y, 1, basic.size.y)
		block(Color(tell_col, 0.16), basic.position.x, basic.position.y if orientation > 0 else basic.end.y - 1, basic.size.x, 1)
		if device.kind == "polarity" and key != "active":
			for i in range(4):
				var ay := basic.position.y + 18 + i * maxf(14.0, (basic.size.y - 28.0) / 4.0)
				mark_arrow(Vector2(basic.get_center().x, ay), -1 * orientation, Color(VIOLET, 0.38))
	block(SHADE,basic.position.x-1,mouth_y,basic.size.x+2,5)
	for i in range(2,int(basic.size.x)-2,6):
		block(AMBER.darkened(.36) if device.kind != "polarity" else VIOLET.darkened(.33), basic.position.x+i,mouth_y+1,3,2)
	if key == "armed":
		var arm: float = game.device_arm_fraction(device)
		var pulse_col := HOT if arm > 0.65 and ((clock / 2) % 2 == 0) else AMBER
		draw_rect(basic, Color(pulse_col, 0.08 + arm * 0.10))
		outline(pulse_col, basic)
		var bar_w: float = maxf(2.0, (basic.size.x - 4.0) * arm)
		block(pulse_col, basic.position.x + 2, mouth_y + 1, bar_w, 3)
		for x in range(int(basic.position.x)+3,int(basic.end.x)-2,7):
			block(AMBER.lightened(0.15),x,basic.position.y+3,3,1)
	elif key == "active":
		var area: Rect2 = game.active_box(device)
		if device.kind == "polarity" and device.kind_sent == "slam":
			draw_rect(area,Color(GREEN, 0.14))
			outline(GREEN,area)
			for i in range(11):
				var shift: int = 0 if reduced else 2*clock
				var pos := Vector2(area.position.x + 8 + i*23 % maxi(1,int(area.size.x)-14),
					area.position.y + posmod(i*17 - shift*orientation, maxi(1,int(area.size.y)-4)))
				mark_arrow(pos,-1*orientation,GREEN if i%3 else VIOLET)
		else:
			draw_rect(area,HOT.darkened(0.18))
			outline(HOT,area)
			for x in range(int(area.position.x)+2,int(area.end.x)-2,5):
				block(AMBER if x%3 else HOT.lightened(.34),x,area.position.y+4,2,maxf(2,area.size.y-8))
			if not reduced:
				for i in range(7):
					block(HOT,area.position.x+(i*23+clock)%maxi(1,int(area.size.x)), area.position.y - (i*13+clock)%16,1,2)


func paint_entry_door() -> void:
	var x := game.spec.spawn.x - 14.0
	var y := game.spec.spawn.y - 32.0
	var brass := Color("#e5ad75")
	outline(brass.darkened(.4),Rect2(x,y,28,32))
	block(INK,x+2,y+2,24,28)
	var leaf := 4 if reduced else int(lerpf(4,22,clampf((game.clock-5)/18.0,0,1)))
	block(brass.darkened(.64),x+3,y+3,leaf,26)
	for j in range(2,leaf,5):
		block(brass.darkened(.42),x+3+j,y+3,1,26)
	block(brass,x+leaf,y+16,2,2)


func paint_hatch(deck: Dictionary, mimic: bool) -> void:
	if deck.is_empty() or not deck.enabled:
		return
	var g: int = deck.get("gravity",1)
	var x: float = float(deck.x) + float(deck.w) * .56 - 14
	if not mimic and deck.id != "ferry":
		x = game.spec.exit_x - 11.0
	var y: float = float(deck.y) - 32.0 if g==1 else float(deck.y)
	var r := Rect2(x,y,29,32)
	var final_door := game.section == FloodAtlas.room_count(game.level)-1
	var hue: Color = Color("#63baff") if final_door else Color("#e5ad75")
	var locked := not mimic and not game.missing_requirement().is_empty() and not preview
	draw_rect(r,INK)
	outline(hue,r)
	outline(hue.darkened(.43),r.grow(-3))
	block(hue.darkened(0.58),x+7,y+7,15,20)
	if not mimic:
		for j in range(4):
			block(hue.darkened(.5+j*.035),x+5+j*5,y+4,4,25)
		block(hue.lightened(.28),x+4,y+5,21,2)
		block(hue.darkened(.16),x+4,y+21,21,2)
		block(PALE,x+18,y+15,3,3)
		if final_door:
			diamond(Vector2(x+14,y+10),CYAN,3)
		if locked:
			# Crisp brass/amber lock bar across the door leaf instead of colliding with header text.
			block(INK, x+5, y+13, 19, 6)
			block(AMBER, x+6, y+14, 17, 4)
			block(INK, x+13, y+15, 3, 2)
	else:
		block(hue, x+11,y+11,8,2)
	if mimic:
		draw_polyline(PackedVector2Array([Vector2(x+26,y+30),Vector2(x+27,y+41),Vector2(x+46,y+41)]),AMBER,2)
	else:
		var seals := game.seal_status() if not preview else Vector2i.ZERO
		if seals.y > 0 and g == 1:
			for s_idx in range(seals.y):
				var sx := x + 9.0 + float(s_idx) * 11.0
				var sy := y - 5.0
				var pip_col := GREEN if s_idx < seals.x else (HOT if game.flags.has("broken_seal") else CYAN)
				diamond(Vector2(sx, sy), pip_col, 3)
			legend("FINISH" if final_door else "SAVE", Vector2(x-1, y-12), hue)
		else:
			legend("FINISH" if final_door else "SAVE", Vector2(x-1, y-4 if g==1 else y+44), hue)


func paint_water(tone: Color, clock: int, vw: float = 640.0, vh: float = 360.0) -> void:
	var height: float = game.water
	block(INK.lerp(tone, .34), scroll_x - 8, height, vw + 16, maxf(0.0, vh - height + 8))
	block(AMBER if game.flood_at >= 0 and (clock / 10) % 2 == 0 else CYAN.darkened(.37), scroll_x - 8, height, vw + 16, 1)
	var moon_x := vw * 0.64 - (game.level * 17 + game.section*21)%186 - int(scroll_x*.055) + scroll_x
	for r in range(4):
		var rw := 28 - r * 5
		var shift := 0 if reduced else int(sin(clock * 0.08 + r) * 3.0)
		block(Color(tone.lerp(PALE, 0.35), 0.22 - r * 0.04), moon_x - rw + shift, height + 3 + r * 4, rw * 2, 1)
	var sparkle_count := int(ceilf(vw / 22.0))
	for i in range(sparkle_count):
		var x: int = int(scroll_x) + posmod(i*43 + clock/2, int(vw))
		block(tone.lerp(CYAN,0.64 if i%4==0 else .23), x, height+2+(i*9)%20, 4+i%13, 1)
	if game.float_at >= 0:
		var x: float = 181.0 + (game.clock - game.float_at)*4.8
		if x < scroll_x + vw:
			for i in range(18):
				var y: float = height - maxf(0.0,12.0 - absf(float(i)-9.0)*1.3)
				block(CYAN,x + i - 9,y,2,2)


func mark_arrow(p: Vector2, vertical: int, color: Color) -> void:
	for i in range(4):
		block(color,p.x-i,p.y+i*vertical*-1,1,1)
		block(color,p.x+i,p.y+i*vertical*-1,1,1)


func diamond(p: Vector2,color: Color, size: int) -> void:
	for i in range(-size,size+1):
		var w: int = size-absi(i)
		block(color,p.x-w,p.y+i,2*w+1,1)


func cross(point: Vector2, color: Color) -> void:
	for i in range(-4,5):
		block(color,point.x+i,point.y+i,1,1)
		block(color,point.x-i,point.y+i,1,1)


func paint_ghost() -> void:
	for p: Vector2 in game.ghost:
		block(Color(VIOLET,0.65),p.x-1,p.y-1,2,2)
	cross(game.ghost_fault - Vector2(0,6),VIOLET)


func paint_effects() -> void:
	for fx: Dictionary in game.fx:
		var life: int = game.clock - int(fx.at)
		var p: Vector2 = fx.point
		var color: Color = CYAN if fx.kind in ["jump","feather"] else VIOLET if fx.kind in ["slam","echo","dash"] else AMBER
		for i in range(7 if fx.kind=="slam" else 4):
			var x: float = p.x + float(i-2)*(3.0 + life*.34)
			var y: float = p.y - float(i%3)*4 - life*.40
			block(Color(color,maxf(.13,1-life/22.0)),x,y,2 if i%3 else 3,1+i%2)


func paint_courier(clock: int) -> void:
	var p: FallprintCourier = game.courier
	var stride: int = 0
	if not p.ground_id.is_empty() and absf(p.velocity.x) > 20.0:
		stride = 2 if (clock/5)%2 == 0 else -2
	elif p.ground_id.is_empty():
		stride = 1
	if p.dash_ticks > 0 and not reduced:
		for i in range(1,4):
			block(Color(CYAN, (4-i)*0.14),p.position.x-p.direction*(4+i*5)-4,p.center().y-4,8,7)
	if p.slam_used and not reduced:
		for i in range(3):
			block(PALE,p.position.x+i*3-3,p.position.y-p.gravity_sign*(25-i*2),1,5)
	if p.feathering:
		block(CYAN.lightened(.22),p.position.x-8,p.position.y-p.gravity_sign,16,1)
		block(Color(CYAN, 0.35), p.position.x-6, p.position.y-p.gravity_sign*3, 12, 1)
	if not reduced and (p.wall_spark > 0 or (p.ground_id.is_empty() and p.wall_side != 0)):
		var wx := p.position.x + p.wall_side * 5.0
		var wy := p.center().y
		block(AMBER, wx, wy - 4, 2, 2)
		block(PALE, wx - p.wall_side, wy + 2, 1, 2)
	var squat := 1 if (not reduced and p.land_squash > 0) else 0
	paint_body(p.position + Vector2(0, squat * p.gravity_sign), p.gravity_sign, p.direction, stride, CYAN, false, squat)
	if p.dash_ready and p.ground_id.is_empty():
		var offset: float = 0.0 if reduced else sin(clock*.15)*4.0
		diamond(p.center()+Vector2(offset-11,-11*p.gravity_sign),VIOLET,1)


func paint_body(p: Vector2, gravity: int, direction: int, stride: int, color: Color, echo: bool, squat: int = 0) -> void:
	var x: float = roundf(p.x)
	var y: float = roundf(p.y)
	var painter := func(tint: Color, dx: int, dy: int, w: int, h: int) -> void:
		block(Color(tint,0.5 if echo else 1.0), x + dx, y+dy if gravity==1 else y-dy-h,w,h)
	painter.call(SHADE,-7,-17+squat,14,14-squat)
	painter.call(color,-5,-20+squat,10,2)
	painter.call(color.lightened(0.21),-6,-18+squat,12,3)
	painter.call(color,-7,-15+squat,14,4)
	painter.call(INK,1 if direction==1 else -6,-15+squat,5,3)
	painter.call(PALE,3 if direction==1 else -4,-15+squat,2,1)
	painter.call(color.darkened(0.21),-5-squat,-11+squat,10+squat*2,7-squat)
	painter.call(color.lightened(0.20),-4,-10+squat,2,4)
	painter.call(AMBER,-9 if direction==1 else 5,-10+squat,4,2)
	painter.call(color.darkened(.25),-4-stride-squat,-4,3+squat,4)
	painter.call(color.lightened(.13),1+stride,-4,3+squat,4)

func landmarks(tone: Color, clock: int, vw: float = 640.0) -> void:
	var biome := game.level/5
	var dark := INK.lerp(tone,.24)
	var line := INK.lerp(tone,.50)
	var glow := tone.lerp(AMBER,.36).darkened(.24)
	var offset := int(scroll_x*.28) + game.section*41
	var cols := int(ceilf(vw / 146.0)) + 2
	for i in range(-1, cols):
		var x := float(i*146-posmod(offset,146))
		var y := float(130+posmod(i*47+game.level*9,53))
		match biome:
			0,5: # Evaporation tanks / rain turbines.
				block(dark,x-18,y+4,55,89)
				block(line,x-21,y,61,5)
				for j in range(4):
					block(line,x-17,y+18+j*17,53,2)
				if biome == 5:
					for j in range(4):
						var a := TAU*j/4.0 + (0.0 if reduced else clock*.009)
						draw_line(Vector2(x+9,y+42),Vector2(x+9,y+42)+Vector2.from_angle(a)*23,glow,4)
			1,3: # Orchard trellises / glasshouse roofs.
				draw_polyline(PackedVector2Array([Vector2(x-38,y+18),Vector2(x+8,y-24),Vector2(x+55,y+18)]),line,3)
				for j in range(4):
					block(dark,x-26+j*20,y+18,3,90)
					if biome == 1:
						for k in range(3):
							diamond(Vector2(x-25+j*20+(k%2)*5,y+26+k*15),line,5)
					else:
						draw_line(Vector2(x-26+j*20,y+20),Vector2(x-10+j*20,y+63),line,1)
			2,6: # Viaduct arches / magnet cranes.
				block(dark,x,y,10,122)
				draw_line(Vector2(x-3,y+4),Vector2(x+81,y-21),line,5)
				draw_line(Vector2(x+3,y+39),Vector2(x+57,y-14),dark,5)
				block(line,x+71,y-17,2,49)
				if biome == 6:
					draw_polyline(PackedVector2Array([Vector2(x+64,y+30),Vector2(x+64,y+39),Vector2(x+80,y+39),Vector2(x+80,y+30)]),glow,3)
			4,8: # Kilns / reservoir piers.
				block(dark,x-21,y-10,42,116)
				block(line,x-25,y-12,50,4)
				for j in range(4):
					block(glow if biome == 4 else line,x-13+j*8,y+11,3,14)
				if biome == 8:
					draw_line(Vector2(x,y-8),Vector2(x+146,y+18),line,2)
			7,9: # Lantern strings / coastal beacons.
				block(dark,x,y-28,6,125)
				draw_line(Vector2(x,y-25),Vector2(x+145,y-5),line,2)
				for j in range(3):
					var h := y-19+j*7
					block(line,x+27+j*42,h,1,8)
					diamond(Vector2(x+27+j*42,h+10),glow,3 if biome==7 else 2)
				if biome == 9:
					block(line,x-5,y-39,17,11)
					block(glow,x-2,y-37,11,5)

