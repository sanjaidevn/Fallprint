extends Node

const DEFAULTS: Dictionary = {"version":2,"checkpoint":0,"falls":0,"level_bests":{},"story_level":0,"revision":0,"unlocked":0,"finished":false,"best":0,"clean":0,
	"assist_best":0,"route_best":0,"ghost":true,"reduced":false,"assist":false,"timer":false,"music":0.65,"effects":0.84,"binds":{}}
var data: Dictionary = DEFAULTS.duplicate(true)
var slot: int = 0
var isolated: bool = false
var store_directory: String = "user://"


func _ready() -> void:
	isolated = OS.get_cmdline_user_args().has("--verify-route") or OS.get_cmdline_user_args().has("--verify-state")
	if isolated:
		return
	read_saved_profile()


func read_saved_profile() -> void:
	data = DEFAULTS.duplicate(true)
	slot = 0
	for candidate in range(2):
		var file_path := store_directory.path_join("fallprint_%d.json" % candidate)
		if not FileAccess.file_exists(file_path):
			continue
		var reader := JSON.new()
		if reader.parse(FileAccess.get_file_as_string(file_path)) != OK:
			continue
		var record: Variant = reader.data
		if not record is Dictionary or int(record.get("version", -1)) not in [1,2]:
			continue
		if int(record.get("revision", 0)) <= int(data.revision):
			continue
		slot = candidate
		for key: String in DEFAULTS:
			if record.has(key):
				data[key] = record[key]
	if int(data.version) == 1:
		# Retain settings and original progress; old best times describe a shorter course.
		data.unlocked = 10 if data.finished else clampi(int(data.unlocked),0,9)
		data.story_level = data.unlocked
		data.finished = false
		for key in ["best","clean","assist_best","route_best"]:
			data[key] = 0
		data.version = 2
	data.unlocked = clampi(int(data.unlocked),0,49)
	data.story_level = clampi(int(data.story_level),0,int(data.unlocked))
	data.checkpoint = clampi(int(data.checkpoint),0,FloodAtlas.room_count(int(data.story_level))-1)


func checkpoint(level: int, part: int, falls: int = 0) -> void:
	data.story_level = level
	data.falls = falls
	data.checkpoint = part
	keep()


func keep() -> void:
	if isolated:
		return
	var next_slot: int = 1 - slot
	var next: Dictionary = data.duplicate(true)
	next.revision = int(data.revision) + 1
	var file := FileAccess.open(store_directory.path_join("fallprint_%d.json" % next_slot), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(next))
	file.flush()
	if file.get_error() == OK:
		data.revision = next.revision
		slot = next_slot


func finish_pocket(index: int) -> void:
	if index < 49:
		data.unlocked = maxi(int(data.unlocked), index+1)
		checkpoint(index+1,0)


func finish_escape(ticks: int, deaths: int, assisted: bool, marathon: bool, whole_story: bool) -> void:
	data.finished = true
	data.falls = 0
	data.unlocked = 49
	data.story_level = 0
	data.checkpoint = 0
	if marathon and not assisted:
		_best("route_best", ticks)
	elif whole_story:
		if assisted:
			_best("assist_best", ticks)
		else:
			_best("best", ticks)
			if deaths == 0:
				_best("clean", ticks)
	keep()


func _best(key: String, ticks: int) -> void:
	var old: int = int(data[key])
	if old == 0 or ticks < old:
		data[key] = ticks
