extends "res://tutorial/tutorial_board.gd"
## Only forward playback emits sounds. Drawing, seeking and resetting a page are silent.
signal sounded(cue: StringName)
signal silence
signal paused(value: bool)

const Feedback = preload("res://presentation/board_feedback.gd")
const CrabStep = preload("res://tutorial/crab_step.gd")
var crab := preload("res://presentation/scissor_motion.gd").new()


func stop() -> void:
	silence.emit()
	super.stop()


func _process(delta: float) -> void:
	if not player:
		return
	var previous := player.elapsed
	super._process(delta)
	var now := player.elapsed
	if now < previous:
		previous = 0.0
	for clip in player.clips:
		if clip.start_time > now or clip.start_time + clip.length <= previous:
			continue
		var offset: float = clip.skip - clip.start_time
		_sound(clip, maxf(clip.skip, previous + offset), minf(clip.length + clip.skip, now + offset))


func play_cue(cue: StringName) -> void:
	sounded.emit(cue)


func _sound(clip: Dictionary, a: float, b: float) -> void:
	var fold: Dictionary = clip.fold
	var theme := str(stage_art.id)
	if not fold.valid:
		if a < Step.HELD and b >= Step.HELD:
			var walls := {"sky":&"sky_block", "ocean":&"reef_block", "forest":&"wood_block"}
			play_cue(walls.get(theme,&"wood_block") if fold.reason=="wall" else &"fold_invalid")
		return
	if a < 0.6 and b >= 0.6 and Rules.paper_at(clip.before,clip.step.start) != fold.paper:
		play_cue(&"paper_layer")
	if a < Step.RELEASE and b >= Step.RELEASE:
		var sound := Feedback.fold_sound(clip.before,fold)
		fold.landing_cue = sound.landing
		play_cue(sound.lift)
	if b >= Step.RELEASE and a < clip.landing:
		var length: float = clip.landing - Step.RELEASE
		Feedback.play_feedback(self,fold,maxf(0,(a-Step.RELEASE)/length),
			minf(1,(b-Step.RELEASE)/length),0.44/length,theme)
	if b < clip.landing:
		return
	a -= clip.landing
	b -= clip.landing
	if clip.step is CrabStep:
		# Rebuild the past silently, as the visual crab does, then tick only the new interval.
		crab.ocean = theme == "ocean"
		if crab.start(fold.steps):
			crab.tick(maxf(0,a)*1.25)
			crab.tick((b-maxf(0,a))*1.25,play_cue)
	elif fold.has("turn"):
		var button: Vector2i = clip.before.turntable.button
		var wheel := button != Rules.NONE
		if wheel and a < 0:
			play_cue(&"cloud_button" if fold.landed.stacks.has(button) else &"cloud_release")
		var spin := 0.23 if wheel else 0.10
		if a < spin and b >= spin:
			play_cue(&"pinwheel_turn" if wheel else &"vortex_spin")
	elif clip.has("push"):
		if a < 0:
			play_cue(&"gust_push" if theme=="sky" else &"tide_push")
		if fold.has("wave_turn") and clip.push.flow != null:
			var start: float = clip.push.flow.duration()/1.6 + 0.10
			if a < start and b >= start:
				play_cue(&"vortex_spin")
		if clip.push.blocked_edge != Vector4i.ZERO and clip.push.flow != null:
			var flow = clip.push.flow
			# Sample both sides of this frame, even when the player changes speed.
			flow.sample_time(a*1.6)
			var hit: bool = flow.elapsed >= flow.contact() and flow.travel >= clip.push.impact_at
			flow.sample_time(b*1.6)
			if not hit and flow.elapsed >= flow.contact() and flow.travel >= clip.push.impact_at:
				play_cue(&"gust_impact" if theme=="sky" else &"tide_impact")
	elif fold.steps.back().kind == "vine":
		if a < 0:
			play_cue(&"plate_press")
		if a < vine.TRAVEL_START*0.86 and b >= vine.TRAVEL_START*0.86:
			play_cue(&"vine_travel")
		if a < vine.SINK_START*0.86 and b >= vine.SINK_START*0.86:
			play_cue(&"log_sink")
