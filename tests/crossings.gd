extends SceneTree

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var nav := FallprintNavigator.new()
	root.add_child(nav.game)
	var failed := 0
	var locations := 0
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() else 0
	var end := int(args[1]) if args.size()>1 else 50
	for level in range(first,end):
		for part in range(FloodAtlas.room_count(level)):
			if not nav.route(level,part):
				print("FAIL %02d.%d %s" % [level+1,part+1,nav.last_error])
				failed += 1
			locations += 1
		print("Checked %02d %s" % [level+1,FloodAtlas.NAMES[level]])
	print("LOCATIONS ",locations,"  FAILURES ",failed)
	quit(1 if failed else 0)
