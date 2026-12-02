extends Node

var failed: int = 0
var checks: int = 0
var capture_directory: String = ""
var profile_directory: String = ""


func launch(main) -> void:
	var options := OS.get_cmdline_user_args()
	var index: int = options.find("--capture-dir")
	if index >= 0 and index + 1 < options.size() and DisplayServer.get_name() != "headless":
		capture_directory = options[index + 1]
	index = options.find("--profile-check-dir")
	if index >= 0 and index + 1 < options.size():
		profile_directory = options[index + 1]
	_test.call_deferred(main)


func drive(_main) -> void:
	pass


func confirm(result: bool, title: String) -> void:
	checks += 1
	if result:
		print("PASS ", title)
	else:
		failed += 1
		push_error(title)


func _snapshot(main, title: String) -> void:
	if capture_directory.is_empty():
		return
	main.stage.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Error = get_tree().root.get_texture().get_image().save_png(capture_directory.path_join(title + ".png"))
	confirm(result == OK, "Native capture " + title)


func _verify_touch_layout_and_input(main) -> void:
	var deck: FallprintTouchDeck = main.touch
	var was_visible: bool = deck.visible
	var old_size: Vector2 = deck.size
	for vp_size: Vector2 in [Vector2(1280, 720), Vector2(1600, 720)]:
		deck.size = vp_size
		deck._layout()
		var screen := Rect2(Vector2.ZERO, vp_size)
		var overlap := false
		var out_of_bounds := false
		var small_target := false
		for i in range(deck.KEYS.size()):
			var r: Rect2 = deck.key_rect(i)
			if not screen.encloses(r):
				out_of_bounds = true
			if i < 6 and (r.size.x < 100.0 or r.size.y < 80.0):
				small_target = true
			for j in range(i + 1, deck.KEYS.size()):
				if r.intersects(deck.key_rect(j)):
					overlap = true
		var pause_in_header: bool = deck.key_rect(6).end.y <= main.hud_top_bg.offset_bottom
		confirm(not overlap and not out_of_bounds and not small_target and pause_in_header, "Touch hit targets clean & contained at %dx%d" % [int(vp_size.x), int(vp_size.y)])

	var old_main_size: Vector2 = main.size
	for vp_size: Vector2 in [Vector2(1280, 720), Vector2(1600, 720)]:
		main.size = vp_size
		main._adjust_world()
		var expected_vw := 640 if int(vp_size.x) == 1280 else 800
		confirm(main.world_display.size.is_equal_approx(vp_size) and main.view.size == Vector2i(expected_vw, 360), "World fills full screen cleanly at %dx%d" % [int(vp_size.x), int(vp_size.y)])
	main.size = old_main_size
	main._adjust_world()

	deck.size = Vector2(1280, 720)
	deck._layout()
	deck.visible = true
	deck.clear()

	var fired: Array[String] = []
	var cb := func(k: String) -> void: fired.append(k)
	deck.action_down.connect(cb)

	# Finger 0 presses Move Left, slides seamlessly to Move Right, drifts slightly upward
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = deck.key_rect(0).get_center()
	confirm(deck.respond(t0) and deck.held("move_left"), "Touch left engages")

	var d0 := InputEventScreenDrag.new()
	d0.index = 0
	d0.position = Vector2(deck.key_rect(1).position.x + 1.0, deck.key_rect(1).get_center().y)
	confirm(deck.respond(d0) and deck.held("move_right") and not deck.held("move_left"), "Touch slides seamlessly left-to-right")

	var d0_drift := InputEventScreenDrag.new()
	d0_drift.index = 0
	d0_drift.position = Vector2(deck.key_rect(1).get_center().x, deck.key_rect(1).position.y - 16.0)
	confirm(deck.respond(d0_drift) and deck.held("move_right"), "Touch drag retention tolerates thumb drift")

	# Finger 1 holds Jump with slight thumb drift (must not cut Jump), while Finger 2 holds Feather simultaneously
	var tj := InputEventScreenTouch.new()
	tj.index = 1
	tj.pressed = true
	tj.position = Vector2(1278.0, 718.0) # Outer corner margin near Jump
	confirm(deck.respond(tj) and deck.held("jump"), "Touch jump captures outer corner bezel without dead zone")

	var dj := InputEventScreenDrag.new()
	dj.index = 1
	dj.position = Vector2(deck.key_rect(5).position.x, deck.key_rect(5).position.y - 16.0)
	confirm(deck.respond(dj) and deck.held("jump"), "Touch jump retains hold under thumb drift")

	var tf := InputEventScreenTouch.new()
	tf.index = 2
	tf.pressed = true
	tf.position = deck.key_rect(2).get_center()
	deck.respond(tf)
	confirm(deck.held("move_right") and deck.held("jump") and deck.held("feather") and "jump" in fired, "Simultaneous 3-finger Move + Jump + Feather")

	# Quick touch Jump tap latches full normal jump hold & clears cleanly if Slam overrides
	main._touch_action("jump")
	var tapped_act: Dictionary = main._sample_live_actions()
	main._touch_action("slam")
	var slammed_act: Dictionary = main._sample_live_actions()
	confirm(bool(tapped_act.jump) and bool(tapped_act.hold) and bool(slammed_act.slam) and main.touch_jump_hold == 0, "Touch tap latches normal jump and yields to simultaneous Slam")

	# Releasing Feather & Jump leaves Move Right intact; wooden-door transition preserves holds
	tf.pressed = false
	deck.respond(tf)
	tj.pressed = false
	deck.respond(tj)
	confirm(deck.held("move_right") and not deck.held("feather") and not deck.held("jump"), "Individual touch release keeps remaining hold")
	deck.clear(true)
	confirm(deck.held("move_right"), "Wooden-door transition keeps directional touch hold")

	deck.action_down.disconnect(cb)
	deck.clear()
	deck.size = old_size
	deck._layout()
	deck.visible = was_visible


func _test(main) -> void:
	await _snapshot(main, "title")
	var run: FallprintCampaign = main.campaign
	confirm(FallprintCraft.FONT_DISPLAY is FontFile and FallprintCraft.FONT_UI is FontFile and FallprintStage.PIXEL_FONT is FontFile, "Bespoke display, UI, and pixel fonts load")
	confirm(run.POCKETS.size() == 10, "All ten authored resources load")
	confirm(main.view.size.x >= 640 and main.view.size.y >= 360 and main.world_display.size.is_equal_approx(main.size), "Pixel viewport scales full screen cleanly")
	confirm(main.current_page == "title", "Boots to title")
	await get_tree().process_frame
	confirm(get_viewport().gui_get_focus_owner() != null, "Title grants initial focus")
	confirm(InputMap.action_get_events("dash").size() == 3 and InputMap.action_get_events("feather").size() == 3, "Keyboard and pad bindings installed")
	confirm(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Critical") >= 0, "Adaptive score and critical cue buses")
	confirm(FloodAtlas.classic(0, 0) == 0, "Level 01 opens with Intake Walk tutorial")

	# Verify quick 1-tick tap still clears a full normal step (>= 28px apex) and simultaneous Move+Jump+Feather works in air
	var probe := FallprintCourier.new()
	probe.reset_at(Vector2(100, 260))
	var probe_floor: Array[Dictionary] = [{"id": "p0", "x": 40, "w": 200, "y": 260}]
	var tap_apex: float = 0.0
	var feathered_fall: bool = false
	for tick_i in range(40):
		probe.turn({"axis": 1.0, "jump": tick_i == 0, "hold": tick_i == 0, "feather": true}, probe_floor, [], 640.0)
		tap_apex = maxf(tap_apex, 260.0 - probe.position.y)
		if probe.velocity.y > 0.0 and probe.feathering:
			feathered_fall = true
	confirm(tap_apex >= 28.0 and feathered_fall and probe.position.x > 160.0, "Quick tap jumps cleanly and simultaneously feather-glides horizontally")
	probe.free()

	var summary_ok := true
	for lvl in range(50):
		var s: Dictionary = FloodAtlas.level_summary(lvl)
		if s.get("rooms", []).size() != FloodAtlas.room_count(lvl) or s.get("mechanics", []).is_empty():
			summary_ok = false
			break
	confirm(summary_ok, "All 50 level summaries populate rooms & mechanics")

	main._begin(1)
	run.open_pocket(1)
	var expected: Dictionary = {"normal": 42, "feather": 72, "slam": 24, "echo": 42}
	for kind: String in expected:
		run.open_pocket(1)
		confirm(run._fire("steam", kind, "a") and run.devices.steam.due == expected[kind], kind + " timing")
		confirm(not run._fire("steam", "normal", "a"), kind + " reserves receiver during travel")
	# Confirm extended 16-tick armed visual tell without changing active start tick
	run.open_pocket(1)
	run._fire("steam", "normal", "a")
	run.clock = 26
	var armed_early := run.device_phase(run.devices.steam) == "armed"
	run.clock = 41
	var armed_before_fire := run.device_phase(run.devices.steam) == "armed"
	run.clock = 42
	var active_on_due := run.device_phase(run.devices.steam) == "active"
	confirm(armed_early and armed_before_fire and active_on_due, "16-tick armed tell preserves exact 42-tick active trigger")

	run.open_pocket(1)
	for i in range(110):
		run.tick({"axis": 1.0})
		if run.status == "dead":
			break
	confirm(run.status == "dead" and run.fault == "Floodwater", "A missed jump is lethal")
	var serial: int = run.serial
	var defeat_frames: int = 0
	while run.status == "dead" and defeat_frames < 12:
		run.tick({})
		defeat_frames += 1
	confirm(defeat_frames == 8 and run.serial == serial + 1 and run.attempt == 2, "Automatic retry in eight ticks")
	confirm(run.courier.position == run.spec.spawn and run.ghost.size() > 2 and run.fault == "Floodwater", "Clean spawn with prior Ghost-Trail and receipt")

	main._begin(1)
	run.open_pocket(1)
	var driver := FallprintRouteDriver.new()
	for i in range(210):
		run.tick(driver.frame(run))
		if run.device_phase(run.devices.steam) == "active":
			break
	confirm(run.device_phase(run.devices.steam) == "active" and run.status == "live", "Switchyard wire fires through the playable route")
	main._update_hud()
	await _snapshot(main, "switchyard")

	main._begin(3)
	run.open_pocket(3)
	driver.reset()
	for i in range(185):
		run.tick(driver.frame(run))
		if run.flags.has("updraft"):
			break
	confirm(run.flags.has("updraft") and run.devices.up.kind_sent == "slam", "Polarity steam converts to a rider updraft")
	main._update_hud()
	await _snapshot(main, "polarity")

	main._begin(5)
	run.open_pocket(5)
	driver.reset()
	for i in range(210):
		run.tick(driver.frame(run))
		if run.memory.size() == 3:
			break
	confirm(run.memory.size() == 3 and int(run.devices.ram1.due) - int(run.devices.ram0.due) == run.memory[1] - run.memory[0]
		and int(run.devices.ram2.due) - int(run.devices.ram1.due) == run.memory[2] - run.memory[1], "Memory preserves both landing intervals")

	main._begin(9, false, true)
	run.open_pocket(9)
	driver.reset()
	for i in range(260):
		run.tick(driver.frame(run))
		if run.courier.ground_id == "lookout":
			break
	confirm(run.flags.has("rewire") and run.link_of(run.floor_by_id("violet")) == "up", "Flood rewires the finale")
	main._update_hud()
	await _snapshot(main, "ferry")

	_verify_touch_layout_and_input(main)

	main._show_pause()
	await get_tree().process_frame
	confirm(main.current_page == "pause" and get_viewport().gui_get_focus_owner() != null, "Native pause menu opens with focus")
	await _snapshot(main, "pause")

	main._show_settings("pause")
	await get_tree().process_frame
	confirm(main.current_page == "settings" and get_viewport().gui_get_focus_owner() != null, "Native settings open from pause with focus")
	await _snapshot(main, "settings")

	main._show_notices()
	await get_tree().process_frame
	confirm(main.current_page == "notices" and get_viewport().gui_get_focus_owner() != null, "Notices open with focus")
	main._show_settings("pause")
	main._settings_back()
	confirm(main.current_page == "pause", "Settings returns to pause")

	main._begin(0)
	main.campaign.open_section(2)
	main._pocket_cleared()
	confirm(main.campaign.section == 3 and int(Profile.data.checkpoint) == 3, "Wooden door saves the next location")
	main.campaign.retry(true)
	confirm(main.campaign.section == 3 and main.campaign.courier.position == main.campaign.spec.spawn, "Retry returns to the current door")
	main._begin(0, false, false, int(Profile.data.checkpoint))
	confirm(main.campaign.section == 3, "Continue resumes the saved location")

	# Blue door transition & ending back navigation
	main._begin(0)
	main.campaign.open_section(FloodAtlas.room_count(0) - 1)
	main._pocket_cleared()
	await get_tree().process_frame
	confirm(main.current_page == "between" and int(Profile.data.unlocked) >= 1 and get_viewport().gui_get_focus_owner() != null, "Blue door opens between-crossing card & unlocks next crossing")
	main._next()
	confirm(main.current_page == "live" and main.campaign.level == 1, "Next crossing advances to level 02")
	main._show_end(false)
	await get_tree().process_frame
	confirm(main.current_page == "ending" and get_viewport().gui_get_focus_owner() != null, "Ending opens with focus")
	main._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	confirm(main.current_page == "title", "Android back on ending returns to title")

	main._show_atlas()
	main.atlas_district = 9
	main._atlas_sheet()
	await get_tree().process_frame
	confirm(main.current_page == "atlas" and get_viewport().gui_get_focus_owner() != null, "Atlas reaches district ten with focus")
	await _snapshot(main, "atlas")

	main._begin(32, false, true)
	main.campaign.open_section(2)
	main._update_hud()
	await _snapshot(main, "coast")

	if not profile_directory.is_empty():
		_verify_save()
	print("%d state checks, %d failures." % [checks, failed])
	get_tree().quit(1 if failed else 0)


func _verify_save() -> void:
	DirAccess.make_dir_recursive_absolute(profile_directory)
	for slot_idx in range(2):
		var old_path := profile_directory.path_join("fallprint_%d.json" % slot_idx)
		if FileAccess.file_exists(old_path):
			DirAccess.remove_absolute(old_path)
	Profile.store_directory = profile_directory
	Profile.isolated = false
	# Verify v1 -> v2 migration preserves unlocks & settings
	var v1_file := FileAccess.open(profile_directory.path_join("fallprint_0.json"), FileAccess.WRITE)
	if v1_file != null:
		v1_file.store_string(JSON.stringify({"version": 1, "unlocked": 6, "finished": false, "ghost": false, "revision": 6}))
		v1_file.close()
	Profile.read_saved_profile()
	confirm(int(Profile.data.version) == 2 and int(Profile.data.unlocked) == 6 and int(Profile.data.story_level) == 6 and not bool(Profile.data.ghost), "Version-one save migrates to v2 retaining unlocks and settings")

	Profile.data.ghost = false
	Profile.finish_pocket(2)
	Profile.read_saved_profile()
	confirm(int(Profile.data.unlocked) == 6 and int(Profile.data.story_level) == 3 and not Profile.data.ghost, "Checkpoint and settings round-trip through disk")

	var damaged := FileAccess.open(profile_directory.path_join("fallprint_%d.json" % Profile.slot), FileAccess.WRITE)
	if damaged != null:
		damaged.store_string("{truncated")
		damaged.close()
	Profile.read_saved_profile()
	confirm(int(Profile.data.unlocked) == 6 and not Profile.data.ghost, "Corrupt newest save recovers from previous slot")
	Profile.isolated = true
