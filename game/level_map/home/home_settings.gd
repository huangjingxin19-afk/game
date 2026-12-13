extends RefCounted

var path := "user://settings.cfg"
var muted := false
var motion := true

func restore() -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		muted = config.get_value("home","muted",false) == true
		motion = config.get_value("home","motion",true) != false
	apply_audio()

func apply_audio() -> void:
	for bus in [&"Music",&"SFX"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_mute(index,muted)

func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("home","muted",muted)
	config.set_value("home","motion",motion)
	return config.save(path)
