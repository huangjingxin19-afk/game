extends Node

signal cue_played(cue: StringName)

const MapAudio = preload("res://presentation/map_audio.gd")
const CHAPTER_MUSIC := {
	"forest": preload("res://assets/fold_audio/clear_forest.wav"),
	"ocean": preload("res://assets/fold_audio/clear_ocean.wav"),
}
const MUSIC = preload("res://assets/fold_audio/bgm_forest.ogg")
const MAP_MUSIC = preload("res://assets/fold_audio/bgm_map.ogg")
const CHAPTER = preload("res://assets/fold_audio/chapter_clear.ogg")
const FINALE = preload("res://assets/fold_audio/final_clear.ogg")
const BOOK = preload("res://assets/fold_audio/bgm_book.ogg")
const JOURNEY = preload("res://assets/fold_audio/journey.ogg")
const BOOK_VOLUME := -21.0
const MUSIC_VOLUME := -18.0
const RESULT_MUSIC_VOLUME := -27.0
const SFX_POOL_SIZE := 8
const EFFECTS := {
	&"atlas_tab": [preload("res://assets/fold_audio/atlas_tab.wav"), -14.0],
	&"atlas_new": [preload("res://assets/fold_audio/atlas_new.wav"), -16.0],
	&"atlas_stamp": [preload("res://assets/fold_audio/atlas_stamp.wav"), -13.0],
	&"atlas_complete": [preload("res://assets/fold_audio/atlas_complete.wav"), -17.0],
	&"chapter_unlock": [preload("res://assets/fold_audio/chapter_unlock.wav"), -16.0],
	&"final_paper": [preload("res://assets/fold_audio/final_paper.wav"), -9.0],
	&"guide_speed": [preload("res://assets/fold_audio/guide_speed.wav"), -14.0],
	&"paper_crease": [preload("res://assets/fold_audio/paper_crease.wav"), -11.0],
	&"paper_overlap": [preload("res://assets/fold_audio/paper_overlap.wav"), -11.0],
	&"paper_stack_fold": [preload("res://assets/fold_audio/paper_stack_fold.wav"), -11.0],
	&"paper_rebound": [preload("res://assets/fold_audio/paper_rebound.wav"), -11.0],
	&"paper_separate": [preload("res://assets/fold_audio/paper_separate.wav"), -11.0],
	&"crab_block": [preload("res://assets/fold_audio/crab_block.wav"), -11.0],
	&"cloud_button": [preload("res://assets/fold_audio/cloud_button.wav"), -11.0],
	&"cloud_release": [preload("res://assets/fold_audio/cloud_release.wav"), -11.0],
	&"crab_bubbles": [preload("res://assets/fold_audio/crab_bubbles.wav"), -11.0],
	&"crab_dive": [preload("res://assets/fold_audio/crab_dive.wav"), -11.0],
	&"crab_surface": [preload("res://assets/fold_audio/crab_surface.wav"), -11.0],
	&"crab_walk": [preload("res://assets/fold_audio/crab_walk.wav"), -11.0],
	&"fold_invalid": [preload("res://assets/fold_audio/fold_invalid.wav"), -11.0],
	&"gust_impact": [preload("res://assets/fold_audio/gust_impact.wav"), -11.0],
	&"gust_push": [preload("res://assets/fold_audio/gust_push.wav"), -11.0],
	&"map_step": [preload("res://assets/fold_audio/map_step.wav"), -15.0],
	&"map_transition": [preload("res://assets/fold_audio/map_transition.wav"), -15.0],
	&"paper_lift": [preload("res://assets/fold_audio/paper_lift.wav"), -11.0],
	&"pinwheel_turn": [preload("res://assets/fold_audio/pinwheel_turn.wav"), -11.0],
	&"portal_carry": [preload("res://assets/fold_audio/portal_carry.wav"), -11.0],
	&"portal_exit": [preload("res://assets/fold_audio/portal_exit.wav"), -11.0],
	&"reef_block": [preload("res://assets/fold_audio/reef_block.wav"), -11.0],
	&"scissors_snip": [preload("res://assets/fold_audio/scissors_snip.wav"), -11.0],
	&"sky_block": [preload("res://assets/fold_audio/sky_block.wav"), -11.0],
	&"tide_impact": [preload("res://assets/fold_audio/tide_impact.wav"), -11.0],
	&"tide_push": [preload("res://assets/fold_audio/tide_push.wav"), -11.0],
	&"ui_back": [preload("res://assets/fold_audio/ui_back.wav"), -15.0],
	&"ui_coming": [preload("res://assets/fold_audio/ui_coming.wav"), -15.0],
	&"ui_dialog_click": [preload("res://assets/fold_audio/ui_dialog_click.wav"), -15.0],
	&"ui_guide_close": [preload("res://assets/fold_audio/ui_guide_close.wav"), -15.0],
	&"ui_guide_open": [preload("res://assets/fold_audio/ui_guide_open.wav"), -15.0],
	&"ui_guide_page": [preload("res://assets/fold_audio/ui_guide_page.wav"), -15.0],
	&"ui_hint": [preload("res://assets/fold_audio/ui_hint.wav"), -15.0],
	&"ui_intro": [preload("res://assets/fold_audio/ui_intro.wav"), -15.0],
	&"ui_locate": [preload("res://assets/fold_audio/ui_locate.wav"), -15.0],
	&"ui_locked": [preload("res://assets/fold_audio/ui_locked.wav"), -15.0],
	&"ui_pause_close": [preload("res://assets/fold_audio/ui_pause_close.wav"), -15.0],
	&"ui_pause_open": [preload("res://assets/fold_audio/ui_pause_open.wav"), -15.0],
	&"ui_restart": [preload("res://assets/fold_audio/ui_restart.wav"), -15.0],
	&"ui_reward": [preload("res://assets/fold_audio/ui_reward.wav"), -15.0],
	&"ui_save_fail": [preload("res://assets/fold_audio/ui_save_fail.wav"), -15.0],
	&"ui_save_ok": [preload("res://assets/fold_audio/ui_save_ok.wav"), -15.0],
	&"ui_toggle": [preload("res://assets/fold_audio/ui_toggle.wav"), -15.0],
	&"ui_unlock": [preload("res://assets/fold_audio/ui_unlock.wav"), -15.0],
	&"vortex_spin": [preload("res://assets/fold_audio/vortex_spin.wav"), -11.0],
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
var map_audio := MapAudio.new()
var music := AudioStreamPlayer.new()
var outgoing := AudioStreamPlayer.new()
var ending := AudioStreamPlayer.new()
var book := AudioStreamPlayer.new()
var book_open := false
var celebrating := false
var book_fade: Tween
var ending_fade: Tween
var accent := AudioStreamPlayer.new()
var accent_id := &""
const SPEED_PITCH := {0.5: 0.89, 1.0: 1.0, 1.5: 1.09, 2.0: 1.18}
var transition: Tween
var effects: Array[AudioStreamPlayer] = []
var demo_slots := {}
var demo_paused := false
var suspended_audio := false
var drag := AudioStreamPlayer.new()
var drag_fade: Tween
var dragging := false
var next_effect := 0
var ducked := false
var music_fade: Tween


func _ready() -> void:
	add_child(map_audio)
	accent.bus = &"SFX"
	accent.finished.connect(_accent_finished)
	add_child(accent)
	drag.stream = preload("res://assets/fold_audio/paper_drag.wav")
	drag.bus = &"SFX"
	add_child(drag)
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
	book.stream = BOOK
	ending.finished.connect(_ending_finished)
	for player in [outgoing, ending, book]:
		player.bus = &"Music"
		add_child(player)
	ending.volume_db = -12.0
	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		effects.append(player)


func _exit_tree() -> void:
	accent.stop()
	drag.stop()
	map_audio.stop()
	music.stop()
	outgoing.stop()
	ending.stop()
	book.stop()
	for player in effects:
		player.stop()


func start_intro() -> void:
	if music.stream != MAP_MUSIC:
		return
	_cancel_journey()
	map_audio.start_intro()
	if music_fade and music_fade.is_valid():
		music_fade.kill()
	music_fade = create_tween()
	music_fade.tween_property(music, "volume_linear", 0.0, 0.12)
	music_fade.tween_interval(1.34)
	music_fade.tween_callback(music.seek.bind(0.0))
	music_fade.tween_property(music, "volume_linear", MapAudio.MELODY, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func skip_intro() -> void:
	map_audio.stop_intro()
	if music.stream != MAP_MUSIC:
		return
	_fade_main(0.65)


func _main_gain() -> float:
	if book_open or celebrating:
		return 0.0
	if music.stream == MAP_MUSIC:
		return MapAudio.MELODY
	return db_to_linear(RESULT_MUSIC_VOLUME if ducked else MUSIC_VOLUME)


func _fade_main(duration: float) -> void:
	if music_fade and music_fade.is_valid():
		music_fade.kill()
	music_fade = create_tween()
	music_fade.tween_property(music, "volume_linear", _main_gain(), duration)


func switch_music(track: AudioStream) -> void:
	if track != MAP_MUSIC:
		_cancel_journey()
		map_audio.stop()
	if not celebrating:
		accent.stop()
		accent_id = &""
	if music.playing and music.stream == track:
		return
	var between_levels := music.playing and music.stream != MAP_MUSIC and track != MAP_MUSIC
	outgoing.stop()
	var previous := music
	music = outgoing
	outgoing = previous
	music.stream = track if track else MUSIC
	music.volume_linear = 0.0
	music.play()
	_fade_outgoing(1.5 if between_levels else 0.4)
	_fade_main(1.5 if between_levels else (0.85 if track == MAP_MUSIC else 0.45))


func _fade_outgoing(duration: float) -> void:
	if transition and transition.is_valid():
		transition.kill()
	if outgoing.playing:
		transition = create_tween()
		transition.tween_property(outgoing, "volume_linear", 0.0, duration)
		transition.tween_callback(outgoing.stop)


func open_book() -> void:
	if book_open:
		return
	book_open = true
	_cancel_journey()
	map_audio.set_quiet(true)
	_fade_outgoing(0.35)
	_fade_main(0.35)
	# Keep the original decoder and playhead for the return to the map or puzzle.
	music_fade.tween_callback(music.set_stream_paused.bind(true))
	book.volume_linear = 0.0
	book.play()
	_album_mix(false)


func close_book() -> void:
	if not book_open:
		return
	stop_album_reward()
	book_open = false
	book_fade.kill()
	book_fade = create_tween()
	book_fade.tween_property(book, "volume_linear", 0.0, 0.35)
	book_fade.tween_callback(book.stop)
	music.stream_paused = false
	map_audio.set_quiet(false)
	_fade_main(0.45)


func play_result(last: bool, chapter_end: bool, chapter: String, first_clear := false) -> void:
	if not last and not chapter_end:
		play_cue(&"level_clear")
		return
	if ending_fade and ending_fade.is_valid():
		ending_fade.kill()
	celebrating = last and first_clear
	if celebrating:
		map_audio.set_quiet(true)
		_fade_outgoing(0.5)
		_fade_main(0.5)
	ending.volume_db = -12.0
	ending.stream = FINALE if last else CHAPTER_MUSIC.get(chapter, CHAPTER)
	ending.play()
	if last and chapter == "sky":
		play_cue(&"final_paper")
	cue_played.emit(&"all_clear" if last else &"chapter_clear")


# The first clear owns the music across the result -> map transition.
func _ending_finished() -> void:
	if not celebrating:
		return
	if ending.stream == FINALE:
		ending.stream = JOURNEY
		ending.volume_db = MUSIC_VOLUME
		ending.play()
	else:
		celebrating = false
		map_audio.set_quiet(false)
		_fade_main(0.9)


func _cancel_journey() -> void:
	if not celebrating:
		return
	celebrating = false
	ending_fade = create_tween()
	ending_fade.tween_property(ending, "volume_linear", 0.0, 0.4)
	ending_fade.tween_callback(ending.stop)
	if accent_id == &"final_paper":
		accent.stop()
		accent_id = &""
	map_audio.set_quiet(book_open)
	_fade_main(0.45)


func set_music(enabled: bool) -> void:
	if not enabled:
		close_book()
		_cancel_journey()
		book.stop()
		map_audio.stop()
		outgoing.stop()
		ending.stop()
	if enabled and not music.playing:
		music.play()
	elif not enabled and music.playing:
		music.stop()
		if music_fade != null and music_fade.is_valid():
			music_fade.kill()
		ducked = false
		music.volume_db = MUSIC_VOLUME


func duck_music(enabled: bool) -> void:
	if not enabled and not celebrating and not (ending_fade and ending_fade.is_valid()):
		ending.stop()
		if accent_id == &"final_paper":
			accent.stop()
			accent_id = &""
	if ducked == enabled:
		return
	ducked = enabled
	_fade_main(0.15)


# One friction stroke per lift. Holding still never retriggers the sample.
func begin_drag(cells_per_second: float) -> void:
	if dragging:
		return
	if drag_fade and drag_fade.is_valid():
		drag_fade.kill()
	dragging = true
	drag.pitch_scale = lerpf(0.84, 1.28, clampf(cells_per_second / 8.0, 0.0, 1.0))
	drag.volume_db = -11.0
	drag.play()
	cue_played.emit(&"paper_drag")


func end_drag(rebound := false) -> void:
	if not dragging:
		return
	dragging = false
	if drag.playing:
		drag_fade = create_tween()
		drag_fade.tween_property(drag, "volume_linear", 0.0, 0.045)
		drag_fade.tween_callback(drag.stop)
	if rebound:
		play_cue(&"paper_rebound")


func play_speed(rate: float) -> void:
	_play_effect(&"guide_speed", SPEED_PITCH.get(rate, 1.0))


func _album_mix(quiet: bool) -> void:
	if not book_open:
		return
	if book_fade and book_fade.is_valid():
		book_fade.kill()
	book_fade = create_tween()
	var gain := db_to_linear(BOOK_VOLUME) * (0.2 if quiet else 1.0)
	book_fade.tween_property(book, "volume_linear", gain, 0.28)


func stop_album_reward() -> void:
	if accent_id in [&"atlas_stamp", &"atlas_complete"]:
		accent.stop()
		accent_id = &""
		_album_mix(false)


func _accent_finished() -> void:
	if accent_id == &"atlas_stamp":
		play_cue(&"atlas_complete")
	else:
		if accent_id == &"atlas_complete":
			_album_mix(false)
		accent_id = &""


func play_cue(cue: StringName) -> void:
	if cue in [&"atlas_stamp", &"atlas_complete", &"final_paper", &"chapter_unlock"]:
		if cue == &"atlas_stamp":
			_album_mix(true)
		accent_id = cue
		accent.stream = EFFECTS[cue][0]
		accent.volume_db = EFFECTS[cue][1]
		accent.play()
		cue_played.emit(cue)
		return
	_play_effect(cue, 1.0)


func play_demo(cue: StringName) -> void:
	_play_effect(cue, 1.0, true)


func stop_demo() -> void:
	for player in demo_slots:
		player.stop()
		player.stream_paused = false
	demo_slots.clear()
	demo_paused = false


func pause_demo(value: bool) -> void:
	demo_paused = value
	for player in demo_slots:
		player.stream_paused = value or suspended_audio


func _play_effect(cue: StringName, pitch: float, demo := false) -> void:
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
	demo_slots.erase(player)
	if demo:
		demo_slots[player] = true
	player.stream = cutter_streams.get(cue, settings[0])
	player.pitch_scale = pitch
	player.volume_db = settings[1] - (3.0 if demo else 0.0)
	player.play()
	player.stream_paused = suspended_audio or (demo and demo_paused)
	cue_played.emit(cue)


func suspend_playback(suspended: bool) -> void:
	suspended_audio = suspended
	map_audio.suspend(suspended)
	drag.stream_paused = suspended
	book.stream_paused = suspended
	music.stream_paused = suspended or book_open
	outgoing.stream_paused = suspended
	ending.stream_paused = suspended
	accent.stream_paused = suspended
	for player in effects:
		player.stream_paused = suspended or (demo_paused and demo_slots.has(player))
