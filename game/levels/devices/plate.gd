class_name VinePlate
extends "res://levels/devices/device.gd"

@export var cell := NONE
@export var gates: Array[StringName] = []


func kind() -> StringName:
	return &"plate"


func collect(spec: Dictionary) -> String:
	if gates.is_empty():
		return "请关联倒木"
	spec.plates.append({"cell":cell,"id":id,"gates":gates,"open":false})
	return ""
