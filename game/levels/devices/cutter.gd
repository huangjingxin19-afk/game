class_name PaperCutter
extends "res://levels/devices/device.gd"

@export var cell := NONE


func kind() -> StringName:
	return &"cutter"


func collect(spec: Dictionary) -> String:
	if cell == NONE:
		return "请填写裁剪格"
	spec.cutter = cell
	return ""
