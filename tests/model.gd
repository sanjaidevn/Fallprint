extends SceneTree


func _initialize() -> void:
	var driver := FallprintRouteDriver.new()
	var game := FallprintCampaign.new()
	root.add_child.call_deferred(game)
	run.call_deferred(game,driver)


func run(game: FallprintCampaign, driver: FallprintRouteDriver) -> void:
	var failures: int = 0
	for index in range(10):
		game.open_pocket(index)
		driver.reset()
		for i in range(2600):
			var input: Dictionary = driver.frame(game)
			if not driver.error.is_empty():
				break
			game.tick(input)
			if game.status != "live":
				break
		if game.status == "won":
			print("PASS %02d %s · %d ticks" % [index+1,game.spec.room_name,game.clock])
		else:
			failures += 1
			print("FAIL ",driver.error," · ",driver.info(game))
	quit(1 if failures else 0)
