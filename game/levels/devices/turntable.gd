class_name PaperTurntable
extends "res://levels/devices/device.gd"

@export var pivot := NONE
@export var button := NONE
@export var clockwise := true


func kind() -> StringName:
	return &"turntable"


func collect(spec: Dictionary) -> String:
	if pivot == NONE:
		return "请填写旋转中心"
	spec.turn_pivot = pivot
	spec.turn_button = button
	spec.turn_clockwise = clockwise
	return ""
