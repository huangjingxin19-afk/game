class_name PaperWall
extends "res://levels/devices/device.gd"

@export var start := NONE
@export var end := NONE


func kind() -> StringName:
	return &"wall"


func collect(spec: Dictionary) -> String:
	spec.wall_segments.append(Vector4i(start.x,start.y,end.x,end.y))
	return ""
