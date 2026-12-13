extends Node

signal cue_played(cue: StringName)

const MUSIC = preload("res://assets/fold_audio/bgm_loop_v2.ogg")
const MUSIC_VOLUME := -18.0
const RESULT_MUSIC_VOLUME := -27.0
const SFX_POOL_SIZE := 8
const EFFECTS := {
	&"wood_block": [preload("res://assets/fold_audio/wood_block.wav"), -11.0],
	&"paper_layer": [preload("res://assets/fold_audio/paper_layer.wav"), -11.0],
	&"plate_press": [preload("res://assets/fold_audio/plate_press.wav"), -11.0],
	&"vine_travel": [preload("res://assets/fold_audio/vine_travel.wav"), -11.0],
	&"log_sink": [preload("res://assets/fold_audio/log_sink.wav"), -11.0],
	&"paper_undo": [preload("res://assets/fold_audio/paper_undo.wav"), -11.0],
	&"settle": [preload("res://assets/fold_audio/paper_settle.wav"), -11.0],
	&"cut": [preload("res://assets/fold_audio/paper_cut.wav"), -11.0],
	&"portal": [preload("res://assets/fold_audio/portal.wav"), -11.0],
	&"goal": [preload("res://assets/fold_audio/ui_goal_match.wav"), -13.0],
	&"confirm": [preload("res://assets/fold_audio/ui_confirm.wav"), -15.0],
	&"level_clear": [preload("res://assets/fold_audio/ui_level_clear.wav"), -9.0],
	&"all_clear": [preload("res://assets/fold_audio/ui_all_clear.wav"), -9.0],
}

# Optional variants are loaded once. The generic cut remains available in partial builds.
var cutter_streams := {}
var music := AudioStreamPlayer.new()
var effects: Array[AudioStreamPlayer] = []
var next_effect := 0
var ducked := false
var music_fade: Tween


func _ready() -> void:
	for cue in [&"cut_forest", &"cut_ocean", &"cut_sky"]:
		var path := "res://assets/fold_audio/%s.wav" % cue
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				cutter_streams[cue] = stream
	music.bus = &"Music"
	music.stream = MUSIC
	music.volume_db = MUSIC_VOLUME
	add_child(music)
	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		effects.append(player)


func _exit_tree() -> void:
	music.stop()
	for player in effects:
		player.stop()


func set_music(enabled: bool) -> void:
	if enabled and not music.playing:
		music.play()
	elif not enabled and music.playing:
		music.stop()
		if music_fade != null and music_fade.is_valid():
			music_fade.kill()
		ducked = false
		music.volume_db = MUSIC_VOLUME


func duck_music(enabled: bool) -> void:
	if ducked == enabled:
		return
	ducked = enabled
	if music_fade != null and music_fade.is_valid():
		music_fade.kill()
	var target := RESULT_MUSIC_VOLUME if enabled else MUSIC_VOLUME
	if music.playing:
		music_fade = create_tween()
		music_fade.tween_property(music, "volume_db", target, 0.15)
	else:
		music.volume_db = target


func play_cue(cue: StringName) -> void:
	if cue not in EFFECTS and cue not in cutter_streams:
		if not String(cue).begins_with("cut_"):
			push_error("Unknown sound: " + str(cue))
			return
		cue = &"cut"
	var settings: Array = EFFECTS[&"cut" if cue in cutter_streams else cue]
	var slot := next_effect
	for offset in effects.size():
		var index := (next_effect + offset) % effects.size()
		if not effects[index].playing:
			slot = index
			break
	var player := effects[slot]
	next_effect = (slot + 1) % effects.size()
	player.stop()
	player.stream = cutter_streams.get(cue, settings[0])
	player.volume_db = settings[1]
	player.play()
	cue_played.emit(cue)


func suspend_playback(suspended: bool) -> void:
	music.stream_paused = suspended
	for player in effects:
		player.stream_paused = suspended
