class_name FallprintCampaign
extends Node

signal cue(kind: String)
signal won_pocket
signal retry_started

const POCKETS: Array[FallprintPocket] = [
	preload("res://pockets/01.tres"), preload("res://pockets/02.tres"), preload("res://pockets/03.tres"),
	preload("res://pockets/04.tres"), preload("res://pockets/05.tres"), preload("res://pockets/06.tres"),
	preload("res://pockets/07.tres"), preload("res://pockets/08.tres"), preload("res://pockets/09.tres"),
	preload("res://pockets/10.tres"),
]
const DELAYS: Dictionary = {"normal": 42, "feather": 72, "slam": 24, "echo": 42}
const DEFEAT_TICKS: int = 8

var courier: FallprintCourier
var spec: FallprintPocket
var level: int = 0
var section: int = 0
var room: int = 0
var clock: int = 0
var age: int = 0
var total_ticks: int = 0
var attempt: int = 1
var level_falls := 0
var deaths: int = 0
var status: String = "live"
var fault: String = ""
var message: String = ""
var message_age: int = 0
var serial: int = 0
var full_route: bool = false
var practice: bool = false
var assisted: bool = false
var decks: Array[Dictionary] = []
var devices: Dictionary = {}
var flags: Dictionary = {}
var echoes: Array[Dictionary] = []
var trace: PackedVector2Array = []
var ghost: PackedVector2Array = []
var ghost_fault: Vector2
var fx: Array[Dictionary] = []
var memory: Array[int] = []
var weight_ticks: int = 0
var float_at: int = -1
var lever_at: int = -1
var mimic_at: int = -1
var flood_at: int = -1
var water: float = 324.0
var draft_carry: int = 0
var _last_support: String = ""


func _init() -> void:
	courier = FallprintCourier.new()
	courier.name = "Courier"
	add_child(courier)


func begin(index: int, marathon: bool = false, replay: bool = false, assist_enabled: bool = false) -> void:
	full_route = marathon
	practice = replay
	assisted = assist_enabled
	total_ticks = 0
	deaths = 0
	start_level(index)


func start_level(index: int, checkpoint: int = 0) -> void:
	level_falls = 0
	level = clampi(index,0,FloodAtlas.NAMES.size()-1)
	open_section(checkpoint)


func open_section(index: int) -> void:
	section = clampi(index,0,FloodAtlas.room_count(level)-1)
	room = FloodAtlas.classic(level,section)
	spec = FloodAtlas.build(level,section,POCKETS)
	attempt = 1
	fault = ""
	ghost.clear()
	_restore()


func open_pocket(index: int) -> void:
	room = clampi(index, 0, POCKETS.size() - 1)
	spec = POCKETS[room]
	attempt = 1
	fault = ""
	ghost.clear()
	_restore()


func _restore() -> void:
	serial += 1
	clock = 0
	age = 0
	status = "live"
	decks = spec.platforms.duplicate(true)
	for deck: Dictionary in decks:
		deck["base"] = deck.y
		deck["base_x"] = deck.x
		deck["enabled"] = true
		deck["break_at"] = -1
	devices = {}
	for config: Dictionary in spec.machines:
		var device: Dictionary = config.duplicate(true)
		device["at"] = -1
		device["due"] = -1
		device["end"] = -1
		device["kind_sent"] = ""
		device["source"] = ""
		devices[device.id] = device
	echoes.clear()
	fx.clear()
	flags.clear()
	trace = PackedVector2Array([spec.spawn])
	memory.clear()
	weight_ticks = 0
	float_at = -1
	lever_at = -1
	mimic_at = -1
	flood_at = -1
	water = spec.water_line
	draft_carry = 0
	_last_support = "start"
	message = ""
	message_age = 0
	courier.reset_at(spec.spawn)


func retry(manual: bool) -> void:
	if status == "won":
		return
	if status == "dead":
		if trace.size() > 1:
			ghost = trace.duplicate()
			ghost_fault = courier.position
	if manual and status != "dead":
		deaths += 1
		level_falls += 1
	if full_route:
		start_level(0)
	else:
		attempt += 1
		if manual and status != "dead":
			fault = ""
		_restore()
	retry_started.emit()
	cue.emit("retry")


func floor_by_id(id: String) -> Dictionary:
	for deck: Dictionary in decks:
		if deck.id == id:
			return deck
	return {}


func link_of(deck: Dictionary) -> String:
	return str(deck.get("rewire", deck.get("link", ""))) if flags.has("rewire") else str(deck.get("link", ""))


func device_phase(device: Dictionary) -> String:
	var due: int = device.due
	var finish: int = device.end
	if device.has("period"):
		var phase: int = posmod(clock - int(device.offset), int(device.period))
		if clock < int(device.offset) - 16:
			return "idle"
		if phase < int(device.active):
			return "active"
		if phase >= int(device.period) - 16:
			return "armed"
		return "idle"
	if due < 0 or clock >= finish + 10:
		return "idle"
	if clock < due - 16:
		return "travel"
	if clock < due:
		return "armed"
	if clock < finish:
		return "active"
	return "cool"


func device_arm_fraction(device: Dictionary) -> float:
	if device_phase(device) != "armed":
		return 0.0
	if device.has("period"):
		var period: int = int(device.period)
		var phase: int = posmod(clock - int(device.offset), period)
		return clampf(float(phase - (period - 16)) / 16.0, 0.0, 1.0)
	return clampf(float(16 - (int(device.due) - clock)) / 16.0, 0.0, 1.0)


func seal_status() -> Vector2i:
	var total: int = 0
	var done: int = 0
	for deck: Dictionary in decks:
		if deck.has("seal"):
			total += 1
			if flags.has(str(deck.seal)):
				done += 1
	return Vector2i(done, total)


func active_box(device: Dictionary) -> Rect2:
	var box := Rect2(float(device.x), float(device.y), float(device.w), float(device.h))
	if device.kind == "shutter":
		var fraction: float = clampf(float(clock - int(device.due)) / maxf(1.0, float(device.active) - 1.0), 0.0, 1.0)
		var width: float = minf(19.0, box.size.x)
		box.position.x += (box.size.x - width) * (1.0 - fraction)
		box.size.x = width
	return box


func _fire(id: String, kind: String, source: String, requested: int = -1) -> bool:
	if not devices.has(id):
		return false
	var device: Dictionary = devices[id]
	if device_phase(device) != "idle" or device.has("period"):
		return false
	if device.get("echo_only", false) and kind != "echo":
		_note("The gate listens for an Echo. Dash directly above its plate.")
		return false
	var due: int = requested if requested >= 0 else clock + int(DELAYS[kind])
	var duration: int = device.active
	if device.kind == "polarity" and kind != "slam":
		duration = device.get("lethal", 29)
	device["at"] = clock
	device["due"] = due
	device["end"] = due + duration
	device["kind_sent"] = kind
	device["source"] = source
	return true


func _note(line: String) -> void:
	message = line
	message_age = 180


func _effect(at: Vector2, kind: String) -> void:
	fx.append({"point":at,"kind":kind,"at":clock})


func _impact(deck: Dictionary, kind: String) -> void:
	if deck.is_empty():
		return
	var surface: String = deck.get("surface", "")
	var link: String = link_of(deck)
	if surface == "fuse" and kind != "echo" and int(deck.break_at) < 0:
		deck.break_at = clock + int(deck.life)
		cue.emit("crack")
	if surface == "glass" and kind != "echo":
		if kind == "feather":
			flags["feather"] = true
			if deck.has("seal"):
				flags[deck.seal] = true
			_note("Feather landing · glass intact")
		elif int(deck.break_at) < 0:
			deck["break_at"] = clock + 10
			if deck.has("seal"):
				flags["broken_seal"] = true
			_note("Seal shattered · Retry from wooden door (R / Pause)." if deck.has("seal") else "Glass cracking · Feather landings keep it intact")
			cue.emit("crack")
	if surface == "mimic" and kind != "echo" and mimic_at < 0:
		mimic_at = clock + 11
		flags["mimic"] = true
		_note("Mimic hatch · the amber wire opens the floor. Take the lower route.")
		cue.emit("crack")
	if surface == "basin" and kind == "slam":
		float_at = clock
		flags["wave"] = true
		_note("Flood resonance · follow the rising crates")
		cue.emit("wave")
	if deck.has("memory"):
		var expected: int = deck.memory
		if expected == memory.size():
			memory.append(clock)
			_note("Memory charge %d / 3" % memory.size())
			if memory.size() == 3:
				var base_tick: int = clock + 25
				for i in range(3):
					_fire("ram%d" % i, "normal", "m%d" % (i + 1), base_tick + memory[i] - memory[0])
				flags["memory"] = true
				_note("Cadence copied · 3 pistons will replay your landings")
		elif expected > memory.size():
			_note("Memory needs plates I, II, III in order.")
	if not link.is_empty() and _fire(link, kind, deck.id):
		if kind == "echo" and devices[link].kind == "gate":
			flags["echo_gate"] = true
		var activity: String = {"normal":"Normal", "feather":"Feather", "slam":"Slam", "echo":"Echo"}[kind]
		var result: String = "safe updraft" if devices[link].kind == "polarity" and kind == "slam" else str(devices[link].label).to_lower()
		_note("%s signal · %s" % [activity, result])
	cue.emit(kind)
	_effect(courier.position, kind)


func _current_walls() -> Array[Dictionary]:
	var walls: Array[Dictionary] = []
	for wall: Dictionary in spec.walls:
		if not flags.has("wall_" + str(wall.id)):
			walls.append(wall)
	for device: Dictionary in devices.values():
		if device.kind == "gate" and device_phase(device) != "active":
			walls.append(device)
	return walls


func _motion_decks() -> void:
	if _last_support == "pulley" and absf(courier.velocity.x) < 8.0:
		weight_ticks += 1
		if weight_ticks >= 72 and lever_at < 0:
			lever_at = clock
			flags["counterweight"] = true
			_note("Counterweight released · crossing bridge rising")
			cue.emit("wave")
	elif lever_at < 0:
		weight_ticks = 0
	for deck: Dictionary in decks:
		var before := Vector2(float(deck.x), float(deck.y))
		var surface: String = deck.get("surface", "")
		if int(deck.break_at) >= 0 and clock >= int(deck.break_at):
			deck["enabled"] = false
		if surface == "mimic" and mimic_at >= 0 and clock >= mimic_at:
			deck["enabled"] = false
		if lever_at >= 0:
			var weight: float = clampf(float(clock - lever_at) / 35.0, 0.0, 1.0)
			if surface == "pulley":
				deck.y = float(deck.base) + 17.0 * weight
			elif surface == "lift":
				deck.y = lerpf(float(deck.base), float(deck.raised), weight)
		if surface == "float" and float_at >= 0:
			var travel: float = (float(deck.x) - 179.0) / 4.8
			var elapsed: float = float(clock - float_at) - travel
			var rise: float = clampf(elapsed / 16.0, 0.0, 1.0)
			var fall: float = clampf((elapsed - 265.0) / 32.0, 0.0, 1.0)
			deck.y = lerpf(float(deck.base), float(deck.raised), rise * (1.0 - fall))
		if surface in ["rail","elevator"]:
			var displacement := sin(TAU * (clock+int(deck.phase)) / float(deck.cycle))*float(deck.travel)
			if surface == "rail":
				deck.x = float(deck.base_x)+displacement
			else:
				deck.y = float(deck.base)+displacement
		if surface == "ferry":
			deck.x = float(deck.base_x) + sin(float(clock) * 0.035) * 14.0
		if deck.enabled and courier.ground_id == str(deck.id):
			courier.position += Vector2(float(deck.x), float(deck.y)) - before
			if surface == "belt":
				courier.position.x += float(deck.push)
			if surface == "spring":
				courier.on_coil = true
		elif not deck.enabled and courier.ground_id == str(deck.id):
			courier.ground_id = ""
			courier.grace = 0


func _move_echoes() -> void:
	for i in range(echoes.size() - 1, -1, -1):
		var echo: Dictionary = echoes[i]
		var point: Vector2 = echo.point
		var direction: int = echo.gravity
		var y_next: float = point.y + direction * 4.6
		var support: Dictionary = {}
		for deck: Dictionary in decks:
			if not deck.enabled or int(deck.get("gravity", 1)) != direction or point.x < float(deck.x) or point.x > float(deck.x) + float(deck.w):
				continue
			if (point.y - float(deck.y)) * direction <= 0.0 and (y_next - float(deck.y)) * direction >= 0.0:
				if support.is_empty() or float(deck.y) * direction < float(support.y) * direction:
					support = deck
		if not support.is_empty():
			if not link_of(support).is_empty() or support.has("memory"):
				_impact(support, "echo")
			_effect(Vector2(point.x, float(support.y)), "echo")
			echoes.remove_at(i)
		elif y_next < -45.0 or y_next > 385.0:
			echoes.remove_at(i)
		else:
			echo["point"] = Vector2(point.x, y_next)


func _fail(label: String) -> void:
	status = "dead"
	age = DEFEAT_TICKS
	level_falls += 1
	deaths += 1
	fault = label
	trace.append(courier.position)
	ghost_fault = courier.position
	_effect(courier.position, "death")
	cue.emit("flood" if label == "Floodwater" else "death")


func _swept(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var expanded := rect.grow_individual(4, 7, 4, 7)
	if expanded.has_point(a) or expanded.has_point(b):
		return true
	var near: float = 0.0
	var far: float = 1.0
	var delta := b - a
	for axis in range(2):
		if absf(delta[axis]) < 0.00001:
			if a[axis] <= expanded.position[axis] or a[axis] >= expanded.end[axis]:
				return false
		else:
			var low: float = (expanded.position[axis] - a[axis]) / delta[axis]
			var high: float = (expanded.end[axis] - a[axis]) / delta[axis]
			near = maxf(near, minf(low, high))
			far = minf(far, maxf(low, high))
			if near >= far:
				return false
	return true


func tick(input: Dictionary) -> void:
	if status == "won":
		return
	total_ticks += 1
	if input.get("retry", false):
		retry(true)
		return
	if status == "dead":
		age -= 1
		if age <= 0:
			retry(false)
		return
	clock += 1
	message_age = maxi(0, message_age - 1)
	if spec.flood_trigger >= 0.0 and courier.position.x >= spec.flood_trigger and flood_at < 0:
		flood_at = clock
		_note("Flood rising · follow the green-marked high route")
	if flood_at >= 0:
		water = maxf(spec.water_floor, spec.water_line - maxf(0.0, float(clock - flood_at - 95)) * spec.water_rate)
		if clock >= flood_at + 40 and not flags.has("rewire"):
			for deck: Dictionary in decks:
				if deck.has("rewire"):
					flags["rewire"] = true
					_note("Flood rewired the violet plate to the ferry updraft")
					cue.emit("wave")
					break
	courier.on_coil = false
	_motion_decks()
	if draft_carry > 0:
		draft_carry -= 1
		input["draft"] = true
	for device: Dictionary in devices.values():
		if int(device.due) == clock:
			cue.emit("up" if device.kind == "polarity" and device.kind_sent == "slam" else "fire")
	courier.turn(input, decks, _current_walls(), spec.width)
	_last_support = courier.ground_id
	if courier.events.has("jump"):
		_effect(courier.prior, "jump")
		cue.emit("jump")
	if courier.events.has("dash"):
		echoes.append({"point":courier.events.dash,"gravity":courier.gravity_sign})
		flags["dash"] = true
		_effect(courier.prior, "dash")
		cue.emit("dash")
	if courier.events.has("kick"):
		var key: String = courier.events.kick
		for wall: Dictionary in spec.walls:
			if wall.id == key:
				flags["wall_kick"] = true
				if wall.get("break_on_kick", false):
					flags["wall_" + key] = true
				var link_id := str(wall.get("link",""))
				if not link_id.is_empty():
					_fire(link_id, "normal", key)
					_note("Pressure bulkhead released · wall-kick wired a rear pulse")
				else:
					_note("Bulkhead cleared · climb onto the terrace")
				cue.emit("slam")
	for ring: Dictionary in spec.rings:
		if not flags.has(str(ring.id)):
			var rect := Rect2(ring.x, ring.y, ring.w, ring.h)
			if rect.has_point(courier.center()):
				flags[str(ring.id)] = true
				courier.flip()
				cue.emit("up")
				_note("Gravity reversed · ceiling plates are now underfoot")
	_move_echoes()
	var origin := courier.prior - Vector2(0, courier.gravity_sign * 7)
	var target: Vector2 = courier.center()
	for device: Dictionary in devices.values():
		if device_phase(device) != "active" or device.kind == "gate":
			continue
		var hit := active_box(device)
		if device.kind == "polarity" and device.kind_sent == "slam":
			if hit.grow(1).has_point(target):
				if not flags.has("updraft"):
					_note("Updraft caught · steer toward the next catwalk")
					cue.emit("up")
				flags["updraft"] = true
				courier.apply_draft()
				draft_carry = 45
		else:
			if device.kind == "shutter" and clock > int(device.due):
				hit.size.x += 4
			if _swept(origin, target, hit):
				_fail(str(device.label))
				return
	if (courier.gravity_sign > 0 and courier.position.y >= water) or (courier.gravity_sign < 0 and courier.position.y >= 365.0) or courier.position.y < -42.0:
		_fail("Floodwater" if courier.position.y >= water else "Overhead shaft")
		return
	if courier.events.has("landing") and not courier.ground_id.is_empty():
		_impact(floor_by_id(courier.events.landing[0]), courier.events.landing[1])
	if clock % 3 == 0 and trace.size() < 2200:
		trace.append(courier.position)
	while not fx.is_empty() and clock - int(fx[0].at) > 18:
		fx.pop_front()
	if courier.ground_id == spec.exit_floor and (courier.position.x >= spec.exit_x or (spec.exit_floor == "ferry" and courier.position.x >= float(floor_by_id("ferry").x)+16)):
		var missing: String = missing_requirement()
		if not missing.is_empty():
			if int(flags.get("_lock_cue_at", -99)) + 45 <= clock:
				flags["_lock_cue_at"] = clock
				cue.emit("crack")
			if missing.begins_with("d") and missing.substr(1).is_valid_int():
				_note("Door locked · Feather onto both diamond-marked glass seals.")
				return
			_note("Hatch locked · " + str({"counterweight":"raise the counterweight bridge","wall_kick":"kick off the wired bulkhead",
				"updraft":"ride the violet updraft","mimic":"trigger the mimic hatch","memory":"record plates I, II and III",
				"wave":"raise the crates with a Slam","flip":"pass through the gravity ring","echo_gate":"open the barrier with an Echo",
				"feather":"land softly on the glass","dash":"Echo-Dash onto the ferry"}.get(missing,missing)))
			return
		status = "won"
		cue.emit("clear" if section+1==FloodAtlas.room_count(level) else "wave")
		won_pocket.emit()


func missing_requirement() -> String:
	for requirement: String in spec.required:
		if not flags.has(requirement):
			return requirement
	return ""
