extends Node

var nav := FallprintNavigator.new()
var passed := 0
var played_frames := 0
var running := true


func launch(main) -> void:
	main.campaign.cue.disconnect(Sound.play_cue)
	add_child(nav.game)
	main._begin(0)

func drive(main) -> void:
	if not running:
		return
	var run: FallprintCampaign = main.campaign
	if main.current_page == "between":
		main._next()
		return
	if main.current_page == "ending":
		running = false
		var ok: bool = passed == 360 and Profile.data.finished and int(Profile.data.unlocked) == 49 and run.deaths == 0
		print("ENDING levels=50 locations=",passed," deaths=",run.deaths," frames=",played_frames," passed=",ok)
		get_tree().quit(0 if ok else 1)
		return
	var level := run.level
	var part := run.section
	if not nav.route(level,part):
		_fail("No clear input route %d.%d %s" % [level+1,part+1,nav.last_error])
		return
	for frame: Dictionary in nav.record:
		run.tick(frame.duplicate())
		played_frames += 1
		if run.status == "dead":
			_fail("Recorded route diverged in %d.%d at %s" % [level+1,part+1,run.fault])
			return
	passed += 1
	if main.current_page == "live" and (run.section != part+1 or int(Profile.data.checkpoint) != run.section):
		_fail("Checkpoint transition did not commit.")
	elif main.current_page != "live":
		print("PASS blue door %02d %s" % [level+1,FloodAtlas.NAMES[level]])

func _fail(line: String) -> void:
	running = false
	push_error(line)
	get_tree().quit(1)

