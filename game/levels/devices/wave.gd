class_name PaperWave
extends "res://levels/devices/device.gd"

@export var cell := NONE
@export var direction := Vector2i.RIGHT
@export_range(1, 3) var grade := 1


func kind() -> StringName:
	return &"wave"


func collect(spec: Dictionary) -> String:
	if cell == NONE or direction not in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT] or grade not in range(1,4):
		return "请指定浪格、四向单位向量和 1～3 格浪力"
	spec.wave = {"cell":cell, "direction":direction, "grade":grade}
	return ""
