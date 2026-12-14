extends RefCounted

signal demo_speed_changed(rate: float)
const DEMO_SPEEDS := [0.5, 1.0, 1.5, 2.0]

var path := "user://settings.cfg"
var muted := false
var motion := true
var demo_speed := 1.0


func select_demo_speed(rate: float) -> void:
	if rate not in DEMO_SPEEDS or rate==demo_speed:
		return
	demo_speed = rate
	demo_speed_changed.emit(rate)
	if save()!=OK:
		push_warning("未能保存教学倍速")


func restore() -> void:
	var config := ConfigFile.new()
	if config.load(path) == OK:
		muted = config.get_value("home","muted",false) == true
		var rate = config.get_value("tutorial","speed",1.0)
		if rate in DEMO_SPEEDS:
			demo_speed = rate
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
	config.set_value("tutorial","speed",demo_speed)
	return config.save(path)
