extends SceneTree

var failures := 0
var game
var audio


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func check_book() -> void:
	var original = audio.music.get_stream_playback()
	game._open_atlas()
	await create_timer(0.6).timeout
	expect(audio.book.playing and audio.book.stream.loop and audio.music.stream_paused, "Book takes over")
	var position: float = audio.music.get_playback_position()
	audio.suspend_playback(true)
	expect(audio.book.stream_paused, "Suspend book")
	audio.suspend_playback(false)
	audio.play_cue(&"atlas_stamp")
	await create_timer(0.36).timeout
	expect(audio.book.volume_db < -30 and audio.music.stream_paused, "Reward lowers book only")
	expect(absf(position - audio.music.get_playback_position()) < 0.1, "Playhead held")
	game.atlas.dismiss()
	await create_timer(0.55).timeout
	expect(not audio.book.playing and not audio.music.stream_paused and audio.music.volume_linear > 0, "Restore music")
	expect(original == audio.music.get_stream_playback() and audio.music.get_playback_position() > position, "Resume original")


func finish_track() -> void:
	audio.ending.seek(audio.ending.stream.get_length() - 0.2)
	await create_timer(0.8).timeout


func run() -> void:
	var path := "user://music-%d.json" % Time.get_ticks_usec()
	game = preload("res://scenes/game.tscn").instantiate()
	game.store = preload("res://board/progress_store.gd").new(game.levels, path)
	game.preferences.path = path + ".cfg"
	root.add_child(game)
	audio = game.game_audio
	await process_frame
	game.pixel_nodes.level_map.skip_intro()
	await process_frame
	expect(game.levels.size() == 30, "All chapters loaded")
	for i in game.levels.size():
		var level: Dictionary = game.levels[i]
		var track = level.art.music if i % 10 < 5 else load("res://assets/fold_audio/bgm_%s_b.ogg" % level.chapter_id)
		expect(level.music == track and track.loop, "Track for level %d" % (i + 1))
		game.completed_ids[level.id] = true
	for id in game.tutorials.guides:
		game.tutorials.read_ids[id] = true
	await check_book()
	game._toggle_sound()
	expect(game.preferences.muted and audio.book.bus == &"Music" and audio.ending.bus == &"Music", "Global audio routing")
	game._toggle_sound()
	game._open_level(4)
	await create_timer(0.6).timeout
	game._open_level(5)
	await create_timer(0.7).timeout
	expect(audio.outgoing.volume_linear > 0.03 and audio.music.volume_linear > 0.03, "Crossfade")
	await create_timer(1.0).timeout
	expect(not audio.outgoing.playing and audio.music.stream == game.levels[5].music, "B theme")
	var original = audio.music.get_stream_playback()
	game._restart()
	game._open_level(6)
	game._pause()
	await check_book()
	game._resume_game()
	expect(audio.music.get_stream_playback() == original, "Same track persists")
	game._open_level(15)
	game._pause()
	game._open_atlas()
	await create_timer(0.55).timeout
	expect(not audio.outgoing.playing and audio.music.stream_paused, "Book interrupts crossfade")
	game.atlas.dismiss()
	game._resume_game()
	game._open_level(29)
	game.map_unlock = true
	game._show_result(true)
	expect(audio.celebrating and audio.ending.stream == audio.FINALE and audio.accent_id == &"final_paper", "First clear")
	game._show_levels()
	expect(audio.ending.playing and audio.map_audio.quiet, "Map keeps finale")
	await finish_track()
	expect(audio.ending.stream == audio.JOURNEY and not audio.JOURNEY.loop and audio.ending.playing, "Journey follows finale")
	audio.map_audio.change_chapter(0)
	await finish_track()
	await create_timer(1.0).timeout
	expect(not audio.celebrating and not audio.map_audio.quiet and audio.music.volume_linear > 0.05, "Restore map")
	audio.play_result(true, true, "sky", true)
	game._open_level(29)
	await create_timer(0.6).timeout
	expect(not audio.ending.playing and not audio.celebrating, "Cancel on level entry")
	game._show_result(true)
	expect(not audio.celebrating and audio.ending.stream == audio.FINALE, "Replay only fanfare")
	game._show_levels()
	audio.play_result(true, true, "sky", true)
	await finish_track()
	game._open_atlas()
	await create_timer(0.6).timeout
	expect(not audio.ending.playing and audio.book.playing and not audio.celebrating, "Book cancels journey")
	game.atlas.dismiss()
	audio.set_music(false)
	original = null
	await create_timer(1.0).timeout
	OS.delay_msec(350)
	game.queue_free()
	await process_frame
	for file in [path, path + ".cfg", path + ".bak", path + ".tmp", path + ".atlas.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Music check failures: ", failures)
	quit(int(failures > 0))
