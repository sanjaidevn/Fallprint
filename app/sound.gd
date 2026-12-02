extends Node

const CUES: Array[String] = ["jump","normal","feather","slam","dash","echo","crack","wave","up","fire","death","flood","retry","clear","menu"]
const LOOP_LENGTH: int = 360000
var voices: Array[AudioStreamPlayer] = []
var stems: Array[AudioStreamPlayer] = []
var clips: Dictionary = {}
var voice_index: int = 0
var intensity: int = 0
var pending_intensity: int = 0
var committed_bar: int = -1
var duck_left: float = 0.0


func _ready() -> void:
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0,limiter)
	for name_key: String in ["Music", "Foley", "Ambience", "Critical", "UI"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, name_key)
	for key: String in CUES:
		clips[key] = load("res://audio/%s.wav" % key)
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for key: String in ["bed","drive","surge"]:
		var asset: AudioStreamWAV = load("res://audio/%s.wav" % key)
		var loop: AudioStreamWAV = asset.duplicate()
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = LOOP_LENGTH
		var player := AudioStreamPlayer.new()
		player.stream = loop
		player.bus = &"Music"
		player.volume_db = 0.0 if key == "bed" else -60.0
		add_child(player)
		stems.append(player)
	for player: AudioStreamPlayer in stems:
		if DisplayServer.get_name() != "headless":
			player.play()
	apply_levels()


func play_cue(key: String) -> void:
	if not clips.has(key) or DisplayServer.get_name() == "headless":
		return
	var voice: AudioStreamPlayer = voices[voice_index]
	voice_index = (voice_index + 1) % voices.size()
	voice.stop()
	voice.stream = clips[key]
	voice.bus = &"Critical" if key in ["death","fire","up","clear","flood"] else &"UI" if key in ["menu","retry"] else &"Foley"
	voice.volume_db = -5.0 if key in ["jump","normal"] else -1.0
	voice.play()
	if key in ["slam","up","death","clear"]:
		duck_left = 0.23


func apply_levels() -> void:
	var fx_slider := clampf(float(Profile.data.effects), 0.0, 1.0)
	var fx_gain := pow(fx_slider, 1.5)
	for bus: String in ["Foley","Ambience","Critical","UI"]:
		var idx := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(idx, fx_slider <= 0.001)
		if fx_slider > 0.001:
			AudioServer.set_bus_volume_linear(idx, fx_gain)


func adapt(value: int) -> void:
	pending_intensity = clampi(value,0,2)


func _process(delta: float) -> void:
	if stems.is_empty():
		return
	var bar: int = int(stems[0].get_playback_position() / 1.875)
	if bar != committed_bar:
		committed_bar = bar
		intensity = pending_intensity
	duck_left = maxf(0.0, duck_left - delta)
	var music_slider := clampf(float(Profile.data.music), 0.0, 1.0)
	var music_idx := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_mute(music_idx, music_slider <= 0.001)
	if music_slider > 0.001:
		var music_gain := pow(music_slider, 1.5) * (0.79 if duck_left > 0.0 else 1.0)
		AudioServer.set_bus_volume_linear(music_idx, music_gain)
	for i in range(1,3):
		var goal: float = 0.0 if intensity >= i else -55.0
		stems[i].volume_db = move_toward(stems[i].volume_db, goal, delta * 105.0)


func _exit_tree() -> void:
	for player: AudioStreamPlayer in stems + voices:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
