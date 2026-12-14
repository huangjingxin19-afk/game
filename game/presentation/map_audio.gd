extends Node
## Map-only layers. Gains are relative to the approved ambient-first mix.
const MIX := 0.23
const MELODY := 0.24 * MIX
const LOOPS := [
	preload("res://assets/fold_audio/amb_forest.ogg"),
	preload("res://assets/fold_audio/amb_ocean.ogg"),
	preload("res://assets/fold_audio/amb_sky.ogg"),
]
const GAINS := [0.49, 0.53, 0.56]
const SHORE = preload("res://assets/fold_audio/transition_shore.wav")
const BREEZE = preload("res://assets/fold_audio/transition_breeze.wav")
const OPENING = preload("res://assets/fold_audio/opening.wav")

var beds: Array[AudioStreamPlayer] = []
var opening := AudioStreamPlayer.new()
var crossing := AudioStreamPlayer.new()
var chapter := -1
var quiet := false
var fade: Tween
var intro_fade: Tween


func _ready() -> void:
	for stream in LOOPS:
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = &"Music"
		add_child(player)
		beds.append(player)
	opening.stream = OPENING
	opening.bus = &"Music"
	crossing.bus = &"SFX"
	add_child(opening)
	add_child(crossing)


func change_chapter(index: int, accent := false) -> void:
	if index == chapter:
		return
	var previous := chapter
	chapter = index
	var edge := maxi(previous, chapter)
	var duration := 0.85 if previous < 0 else (2.6 if edge == 1 else 2.7)
	_mix_beds(duration)
	if accent and previous >= 0 and abs(previous - chapter) == 1 and not crossing.playing:
		crossing.stream = SHORE if edge == 1 else BREEZE
		crossing.volume_linear = MIX * (0.30 if edge == 1 else 0.32)
		crossing.play()


func set_quiet(value: bool) -> void:
	if quiet == value:
		return
	quiet = value
	if chapter >= 0:
		_mix_beds(0.45)


func _mix_beds(duration: float) -> void:
	var gain := MIX * (0.18 if quiet else 1.0)
	if fade and fade.is_valid():
		fade.kill()
	fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i in beds.size():
		var player := beds[i]
		if i == chapter:
			if not player.playing:
				player.volume_linear = 0.0
				player.play()
			fade.tween_property(player, "volume_linear", gain * GAINS[i], duration).set_ease(Tween.EASE_OUT)
		elif player.playing:
			fade.tween_property(player, "volume_linear", 0.0, duration).set_ease(Tween.EASE_IN)
			fade.tween_callback(player.stop).set_delay(duration)


func start_intro() -> void:
	if intro_fade and intro_fade.is_valid():
		intro_fade.kill()
	opening.volume_linear = 0.0
	opening.play()
	intro_fade = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_fade.tween_property(opening, "volume_linear", MIX * 0.29, 0.18)


func stop_intro() -> void:
	if intro_fade and intro_fade.is_valid():
		intro_fade.kill()
	opening.stop()


func stop() -> void:
	chapter = -1
	if fade and fade.is_valid():
		fade.kill()
	for player in beds:
		player.stop()
	crossing.stop()
	stop_intro()


func suspend(value: bool) -> void:
	for player in beds:
		player.stream_paused = value
	opening.stream_paused = value
	crossing.stream_paused = value
	if fade and fade.is_valid():
		if value:
			fade.pause()
		else:
			fade.play()
