class_name FallprintRouteDriver
extends RefCounted

const ROUTES: Array = [
	[["go",101],["jump","a",166],["go",190],["jump","v",246],["go",273],["jump","glass",341,{"feather":true}],
	 ["go",369],["jump","b",433],["go",444],["wait",35],["jump","c",516],["go",531],["jump","out",597],["go",610]],
	[["go",94],["jump","a",156],["wait",70],["go",174],["jump","v",233],["go",252],["jump","rest",314],
	 ["go",321],["jump","b",376],["wait",65],["go",394],["jump","c",456],["go",455],["jump","d",528],["go",529],["jump","out",584],["go",610]],
	[["go",103],["jump","pulley",161],["wait",118],["go",196],["jump","lift",260],["go",293],["jump","s",345],
	 ["go",354],["kick","s",348],["go",365],["jump","t",427],["go",452],["jump","u",515],["go",530],
	 ["jump","out",596],["go",610]],
	[["go",104],["jump","violet",159,{"slam":21}],["wait",13],["go",193],["jump","step",348],
	 ["go",375],["jump","s2",429],["go",459],["jump","s3",524],["go",543],["jump","out",604],["go",617]],
	[["go",109],["jump","mimic",174],["land","chute",181],["go",254],["jump","memory",319],
	 ["wait",71],["go",339],["jump","s",405],["go",424],["jump","b",486],["go",501],
	 ["jump","out",572],["go",615]],
	[["go",94],["jump","m1",151],["go",163],["jump","m2",220],["go",230],["jump","m3",282],
	 ["wait",155],["go",309],["jump","p1",365],["go",382],["jump","p2",438],["go",450],
	 ["jump","p3",512],["go",524],["jump","out",588],["go",625]],
	[["go",106],["jump","basin",169,{"slam":20}],["wait",31],["go",211],["jump","f1",263],
	 ["go",280],["jump","f2",340],["go",354],["jump","f3",410],["go",428],["jump","s",489],
	 ["go",511],["jump","out",568],["go",612]],
	[["go",111],["jump","s",165],["go",191],["jump","ceiling",250],["go",275],["jump","violet",333,{"slam":23}],
	 ["wait",12],["go",355],["jump","step",515],["go",533],["jump","out",593],["go",612]],
	[["go",102],["jump","rear",163],["go",190],["jump","a",249],["go",269],["jump","rest",324],["go",351],
	 ["jump","b",408],["go",400],["jump","b",431,{"dash":7}],["wait",72],["go",438],
	 ["jump","step",498],["go",512],["jump","out",577],["go",624]],
	[["go",110],["jump","glass",172,{"feather":true}],["go",197],["jump","violet",247,{"slam":23}],
	 ["wait",13],["go",289],["jump","lookout",431],["go",449],
	 ["jump","ferry",584,{"dash":22}]],
]

var cursor: int = 0
var age: int = 0
var kicked: bool = false
var started_at: String = ""
var error: String = ""


func reset() -> void:
	cursor = 0
	age = 0
	kicked = false
	started_at = ""
	error = ""


func _next() -> void:
	cursor += 1
	age = 0
	kicked = false
	started_at = ""


func _aim(game: FallprintCampaign, x: float) -> float:
	var p: FallprintCourier = game.courier
	var dist: float = x - p.position.x
	if absf(dist) >= 23.0:
		return signf(dist)
	if absf(dist) < 1.0 and absf(p.velocity.x) < 9.0:
		return 0.0
	return clampf(dist * .10 - p.velocity.x * .017, -1.0, 1.0)


func frame(game: FallprintCampaign) -> Dictionary:
	var p: FallprintCourier = game.courier
	var ops: Array = ROUTES[game.room]
	if cursor >= ops.size():
		error = "Route exhausted."
		return {}
	var op: Array = ops[cursor]
	if age >= 440:
		error = "Operation timed out."
		return {}
	age += 1
	match str(op[0]):
		"go":
			if p.position.x >= float(op[1]):
				_next()
				return frame(game)
			return {"axis":1.0}
		"wait":
			if age > int(op[1]):
				_next()
				return frame(game)
			return {}
		"land":
			if p.ground_id == str(op[1]):
				_next()
				return frame(game)
			return {"axis":_aim(game,float(op[2]))}
		"kick":
			if kicked and p.ground_id == str(op[1]):
				_next()
				return frame(game)
			if p.wall_side != 0 and not kicked:
				kicked = true
				return {"axis":float(p.wall_side),"jump":true,"hold":true}
			return {"axis":_aim(game,float(op[2])) if kicked else 1.0, "jump":age == 1, "hold":true}
		"jump":
			if age == 1:
				started_at = p.ground_id
			if age > 1 and not p.ground_id.is_empty():
				if p.ground_id == str(op[1]) and (started_at != p.ground_id or age > 6):
					_next()
					return frame(game)
				if p.ground_id != started_at:
					error = "Landed on wrong surface " + p.ground_id
					return {}
			var opts: Dictionary = op[3] if op.size()>3 else {}
			var axis: float = _aim(game,float(op[2]))
			if opts.get("dash", -1) == age:
				axis = 1.0
			return {"axis":axis,"jump":age == 1,"hold":true,"slam":opts.get("slam",-1) == age,
				"dash":opts.get("dash",-1) == age,"feather":opts.get("feather",false)}
	return {}


func info(game: FallprintCampaign) -> String:
	var steps: Array = ROUTES[game.room]
	return "room %d, step %d %s, frame %d, position %s, floor '%s', flags %s, clock %d, cause '%s'" % [
		game.room+1,cursor,steps[cursor] if cursor < steps.size() else [],age,game.courier.position,
		game.courier.ground_id,game.flags,game.clock,game.fault]
