class_name FallprintCourier
extends CharacterBody2D

const STEP: float = 1.0 / 60.0
const SPEED: float = 124.0
const HALF_WIDTH: float = 5.0
const HEIGHT: float = 14.0

var on_coil: bool = false
var coil_air: bool = false
var gravity_sign: int = 1
var ground_id: String = ""
var wall_id: String = ""
var wall_side: int = 0
var wall_grace: int = 0
var last_wall_side: int = 0
var last_wall_id: String = ""
var direction: int = 1
var grace: int = 0
var jump_buffer: int = 0
var slam_used: bool = false
var dash_ready: bool = true
var dash_ticks: int = 0
var dash_heading: int = 1
var kick_lock: int = 0
var feathering: bool = false
var jump_ticks: int = 0
var land_squash: int = 0
var wall_spark: int = 0
var prior: Vector2
var events: Dictionary = {}


func reset_at(point: Vector2) -> void:
	position = point
	prior = point
	velocity = Vector2.ZERO
	on_coil = false
	coil_air = false
	gravity_sign = 1
	ground_id = "start"
	direction = 1
	wall_id = ""
	wall_side = 0
	wall_grace = 0
	last_wall_side = 0
	last_wall_id = ""
	grace = 8
	jump_buffer = 0
	jump_ticks = 0
	slam_used = false
	dash_ready = true
	dash_ticks = 0
	dash_heading = 1
	kick_lock = 0
	feathering = false
	land_squash = 0
	wall_spark = 0
	events.clear()


func center() -> Vector2:
	return position - Vector2(0, gravity_sign * HEIGHT * 0.5)


func flip() -> void:
	position.y -= gravity_sign * HEIGHT
	gravity_sign *= -1
	velocity.y = gravity_sign * 78.0
	ground_id = ""
	grace = 0
	wall_grace = 0
	jump_ticks = 0
	last_wall_side = 0
	last_wall_id = ""
	coil_air = false
	slam_used = false
	dash_ready = true
	dash_ticks = 0


func apply_draft() -> void:
	velocity.y = minf(velocity.y * gravity_sign, -376.0) * gravity_sign
	ground_id = ""
	grace = 0
	wall_grace = 0
	jump_ticks = 0
	coil_air = false
	slam_used = false
	dash_ready = true


func turn(input: Dictionary, decks: Array[Dictionary], walls: Array[Dictionary], limit: float) -> void:
	prior = position
	events.clear()
	land_squash = maxi(0, land_squash - 1)
	wall_spark = maxi(0, wall_spark - 1)
	var grounded: bool = not ground_id.is_empty()
	var axis: float = clampf(float(input.get("axis", 0.0)), -1.0, 1.0)
	var wants_feather: bool = input.get("feather", false)
	if absf(axis) >= 0.1:
		direction = 1 if axis > 0 else -1
	if grounded:
		grace = 8
		wall_grace = 0
		last_wall_side = 0
		last_wall_id = ""
	elif wall_side != 0 and kick_lock == 0:
		wall_grace = 6
		last_wall_side = wall_side
		last_wall_id = wall_id
		if velocity.y * gravity_sign > 10.0:
			wall_spark = 2
	elif wall_grace > 0:
		wall_grace -= 1
	if input.get("jump", false):
		jump_buffer = 9
	var vertical: float = velocity.y * gravity_sign
	var kick_side: int = wall_side if wall_side != 0 else (last_wall_side if wall_grace > 0 else 0)
	var kick_wall_id: String = wall_id if wall_side != 0 else last_wall_id
	var doing_ground: bool = grounded or grace > 0
	var can_wall_kick: bool = not doing_ground and kick_side != 0 and (axis * kick_side > 0.25 or wall_grace > 0)
	var jumped: bool = false
	if jump_buffer > 0 and (doing_ground or can_wall_kick):
		jumped = true
		jump_ticks = 0
		slam_used = false
		ground_id = ""
		grace = 0
		jump_buffer = 0
		events["jump"] = true
		if doing_ground:
			coil_air = grounded and on_coil
			vertical = -393.0 if coil_air else -284.0
		else:
			coil_air = false
			vertical = -300.0
			velocity.x = -kick_side * 176.0
			kick_lock = 10
			wall_grace = 0
			last_wall_side = 0
			last_wall_id = ""
			dash_ready = true
			events["kick"] = kick_wall_id
	elif jump_buffer > 0:
		jump_buffer -= 1
	if input.get("slam", false) and not grounded and not jumped and not slam_used:
		vertical = maxf(vertical, 300.0)
		grace = 0
		coil_air = false
		slam_used = true
		dash_ticks = 0
		events["slam"] = true
	if input.get("dash", false) and not grounded and dash_ready:
		dash_ready = false
		dash_ticks = 9
		dash_heading = direction
		coil_air = false
		slam_used = false
		events["dash"] = position
		vertical = 20.0
	if dash_ticks > 0:
		direction = dash_heading
		velocity.x = dash_heading * 333.0
		dash_ticks -= 1
	elif kick_lock > 0:
		kick_lock -= 1
	else:
		var accel: float = 1550.0 if grounded else 1150.0
		if is_zero_approx(axis):
			accel = 2100.0 if grounded else 340.0
		velocity.x = move_toward(velocity.x, axis * SPEED, accel * STEP)
	if not jumped and vertical < 0.0 and not grounded:
		jump_ticks += 1
	var min_rise: float = -215.0 if coil_air else -176.0
	if not input.get("hold", false) and vertical < min_rise and not jumped and jump_ticks >= 4 and not input.get("draft", false):
		vertical = min_rise
	if dash_ticks == 0:
		vertical += (930.0 if vertical < 0 else 1500.0) * STEP
	feathering = wants_feather and vertical > 0.0 and not slam_used
	if feathering:
		vertical = minf(vertical, 109.0)
	if not grounded and wall_side != 0 and axis * wall_side > 0.25 and not jumped and not slam_used:
		vertical = minf(vertical, 88.0)
	vertical = minf(vertical, 344.0)
	velocity.y = vertical * gravity_sign
	var next: Vector2 = position + velocity * STEP
	next.x = clampf(next.x, HALF_WIDTH + 1, limit - HALF_WIDTH - 1)
	_check_walls(next, walls, axis)
	next.x = _wall_stop_x
	var support: Dictionary = {}
	if vertical >= 0.0:
		for deck: Dictionary in decks:
			if not deck.get("enabled", true) or int(deck.get("gravity", 1)) != gravity_sign:
				continue
			var edge: float = deck.y
			if next.x + 3.0 <= float(deck.x) or next.x - 3.0 >= float(deck.x) + float(deck.w):
				continue
			if (position.y - edge) * gravity_sign > 0.11 or (next.y - edge) * gravity_sign < 0.0:
				continue
			if support.is_empty() or edge * gravity_sign < float(support.y) * gravity_sign:
				support = deck
	ground_id = ""
	if not support.is_empty():
		next.y = support.y
		velocity.y = 0.0
		ground_id = support.id
		dash_ready = true
		coil_air = false
		if not grounded or jumped:
			land_squash = 7 if slam_used else 4
			events["landing"] = [ground_id, "slam" if slam_used else "feather" if feathering else "normal"]
		slam_used = false
		jump_ticks = 0
		grace = 8
	elif not grounded and grace > 0:
		grace -= 1
	position = next


var _wall_stop_x: float


func _check_walls(next: Vector2, walls: Array[Dictionary], axis: float) -> void:
	wall_id = ""
	wall_side = 0
	_wall_stop_x = next.x
	var body_top: float = minf(position.y - gravity_sign * HEIGHT, position.y)
	var body_bottom: float = body_top + HEIGHT
	for wall: Dictionary in walls:
		if body_bottom <= float(wall.y) or body_top >= float(wall.y) + float(wall.h):
			continue
		var west: float = float(wall.x) - HALF_WIDTH
		var east: float = float(wall.x) + float(wall.w) + HALF_WIDTH
		if position.x <= west + 0.15 and _wall_stop_x >= west and (next.x > position.x or axis > 0):
			_wall_stop_x = west
			velocity.x = 0.0
			wall_id = wall.id
			wall_side = 1
		elif position.x >= east - 0.15 and _wall_stop_x <= east and (next.x < position.x or axis < 0):
			_wall_stop_x = east
			velocity.x = 0.0
			wall_id = wall.id
			wall_side = -1
