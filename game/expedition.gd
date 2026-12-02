class_name FloodAtlas
extends RefCounted

# A route word is an authored sequence of locations. Digits are the original
# bespoke signal puzzles; letters are multi-beat traversals with district escalation.
const DISTRICTS := ["Saltworks","Night Orchard","Copper Viaduct","Glasshouse","Cinder Exchange","Rain Engine","Magnetic Coast","Lantern Deep","Storm Reservoir","Daybreak Locks"]
const COLORS := ["#48a5a3","#748e69","#bb785d","#79a7b9","#aa675e","#637fb3","#9474a7","#54887e","#667aa1","#d09b73"]
const NAMES := [
	"Salt on the Sill","Ropewalk","Brine Cellar","Winding House","Bell at Low Water",
	"Orchard Steps","The Lost Trellis","Canopy Switch","Cold Fruit Store","The Night Harvest",
	"Rivet Mile","Turntable Nine","Flywheel Stair","Gantry Above Ground","Copper Crossing",
	"The Palm Room","Rain on Glass","Boiler Garden","Blue Fern Galleries","The Broken Atrium",
	"Coal Ticket","Wagon Exchange","Furnace Choir","Ember Lift","Cinder Freight",
	"First Turbine","Pressure Letters","Spillway Clock","The Drum Chamber","The Rain Engine",
	"Compass Slip","Poles Apart","Needle Yard","The Turning Cape","Northbound",
	"Paper Lanterns","Sunken Archive","Night Watch","Lightkeeper's Run","The Dark Beacon",
	"Cloud Gauge","Sluice Patrol","Flood Warning","Eye of the Storm","Reservoir Break",
	"Pale Horizon","Eastward Current","Last Signal","Under the Lighthouse","The Daybreak Ferry"
]
const ROUTES := [
	"0RBCSL","BR1LCS","CL0SRV","SR2CBL","VL1RCS",
	"GL0CBR","CR2GLS","LG1SCV","SB3RGL","VC4BGR",
	"RB2ELCV","EL1RSBG","BC2VLSE","SL3ERBC","VC5ERLB",
	"GC0LVSE","LG4SCRV","SB3GLEV","EG5VRCL","CV4BLEG",
	"BC2VSEG","RS5CBLE","VE3LSCB","SG6REVL","EL5BVSC",
	"LV3ECBS","CE6GLRV","RV5SELC","BS6VGER","VC3EGLS",
	"LR7SEVBC","SC7VRGEL","ER8CLVSB","BG7SLREV","VL8RCSEG",
	"GC4ELSVB","BS5GVLCE","EV8RCLGS","LR6ESBVC","CV7SGERL",
	"VR6ECGLS","EG8RLVBC","LS9VBGEC","BR7EVSCL","CV9EGSLR",
	"SL8CGVRE","GE9SVLBC","RV8BSEGL","LC7EVSRG","EVCSBLG9"
]
const TITLES := {"R":"Rail Crossing","B":"Belt Hall","C":"Fuse Walk","S":"Coil Stair","L":"Lift Gallery","V":"Steam Clock","E":"Echo Reach","G":"Glass Relay"}
const HINTS := {
	"R":"Silver rails carry their decks. Jump from the leading edge.",
	"B":"Chevrons show belt direction. Counter-steer while lining up.",
	"C":"Riveted fuse decks fall after contact. Keep your next landing in sight.",
	"S":"Jump from a gold spring for a high vault onto the upper terrace.",
	"L":"Watch the lift bolts. Cross when both landing edges line up.",
	"V":"Orange grilles warn before firing. Wait on the preceding deck.",
	"E":"Hold jump, then Echo-Dash near the apex over the wide double gap.",
	"G":"Hold Feather on the diamond glass seals. A hard landing breaks them."
}
const MOTIFS := {
	"R":"nrnclrnbrn","B":"nbnrbbcnlb","C":"ncnrcclncn","S":"nsnrscblsn",
	"L":"nlnrllbnlc","V":"nvnlvnrcvb","E":"nenrencleb","G":"ngnrgcblgn"
}
const POCKET_NAMES := [
	"Intake Walk","Switchyard","Counterweight","Polarity Spillway","Mimic Hatch",
	"Memory Pistons","Flood Resonance","Magnetized Dock","Runback","Last Ferry"
]

static func room_count(level: int) -> int:
	return ROUTES[level].length()

static func district(level: int) -> String:
	return DISTRICTS[level / 5]

static func classic(level: int, section: int) -> int:
	var token: String = ROUTES[level].substr(section,1)
	return token.to_int() if token.is_valid_int() else -1


static func level_summary(level: int) -> Dictionary:
	var route: String = ROUTES[clampi(level, 0, ROUTES.size() - 1)]
	var dist := level / 5
	var room_titles: Array[String] = []
	var mechanics: Array[String] = []
	var seen := {}
	var add_mech := func(label: String) -> void:
		if not seen.has(label):
			seen[label] = true
			mechanics.append(label)
	for i in range(route.length()):
		var tok := route.substr(i, 1)
		if tok.is_valid_int():
			var p_idx := tok.to_int()
			room_titles.append(POCKET_NAMES[p_idx])
			match p_idx:
				0: add_mech.call("Feather Glass")
				1: add_mech.call("Signal Wires")
				2: add_mech.call("Wall-Kick Bulkheads")
				3: add_mech.call("Polarity Updrafts")
				4: add_mech.call("Mimic Hatch")
				5: add_mech.call("Memory Pistons")
				6: add_mech.call("Flood Resonance")
				7: add_mech.call("Gravity Rings")
				8: add_mech.call("Echo Gates")
				9: add_mech.call("Rising Flood")
		else:
			room_titles.append(TITLES[tok])
			match tok:
				"R": add_mech.call("Moving Rails")
				"B": add_mech.call("Drift Belts")
				"C": add_mech.call("Fuse Decks")
				"S": add_mech.call("Gold Springs")
				"L": add_mech.call("Vertical Lifts")
				"V": add_mech.call("Steam Clocks")
				"E": add_mech.call("Echo-Dash")
				"G": add_mech.call("Feather Glass")
	if level >= 4:
		add_mech.call("Wall-Kick Bulkheads")
	if level >= 9:
		add_mech.call("Polarity Updrafts")
	if dist in [6, 9]:
		add_mech.call("Gravity Rings")
	if dist >= 7:
		add_mech.call("Echo Gates")
	if dist >= 8:
		add_mech.call("Rising Flood")
	return {
		"level": level,
		"name": NAMES[level],
		"district": DISTRICTS[dist],
		"district_index": dist,
		"route": route,
		"rooms": room_titles,
		"mechanics": mechanics,
	}


static func build(level: int, section: int, originals: Array[FallprintPocket]) -> FallprintPocket:
	var old := classic(level,section)
	if old >= 0:
		return originals[old]
	var token: String = ROUTES[level].substr(section,1)
	var dist := level / 5
	var seed_id := 1 + level * 211 + section * 37
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_id
	var spec := FallprintPocket.new()
	spec.district = district(level)
	spec.room_name = TITLES[token]
	spec.hint = HINTS[token]
	spec.water_line = 334.0
	spec.spawn = Vector2(35, 240 + rng.randi_range(-8, 8))
	var top := int(spec.spawn.y)
	var start_width := 88
	spec.platforms.append({"id":"start","x":0,"y":top,"w":start_width})
	var x_end := start_width
	var count := 13 + level / 12 + section % 2
	var motif: String = MOTIFS[token]
	var offset := rng.randi_range(0, 9)
	var last_kind := "n"

	# Choose one learnable district twist per generated location once the technique has been taught.
	var twist := ""
	var twist_idx := clampi(count / 2 + (seed_id % 2), 4, count - 4)
	if dist >= 8 and token in ["L", "S", "C", "E"] and section % 2 == 1:
		twist = "flood"
	elif (dist == 6 or dist == 9) and level >= 31 and section % 3 == 1 and token not in ["G", "S"]:
		twist = "gravity"
	elif level >= 33 and dist >= 7 and token in ["E", "R", "B", "L"] and section % 2 == 0:
		twist = "echo_gate"
	elif level >= 9 and token in ["V", "S", "L", "R", "E"] and (level + section) % 2 == 1:
		twist = "polarity"
	elif level >= 4 and token in ["C", "B", "R", "L"] and (level + section) % 3 == 0:
		twist = "bulkhead"

	var i := 0
	var placed_twist := false
	while i < count:
		if not placed_twist and i >= twist_idx and twist != "" and not (last_kind in ["s", "e"]) and i <= count - 3:
			placed_twist = true
			if twist == "polarity":
				# Safe approach deck + Violet Slam plate + Polarity vent climbing onto a high terrace.
				var pre_gap := rng.randi_range(24, 34)
				var prep_y := clampi(top + rng.randi_range(-6, 8), 210, 266)
				var prep := {"id":"d%d_prep"%i,"x":x_end+pre_gap,"w":54,"y":prep_y}
				spec.platforms.append(prep)
				x_end = int(prep.x) + int(prep.w)
				var vp_x := x_end + rng.randi_range(24, 32)
				var vp_w := 62
				var up_id := "up_tw%d" % i
				var vp := {"id":"d%d_vp"%i,"x":vp_x,"w":vp_w,"y":prep_y - 6,"surface":"violet","link":up_id}
				spec.platforms.append(vp)
				var vx := vp_x + vp_w + rng.randi_range(22, 30)
				var vw := 68
				var vy := prep_y - 4
				var vdeck := {"id":"d%d_vd"%i,"x":vx,"w":vw,"y":vy}
				spec.platforms.append(vdeck)
				spec.machines.append({"id":up_id,"kind":"polarity","x":vx-2,"y":vy-148,"w":vw+4,"h":148,"active":155,"lethal":29,"label":"Polarity steam","orientation":1})
				x_end = vx + vw
				top = maxi(136, vy - 70)
				var high := {"id":"d%d_hi"%i,"x":x_end+26,"w":60,"y":top}
				spec.platforms.append(high)
				x_end = int(high.x) + int(high.w)
				last_kind = "n"
				spec.hint += " Slam (DOWN) on violet to flip steam into an updraft."
				i += 2
				continue
			elif twist == "bulkhead":
				var b_gap := rng.randi_range(24, 34)
				top = clampi(top + rng.randi_range(-8, 6), 192, 258)
				var bw := 60
				var bx := x_end + b_gap
				var bdeck := {"id":"d%d_bk"%i,"x":bx,"w":bw,"y":top}
				spec.platforms.append(bdeck)
				spec.walls.append({"id":"w%d"%i,"x":bx+bw-10,"y":top-46,"w":12,"h":46,"break_on_kick":true})
				x_end = bx + bw
				top = maxi(150, top - 24)
				var step_deck := {"id":"d%d_bs"%i,"x":x_end+24,"w":54,"y":top}
				spec.platforms.append(step_deck)
				x_end = int(step_deck.x) + int(step_deck.w)
				last_kind = "n"
				spec.hint += " Hold into the amber bulkhead and jump to wall-kick through."
				i += 2
				continue
			elif twist == "echo_gate":
				var eg_gap := rng.randi_range(24, 34)
				top = clampi(top + rng.randi_range(-8, 8), 196, 256)
				var eg_x := x_end + eg_gap
				var eg_w := 68
				var gate_id := "gate_tw%d" % i
				var eg_plate := {"id":"d%d_eg"%i,"x":eg_x,"w":eg_w,"y":top,"surface":"violet","link":gate_id}
				spec.platforms.append(eg_plate)
				spec.machines.append({"id":gate_id,"kind":"gate","x":eg_x+eg_w+2,"y":top-124,"w":13,"h":132,"active":175,"label":"Echo gate","echo_only":true})
				x_end = eg_x + eg_w
				var after := {"id":"d%d_ea"%i,"x":x_end+28,"w":56,"y":top-6}
				spec.platforms.append(after)
				x_end = int(after.x) + int(after.w)
				top = int(after.y)
				last_kind = "n"
				spec.hint += " Jump and Echo-Dash above the violet plate to open the gate."
				i += 2
				continue
			elif twist == "gravity":
				var fg_gap := rng.randi_range(24, 34)
				top = clampi(top, 218, 254)
				var fx := x_end + fg_gap
				var f_entry := {"id":"d%d_fe"%i,"x":fx,"w":64,"y":top}
				spec.platforms.append(f_entry)
				var ring_in_x := fx + 64 + 10
				spec.rings.append({"id":"flip_in_%d"%i,"x":ring_in_x,"y":122,"w":30,"h":146})
				var cx := ring_in_x + 8
				var cy := 86
				for cstep in range(3):
					var cw := 78 if cstep == 0 else rng.randi_range(52, 64)
					var cdeck := {"id":"d%d_c%d" % [i, cstep],"x":cx,"w":cw,"y":cy,"gravity":-1}
					if cstep == 1 and dist >= 6:
						cdeck["surface"] = "belt"
						cdeck["push"] = 0.52 * (-1 if (section + cstep) % 2 else 1)
					spec.platforms.append(cdeck)
					cx += cw + rng.randi_range(24, 34)
					cy = clampi(cy + rng.randi_range(-8, 12), 78, 112)
				spec.rings.append({"id":"flip_out_%d"%i,"x":cx-4,"y":82,"w":30,"h":156})
				top = 242
				var catch_x := cx + 6
				var catch_deck := {"id":"d%d_fc"%i,"x":catch_x,"w":86,"y":top}
				spec.platforms.append(catch_deck)
				x_end = catch_x + 86
				last_kind = "n"
				spec.hint += " Pass the gravity ring to walk ceiling decks, then return upright."
				i += 3
				continue

		var kind := motif.substr((i + offset) % motif.length(), 1)
		if i == 1 or i == count - 4:
			kind = token.to_lower()
		if kind == "v" and last_kind == "v":
			kind = "n"
		if last_kind in ["s", "e"] and kind in ["v", "l", "r", "s", "e", "c"]:
			kind = "n"

		var gap := rng.randi_range(24 + dist, 34 + dist * 2)
		var width := rng.randi_range(46 - dist, 67 - dist * 2)
		var rise := rng.randi_range(-14 - dist / 2, 16 + dist / 2)
		if twist == "flood" and i >= twist_idx:
			rise = rng.randi_range(-18, -6)
		top = clampi(top + rise, 154, 268)
		if last_kind == "s":
			top = maxi(104, int(spec.platforms.back().y) - rng.randi_range(48, 56))
			gap = rng.randi_range(26, 38)
		elif last_kind == "e":
			gap = rng.randi_range(84, 96) + dist
			top = mini(266, int(spec.platforms.back().y) + (2 if twist == "flood" and i >= twist_idx else 8))
		elif rise < -10:
			gap = mini(gap, 36)
		gap = mini(gap, 49) if last_kind != "e" else gap

		var deck := {"id":"d%d"%i,"x":x_end+gap,"w":width,"y":top}
		match kind:
			"r","l":
				deck["surface"] = "rail" if kind == "r" else "elevator"
				deck["travel"] = rng.randi_range(9, 14 + dist / 3) if kind == "r" else rng.randi_range(11, 18 + dist / 3)
				deck["phase"] = rng.randi_range(0, 100)
				deck["cycle"] = rng.randi_range(100 - dist * 2, 155 - dist * 2)
			"b":
				deck["surface"] = "belt"
				deck["push"] = rng.randf_range(0.46, 0.78 + dist * 0.025) * (-1 if (section + i) % 2 else 1)
			"c":
				deck["surface"] = "fuse"
				deck["life"] = maxi(24, 42 - level / 6)
			"s":
				deck["surface"] = "spring"
			"e":
				deck["surface"] = "echo_run"
			"g":
				deck["surface"] = "glass"
			"v":
				deck["surface"] = "grille"
				spec.machines.append({"id":"jet%d"%i,"kind":"vent","label":"Clock steam","x":int(deck.x)+4,
					"y":top-29,"w":width-8,"h":29,"active":22+level/10,"period":maxi(94,116-dist*2+section*2),"offset":rng.randi_range(22,90)})
		if (i == 1 or i == count - 4) and token == "G":
			deck["surface"] = "glass"
			deck["seal"] = str(deck.id)
			spec.required.append(str(deck.id))
		spec.platforms.append(deck)
		x_end = int(deck.x) + width
		last_kind = kind
		i += 1

	# Wire landings to later (or earlier return) surfaces with fair receiver selection.
	var wire_count := 1 if level < 5 else 2 if level < 30 else 3
	for wire in range(wire_count):
		var source_idx := -1
		var target_center := 3 + wire * 4 + (seed_id + wire) % 2
		for delta: int in [0, 1, -1, 2, -2]:
			var cand := clampi(target_center + delta, 1, spec.platforms.size() - 3)
			var platform := spec.platforms[cand]
			if int(platform.get("gravity", 1)) == 1 and not str(platform.id).contains("_") and platform.get("surface","") in ["","belt"] and not platform.has("link"):
				source_idx = cand
				break
		if source_idx < 0:
			continue
		var source := spec.platforms[source_idx]
		var reverse := level >= 15 and wire == 0 and level % 3 == 1
		var recv_idx := source_idx - 1 if reverse else source_idx + 1
		if not reverse and recv_idx < spec.platforms.size() - 1:
			var cand_r := spec.platforms[recv_idx]
			if int(cand_r.get("gravity", 1)) != 1 or cand_r.get("surface","") in ["grille","rail","elevator","fuse","spring","echo_run","glass","violet"]:
				recv_idx = mini(spec.platforms.size() - 1, source_idx + 2)
		var receiver := spec.platforms[clampi(recv_idx, 1, spec.platforms.size() - 1)]
		if int(receiver.get("gravity", 1)) != 1 or str(receiver.id).contains("_") or receiver.get("surface","") in ["grille","rail","elevator","fuse","spring","echo_run","glass","violet"] or receiver == source:
			continue
		var id := "line%d"%wire
		source["link"] = id
		var shutter := (level + wire + section) % 3 == 2
		var height := 30 if shutter else 36
		spec.machines.append({"id":id,"kind":"shutter" if shutter else "piston",
			"x":int(receiver.x)+int(receiver.w)*.48,"y":int(receiver.y)-height,"w":int(receiver.w)*.43,"h":height,
			"active":24+(level+section)%12,"label":"Return shutter" if reverse else "Signal shutter" if shutter else "Signal piston"})

	# Crown steam clock above an early solid platform (skip glass seals and inverted decks).
	if level >= 20 and section % 2 == 0 and spec.platforms.size() > 3:
		var ledge: Dictionary = spec.platforms[2]
		if ledge.get("surface","") == "" and not str(ledge.id).contains("_") and int(ledge.get("gravity", 1)) == 1:
			spec.machines.append({"id":"crown","kind":"vent","label":"Crown exhaust","x":int(ledge.x)-5,
				"y":int(ledge.y)-65,"w":int(ledge.w)+8,"h":16,"active":33,"period":128,"offset":48})

	var finish_y := maxi(104, top - 48) if last_kind == "s" else top + 5
	var exit := x_end + (92 if last_kind == "e" else 28)
	var out_deck := {"id":"out","x":exit,"w":96,"y":finish_y}
	if twist == "flood":
		finish_y = mini(finish_y, 198)
		out_deck["y"] = finish_y
		var lowest_climb := float(finish_y)
		for p_idx in range(maxi(1, twist_idx), spec.platforms.size()):
			var plat: Dictionary = spec.platforms[p_idx]
			var py := float(plat.y) + (float(plat.get("travel", 0)) if plat.get("surface","") == "elevator" else 0.0)
			lowest_climb = maxf(lowest_climb, py)
		spec.flood_trigger = 120.0
		spec.water_floor = clampf(lowest_climb + 18.0, float(finish_y) + 22.0, 286.0)
		spec.water_rate = 0.11
		spec.hint += " Flood rising — climb to the high green exit."
	spec.platforms.append(out_deck)
	spec.width = exit + 96
	spec.exit_x = exit + 58
	spec.exit_floor = "out"
	return spec
