class_name FallprintNavigator
extends RefCounted

# Traverse with the courier's production physics. At each landing sample possible
# launch beats; retain only routes that reach the next real platform alive.
var game := FallprintCampaign.new()
var old := FallprintRouteDriver.new()
var steps := 0
var last_error := ""
var furthest := 0
var furthest_note := ""
const HERO := ["position","velocity","gravity_sign","ground_id","wall_id","wall_side","wall_grace","last_wall_side","last_wall_id","direction","grace","jump_buffer","jump_ticks","slam_used","dash_ready","dash_ticks","dash_heading","kick_lock","feathering","coil_air","prior","on_coil"]
var branch_budget := 0
var record: Array[Dictionary] = []

func route(level: int, part: int) -> bool:
	game.start_level(level,part)
	record.clear()
	last_error = ""
	if game.room >= 0:
		old.reset()
		for tick in range(1400):
			var action := old.frame(game)
			record.append(action.duplicate())
			game.tick(action)
			if game.status != "live" or not old.error.is_empty():
				break
		last_error = old.info(game)
		return game.status == "won"
	furthest = 0
	furthest_note = ""
	branch_budget = 140
	var success := solve(1)
	last_error = "jump %s  %s" % [furthest,furthest_note]
	return success


func capture() -> Dictionary:
	var hero := {}
	for key in HERO:
		hero[key] = game.courier.get(key)
	return {"hero":hero,"devices":game.devices.duplicate(true),"length":record.size(),"clock":game.clock,"flags":game.flags.duplicate(),"decks":game.decks.duplicate(true),"support":game._last_support,"flood_at":game.flood_at,"water":game.water,"draft_carry":game.draft_carry}

func restore(state: Dictionary) -> void:
	for key in HERO:
		game.courier.set(key,state.hero[key])
	record.resize(state.length)
	game.devices = state.devices.duplicate(true)
	game.clock = state.clock
	game.flags = state.flags.duplicate()
	game.decks = state.decks.duplicate(true)
	game._last_support = state.support
	game.flood_at = state.flood_at
	game.water = state.water
	game.draft_carry = state.draft_carry
	game.status = "live"
	game.fault = ""
	game.fx.clear()
	game.echoes.clear()
	game.trace.clear()

func step(action: Dictionary) -> bool:
	record.append(action.duplicate())
	steps += 1
	game.tick(action)
	return game.status != "dead"

func solve(index: int) -> bool:
	if index == game.decks.size():
		for tick in range(100):
			if not step({"axis":1.0}):
				return false
			if game.status == "won":
				return true
		return false
	var from: Dictionary = game.decks[index-1]
	var target: Dictionary = game.decks[index]
	var start := capture()
	var on_fuse: bool = from.get("surface", "") == "fuse"
	var risky: bool = not on_fuse and (not game.devices.is_empty() or target.get("surface","") in ["grille","rail","elevator"] or from.get("surface","") in ["grille","elevator","rail"])
	var waits := [0] if on_fuse else ([0,10,24,42,64,84,108,132] if risky else [0,15,36])
	for wait in waits:
		for margin in ([5,1,10] if not on_fuse else [3,6]):
			for soft: bool in ([true,false] if target.has("link") and not target.has("seal") else [true]):
				restore(start)
				var landed_idx := try_jump(index,wait,margin,soft)
				if landed_idx > 0 and solve(landed_idx + 1):
					return true
			if branch_budget < 0:
				return false
	branch_budget -= 1
	return false

func _has_blocking_wall_near(from: Dictionary) -> bool:
	for w: Dictionary in game._current_walls():
		if float(w.x) >= float(from.x) - 8.0 and float(w.x) <= float(from.x) + float(from.w) + 16.0:
			return true
	return false

func _linked_device(deck: Dictionary) -> Dictionary:
	var lid := game.link_of(deck)
	return game.devices.get(lid, {})

func try_jump(index: int, wait_ticks: int, margin: int, soft: bool) -> int:
	var from: Dictionary = game.decks[index-1]
	var to: Dictionary = game.decks[index]
	var skip_to: Dictionary = game.decks[index + 1] if index + 1 < game.decks.size() and str(to.id).ends_with("_vd") else {}
	var p := game.courier
	for t in range(wait_ticks):
		if not step({}) or p.ground_id != str(from.id):
			return 0

	# If an echo_only gate is linked to `from`, jump straight up, Echo-Dash onto `from`, then wait for gate open.
	var from_dev := _linked_device(from)
	if not from_dev.is_empty() and from_dev.kind == "gate" and from_dev.get("echo_only", false) and game.device_phase(from_dev) != "active":
		var echo_ok := false
		for air in range(85):
			var aim_center := (float(from.x) + float(from.w) * 0.42 - p.position.x) * 0.08
			if not step({"axis":clampf(aim_center, -0.5, 0.5),"jump":air==0,"hold":true,"dash":air==10}):
				return 0
			if air > 10 and p.ground_id == str(from.id):
				echo_ok = true
				break
		if not echo_ok:
			return 0
		for w_t in range(60):
			if game.device_phase(from_dev) == "active":
				break
			if not step({}) or p.ground_id != str(from.id):
				return 0

	# If a breakable bulkhead stands on `from`, jump into it and wall-kick to break it, then settle back.
	if _has_blocking_wall_near(from):
		var kicked := false
		var cleared := false
		for kt in range(90):
			if not kicked:
				if p.wall_side != 0:
					kicked = true
					if not step({"axis":float(p.wall_side),"jump":true,"hold":true}):
						return 0
					continue
				if not step({"axis":1.0,"jump":kt==0 or not p.ground_id.is_empty(),"hold":true}):
					return 0
			else:
				var aim_back := clampf((float(from.x) + float(from.w) * 0.5 - p.position.x) * 0.08, -1.0, 1.0)
				if not step({"axis":aim_back,"hold":true}):
					return 0
				if not p.ground_id.is_empty():
					cleared = true
					break
		if not cleared or _has_blocking_wall_near(from):
			return 0

	var from_is_updraft_pad := false
	var updraft_dev := {}
	for d: Dictionary in game.devices.values():
		if d.kind == "polarity" and absf(float(d.x) - float(from.x)) < 24.0:
			from_is_updraft_pad = true
			updraft_dev = d
			break
	if from_is_updraft_pad and updraft_dev.get("kind_sent", "") == "slam":
		for w_u in range(40):
			if game.device_phase(updraft_dev) == "active":
				break
			if not step({}) or p.ground_id != str(from.id):
				return 0

	var stop_margin := int(from.w * 0.6) if from_is_updraft_pad else margin
	for t in range(140):
		if p.position.x >= float(from.x)+int(from.w)-stop_margin:
			break
		if not step({"axis":1.0}) or p.ground_id != str(from.id):
			return 0

	var to_dev := _linked_device(to)
	var needs_slam_to: bool = not to_dev.is_empty() and str(to_dev.get("kind", "")) == "polarity"
	var long_gap: bool = from.get("surface","") == "echo_run" and float(to.x) - (float(from.x) + float(from.w)) >= 62.0
	var is_flip := int(to.get("gravity", 1)) != p.gravity_sign
	var landed_idx := 0
	var air_limit := 145 if (is_flip or from_is_updraft_pad or not skip_to.is_empty()) else 105
	for air in range(air_limit):
		var target_deck := skip_to if (not skip_to.is_empty() and p.position.y < float(to.y) - 18.0) else to
		var aim := float(target_deck.x)+float(target_deck.w)*.47
		var axis := clampf((aim-p.position.x)*.105 - p.velocity.x*.010,-1,1) if aim-p.position.x < 22 else 1.0
		if from_is_updraft_pad and p.position.y > float(to.y) - 10.0 and p.position.x < float(from.x) + float(from.w) - 8.0:
			axis = clampf((float(from.x) + float(from.w) * 0.5 - p.position.x) * 0.08, -0.5, 0.5)
		var do_slam: bool = needs_slam_to and air >= 14 and p.position.x >= float(to.x) + 4.0 and p.position.x <= float(to.x) + float(to.w) - 4.0 and not p.slam_used
		if not step({"axis":axis,"jump":air==0,"hold":true,"dash":long_gap and air==18,"slam":do_slam,"feather":soft and not needs_slam_to}):
			break
		if air > 0 and not p.ground_id.is_empty():
			if p.ground_id == str(to.id):
				landed_idx = index
			elif not skip_to.is_empty() and p.ground_id == str(skip_to.id):
				landed_idx = index + 1
			break
	if landed_idx == 0 and index >= furthest:
		furthest = index
		furthest_note = "%s -> %s; %s; %s; %s" % [from,to,p.position,p.ground_id,game.fault]
	return landed_idx
