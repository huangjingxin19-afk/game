class_name PaperScissors
extends "res://levels/devices/device.gd"

@export var start := NONE
@export var direction := Vector2i.RIGHT
@export var trigger_range := -1


func kind() -> StringName:
	return &"scissors"


func collect(spec: Dictionary) -> String:
	if start == NONE:
		return "请填写起始顶点"
	spec.scissors_start = start
	spec.scissors_direction = direction
	spec.trigger_range = trigger_range
	return ""
