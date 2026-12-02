extends Node

var failed: int = 0
var checks: int = 0
var capture_directory: String = ""
var profile_directory: String = ""


func launch(main) -> void:
	var options := OS.get_cmdline_user_args()
	var index: int = options.find("--capture-dir")
	if index >= 0 and index+1 < options.size() and DisplayServer.get_name() != "headless":
		capture_directory = options[index+1]
	index = options.find("--profile-check-dir")
	if index >= 0 and index+1 < options.size():
		profile_directory = options[index+1]
	_test.call_deferred(main)


func drive(_main) -> void:
	pass


func confirm(result: bool, title: String) -> void:
	checks += 1
	if result:
		print("PASS ",title)
	else:
		failed += 1
		push_error(title)


func _snapshot(main, title: String) -> void:
	if capture_directory.is_empty():
		return
	main.stage.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Error = get_tree().root.get_texture().get_image().save_png(capture_directory.path_join(title+".png"))
	confirm(result == OK,"Native capture " + title)


func _test(main) -> void:
	await _snapshot(main,"title")
	var run: FallprintCampaign = main.campaign
	confirm(run.POCKETS.size() == 10,"All ten authored resources load")
	confirm(main.view.size == Vector2i(640,360),"Fixed pixel viewport")
	confirm(main.current_page == "title","Boots to title")
	confirm(InputMap.action_get_events("dash").size() == 3 and InputMap.action_get_events("feather").size() == 2,"Keyboard and pad bindings installed")
	confirm(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Critical") >= 0,"Adaptive score and critical cue buses")
	main._begin(1)
	run.open_pocket(1)
	var expected: Dictionary = {"normal":42,"feather":72,"slam":24,"echo":42}
	for kind: String in expected:
		run.open_pocket(1)
		confirm(run._fire("steam",kind,"a") and run.devices.steam.due == expected[kind],kind + " timing")
		confirm(not run._fire("steam","normal","a"),kind + " reserves receiver during travel")
	run.open_pocket(1)
	for i in range(110):
		run.tick({"axis":1.0})
		if run.status == "dead":
			break
	confirm(run.status == "dead" and run.fault == "Floodwater","A missed jump is lethal")
	var serial: int = run.serial
	var defeat_frames: int = 0
	while run.status == "dead" and defeat_frames < 12:
		run.tick({})
		defeat_frames += 1
	confirm(defeat_frames == 8 and run.serial == serial+1 and run.attempt == 2,"Automatic retry in eight ticks")
	confirm(run.courier.position == run.spec.spawn and run.ghost.size() > 2 and run.fault == "Floodwater","Clean spawn with prior Ghost-Trail and receipt")
	main._begin(1)
	run.open_pocket(1)
	var driver := FallprintRouteDriver.new()
	for i in range(210):
		run.tick(driver.frame(run))
		if run.device_phase(run.devices.steam) == "active":
			break
	confirm(run.device_phase(run.devices.steam) == "active" and run.status == "live","Switchyard wire fires through the playable route")
	main._update_hud()
	await _snapshot(main,"switchyard")
	main._begin(3)
	run.open_pocket(3)
	driver.reset()
	for i in range(185):
		run.tick(driver.frame(run))
		if run.flags.has("updraft"):
			break
	confirm(run.flags.has("updraft") and run.devices.up.kind_sent == "slam","Polarity steam converts to a rider updraft")
	main._update_hud()
	await _snapshot(main,"polarity")
	main._begin(5)
	run.open_pocket(5)
	driver.reset()
	for i in range(210):
		run.tick(driver.frame(run))
		if run.memory.size() == 3:
			break
	confirm(run.memory.size() == 3 and int(run.devices.ram1.due)-int(run.devices.ram0.due) == run.memory[1]-run.memory[0]
		and int(run.devices.ram2.due)-int(run.devices.ram1.due) == run.memory[2]-run.memory[1],"Memory preserves both landing intervals")
	main._begin(9,false,true)
	run.open_pocket(9)
	driver.reset()
	for i in range(260):
		run.tick(driver.frame(run))
		if run.courier.ground_id == "lookout":
			break
	confirm(run.flags.has("rewire") and run.link_of(run.floor_by_id("violet")) == "up","Flood rewires the finale")
	main._update_hud()
	await _snapshot(main,"ferry")
	main._show_pause()
	confirm(main.current_page == "pause","Native pause menu opens")
	main._show_settings("pause")
	confirm(main.current_page == "settings","Native settings open from pause")
	await _snapshot(main,"settings")
	main._settings_back()
	confirm(main.current_page == "pause","Settings returns to pause")
	main._begin(0)
	main.campaign.open_section(2)
	main._pocket_cleared()
	confirm(main.campaign.section == 3 and int(Profile.data.checkpoint) == 3,"Wooden door saves the next location")
	main.campaign.retry(true)
	confirm(main.campaign.section == 3 and main.campaign.courier.position == main.campaign.spec.spawn,"Retry returns to the current door")
	main._begin(0,false,false,int(Profile.data.checkpoint))
	confirm(main.campaign.section == 3,"Continue resumes the saved location")
	main._show_atlas()
	main.atlas_district = 9
	main._atlas_sheet()
	confirm(main.current_page == "atlas","Atlas reaches district ten")
	main._begin(32,false,true)
	main.campaign.open_section(2)
	main._update_hud()
	await _snapshot(main,"coast")
	if not profile_directory.is_empty():
		_verify_save()
	print("%d state checks, %d failures." % [checks,failed])
	get_tree().quit(1 if failed else 0)


func _verify_save() -> void:
	Profile.store_directory = profile_directory
	Profile.isolated = false
	Profile.read_saved_profile()
	Profile.finish_pocket(2)
	Profile.data.ghost = false
	Profile.keep()
	Profile.read_saved_profile()
	confirm(int(Profile.data.unlocked) == 3 and not Profile.data.ghost,"Checkpoint and settings round-trip through disk")
	var damaged := FileAccess.open(profile_directory.path_join("fallprint_%d.json" % Profile.slot),FileAccess.WRITE)
	if damaged != null:
		damaged.store_string("{truncated")
		damaged.close()
	Profile.read_saved_profile()
	confirm(int(Profile.data.unlocked) == 3 and Profile.data.ghost,"Corrupt newest save recovers from previous slot")
	Profile.isolated = true
